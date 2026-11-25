#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Zero-trust API gateway for the Software Production Operating System.
# =============================================================================

from __future__ import annotations

import hashlib
import hmac
import http.client
import json
import os
import re
import sqlite3
import sys
import time
import urllib.request
import urllib.error
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
ROOT = Path(__file__).resolve().parents[2]

# ── Phase 2: Global exception handler (additive) ─────────────────────────────
try:
    _rel = ROOT / "services" / "reliability"
    if str(_rel.parent) not in sys.path:
        sys.path.insert(0, str(_rel.parent))
    from services.reliability.exception_handler import ReliableHandlerMixin as _ReliableHandlerMixin
except ImportError:
    class _ReliableHandlerMixin:  # type: ignore[no-redef]
        """Graceful degradation if reliability module is unavailable."""

# ── REM-009: Import authoritative configuration contract ──────────────────────
try:
    if str(ROOT / "services") not in sys.path:
        sys.path.insert(0, str(ROOT))
    from services.config_contract import (
        GATEWAY_PORT as _CC_GATEWAY_PORT,
        GATEWAY_UPSTREAM_HOST as _CC_GATEWAY_UPSTREAM_HOST,
        GATEWAY_UPSTREAM_PORT as _CC_GATEWAY_UPSTREAM_PORT,
        THREATSHIELD_URL as _CC_THREATSHIELD_URL,
    )
    _CONFIG_CONTRACT_AVAILABLE = True
except ImportError:
    _CONFIG_CONTRACT_AVAILABLE = False
    _CC_GATEWAY_PORT = int(os.getenv("GATEWAY_PORT", "8787"))
    _CC_GATEWAY_UPSTREAM_HOST = os.getenv("GATEWAY_UPSTREAM_HOST", "127.0.0.1")
    _CC_GATEWAY_UPSTREAM_PORT = int(os.getenv("GATEWAY_UPSTREAM_PORT", "8090"))
    _CC_THREATSHIELD_URL = os.getenv("THREATSHIELD_URL", "http://127.0.0.1:8900")

DB_PATH = ROOT / ".factory_state" / "factory.db"
POLICY_PATH = ROOT / ".factory_state" / "gateway" / "zero-trust-default.json"
UPSTREAM_HOST = os.getenv("GATEWAY_UPSTREAM_HOST", _CC_GATEWAY_UPSTREAM_HOST)
UPSTREAM_PORT = int(os.getenv("GATEWAY_UPSTREAM_PORT", str(_CC_GATEWAY_UPSTREAM_PORT)))
GATEWAY_HOST = os.getenv("GATEWAY_HOST", "0.0.0.0")
GATEWAY_PORT = int(os.getenv("GATEWAY_PORT", str(_CC_GATEWAY_PORT)))
_raw_key = os.getenv("GATEWAY_BOOTSTRAP_KEY", os.getenv("GOVERNANCE_API_KEY", ""))
if not _raw_key:
    # SECURITY: refuse to start without an explicit key.
    # 'dev-governance-key' has been removed as a fallback.
    # Set GATEWAY_BOOTSTRAP_KEY or GOVERNANCE_API_KEY environment variable.
    print(
        "FATAL: GATEWAY_BOOTSTRAP_KEY (or GOVERNANCE_API_KEY) environment variable not set. "
        "The gateway cannot start without an authentication key. "
        "Generate one with: openssl rand -base64 32",
        file=sys.stderr,
    )
    sys.exit(1)
BOOTSTRAP_KEY = _raw_key
# ── ThreatShield integration ──────────────────────────────────────────────────
# Set THREATSHIELD_URL to the threatsuite FastAPI service (default :8900).
# Set THREATSHIELD_ENABLED=false to disable without code changes.
# REM-009: URL default derives from config_contract, not a hardcoded literal.
THREATSHIELD_URL = os.getenv("THREATSHIELD_URL", _CC_THREATSHIELD_URL)
_ts_enabled_raw = os.getenv("THREATSHIELD_ENABLED", "true").lower()
THREATSHIELD_ENABLED = _ts_enabled_raw not in {"false", "0", "no", "off"}
# Minimum threat score (0–1) above which the request is blocked.
THREATSHIELD_BLOCK_THRESHOLD = float(os.getenv("THREATSHIELD_BLOCK_THRESHOLD", "0.85"))

# ── REM-010: Explicit DB schema initialization (J1K-APIMINI-PERA-001) ─────────
def _init_db(db_path) -> None:
    """Initialize audit database schema. Idempotent — safe to call on every startup."""
    db = sqlite3.connect(str(db_path))
    db.execute("PRAGMA journal_mode=WAL")
    db.execute("PRAGMA busy_timeout=5000")
    db.execute("""
        CREATE TABLE IF NOT EXISTS audit_logs (
            id TEXT PRIMARY KEY,
            actor TEXT NOT NULL,
            action TEXT NOT NULL,
            target TEXT NOT NULL,
            metadata TEXT NOT NULL DEFAULT '{}',
            created_at TEXT NOT NULL
        )
    """)
    db.execute("""
        CREATE TABLE IF NOT EXISTS audit_chain (
            sequence INTEGER PRIMARY KEY AUTOINCREMENT,
            event_id TEXT NOT NULL,
            previous_hash TEXT NOT NULL,
            event_hash TEXT NOT NULL,
            payload TEXT NOT NULL,
            created_at TEXT NOT NULL
        )
    """)
    db.execute("CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_logs(created_at)")
    db.execute("CREATE INDEX IF NOT EXISTS idx_audit_action ON audit_logs(action)")
    db.commit()
    db.close()

# Ensure schema exists before any request arrives
try:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    _init_db(DB_PATH)
except Exception as _db_init_err:
    import sys as _sys
    _sys.stderr.write(f"WARNING: Gateway audit DB init failed: {_db_init_err}\n")


RATE_BUCKETS: dict[str, list[float]] = {}
BLOCK_PATTERNS = [
    re.compile(pattern, re.IGNORECASE)
    for pattern in (
        r"(\bunion\b.*\bselect\b|\bor\b\s+1=1)",
        r"<script|javascript:",
        r"\.\./|\.\.\\",
        r"file://|gopher://|dict://",
        r"etc/passwd|cmd=|powershell|/bin/sh",
    )
]


def conn() -> sqlite3.Connection:
    connection = sqlite3.connect(DB_PATH)
    connection.row_factory = sqlite3.Row
    return connection


def audit(action: str, target: str, metadata: dict) -> None:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    created_at = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    event_id = hashlib.sha256(f"{action}|{target}|{created_at}|gateway".encode()).hexdigest()[:24]
    payload = json.dumps({"id": event_id, "actor": "api-gateway", "action": action, "target": target, "metadata": metadata, "created_at": created_at}, sort_keys=True, separators=(",", ":"))
    with conn() as db:
        db.execute(
            "INSERT OR IGNORE INTO audit_logs(id, actor, action, target, metadata, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            (event_id, "api-gateway", action, target, json.dumps(metadata, sort_keys=True), created_at),
        )
        previous = db.execute("SELECT event_hash FROM audit_chain ORDER BY sequence DESC LIMIT 1").fetchone()
        previous_hash = previous["event_hash"] if previous else "GENESIS"
        event_hash = hashlib.sha256(f"{previous_hash}|{payload}".encode()).hexdigest()
        db.execute(
            "INSERT INTO audit_chain(event_id, previous_hash, event_hash, payload, created_at) VALUES (?, ?, ?, ?, ?)",
            (event_id, previous_hash, event_hash, payload, created_at),
        )


def hash_value(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def threatshield_score(path: str, method: str, body: bytes, headers: dict) -> float:
    """Call ThreatShield and return a threat score 0–1.

    Returns 0.0 (safe) on any connectivity error so the gateway degrades
    gracefully when the ThreatShield service is offline.
    """
    if not THREATSHIELD_ENABLED:
        return 0.0
    payload = json.dumps({
        "module": "threatsuite.models.nlp.phish_classifier",
        "params": {
            "path": path,
            "method": method,
            "body": body[:2048].decode("utf-8", errors="ignore"),
            "user_agent": headers.get("user-agent", ""),
        },
    }).encode("utf-8")
    try:
        _ts_key = os.getenv("THREATSHIELD_API_KEY", "")
        _ts_headers = {"Content-Type": "application/json"}
        if _ts_key:
            _ts_headers["X-API-Key"] = _ts_key
        req = urllib.request.Request(
            f"{THREATSHIELD_URL}/run",
            data=payload,
            headers=_ts_headers,
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=float(os.getenv("THREATSHIELD_TIMEOUT_MS","3000"))/1000.0) as resp:
            result = json.loads(resp.read())
        # ThreatShield /run returns {"success": true, "result": {...}}
        # Try to extract a numeric threat score from the result dict.
        inner = result.get("result") or {}
        if isinstance(inner, dict):
            score = float(inner.get("threat_score", inner.get("score", 0.0)))
        else:
            score = 0.0
        return max(0.0, min(1.0, score))
    except Exception:
        # Degrade gracefully — never block traffic because ThreatShield is down.
        return 0.0


def blocked_payload(path: str, body: bytes) -> str:
    text = path + "\n" + body[:8192].decode("utf-8", errors="ignore")
    for pattern in BLOCK_PATTERNS:
        if pattern.search(text):
            return pattern.pattern
    return ""


def allow_request(handler: BaseHTTPRequestHandler, body: bytes) -> tuple[bool, int, str]:
    if handler.path == "/health":
        return True, 200, "ok"
    pattern = blocked_payload(handler.path, body)
    if pattern:
        audit("gateway-block", handler.path, {"tenant": handler.headers.get("X-Tenant-ID", "platform"), "reason": "waf", "pattern": pattern})
        return False, 403, "Forbidden"
    provided = handler.headers.get("Authorization", "").replace("Bearer ", "", 1) or handler.headers.get("X-API-Key", "")
    if not provided or not hmac.compare_digest(hash_value(provided), hash_value(BOOTSTRAP_KEY)):
        return False, 401, "Unauthorized"
    tenant = handler.headers.get("X-Tenant-ID", "platform")
    client = f"{tenant}:{handler.client_address[0]}"
    now = time.time()
    bucket = [item for item in RATE_BUCKETS.get(client, []) if item > now - 60]
    if len(bucket) >= 120:
        return False, 429, "Rate limited"
    bucket.append(now)
    RATE_BUCKETS[client] = bucket
    if handler.command in {"POST", "PUT", "PATCH"} and body:
        content_type = handler.headers.get("Content-Type", "")
        if "application/json" in content_type:
            try:
                json.loads(body.decode("utf-8"))
            except json.JSONDecodeError:
                return False, 400, "Invalid request"
    # ── ThreatShield scoring ──────────────────────────────────────────────────
    headers_dict = {k.lower(): v for k, v in handler.headers.items()}
    ts_score = threatshield_score(handler.path, handler.command, body, headers_dict)
    if ts_score >= THREATSHIELD_BLOCK_THRESHOLD:
        audit("gateway-block", handler.path, {
            "tenant": tenant,
            "reason": "threatshield",
            "threat_score": ts_score,
        })
        return False, 403, "Forbidden"
    return True, 200, "ok"


class Gateway(_ReliableHandlerMixin, BaseHTTPRequestHandler):
    server_version = "SPOSZeroTrustGateway/1.0"

    def log_message(self, fmt, *args):
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))

    def send_masked(self, status: int, message: str) -> None:
        payload = json.dumps({"error": message, "copyright": COPYRIGHT_TEXT}).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(payload)

    def send_json(self, status: int, payload: dict) -> None:
        data = json.dumps(payload, sort_keys=True).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(data)

    def proxy(self) -> None:
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length) if length else b""
        ok, status, message = allow_request(self, body)
        if not ok:
            self.send_masked(status, message)
            return
        if self.path == "/health":
            # ── Phase 6: Deep health check — verify upstream reachability ─────
            upstream_ok = False
            upstream_error = ""
            import http.client as _hc
            try:
                _up = _hc.HTTPConnection(UPSTREAM_HOST, UPSTREAM_PORT, timeout=3)
                _up.request("GET", "/health")
                _resp = _up.getresponse()
                upstream_ok = _resp.status < 500
                _resp.read()
                _up.close()
            except Exception as exc:
                upstream_error = str(exc)[:200]
            self.send_json(200 if upstream_ok else 503, {
                "status": "ok" if upstream_ok else "degraded",
                "service": "api_gateway",
                "gateway": "zero-trust",
                "upstream": f"http://{UPSTREAM_HOST}:{UPSTREAM_PORT}",
                "upstream_reachable": upstream_ok,
                "upstream_error": upstream_error if not upstream_ok else None,
                "copyright": COPYRIGHT_TEXT,
            })
            return
        parsed = urlparse(self.path)
        headers = {key: value for key, value in self.headers.items() if key.lower() not in {"host", "content-length", "connection"}}
        headers.setdefault("X-Gateway-Enforced", "zero-trust")
        upstream = http.client.HTTPConnection(UPSTREAM_HOST, UPSTREAM_PORT, timeout=30)
        try:
            upstream.request(self.command, parsed.path + (("?" + parsed.query) if parsed.query else ""), body=body, headers=headers)
            response = upstream.getresponse()
            data = response.read()
        except Exception:
            audit("gateway-error", self.path, {"method": self.command})
            self.send_masked(502, "Internal Error")
            return
        self.send_response(response.status)
        for key, value in response.getheaders():
            if key.lower() not in {"transfer-encoding", "connection", "server"}:
                self.send_header(key, value)
        self.send_header("X-Gateway-Enforced", "zero-trust")
        self.end_headers()
        self.wfile.write(data)
        audit("gateway-proxy", self.path, {"method": self.command, "status": response.status, "tenant": self.headers.get("X-Tenant-ID", "platform")})

    def do_GET(self): self.proxy()
    def do_POST(self): self.proxy()
    def do_PUT(self): self.proxy()
    def do_PATCH(self): self.proxy()
    def do_DELETE(self): self.proxy()


def main() -> int:
    POLICY_PATH.parent.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer((GATEWAY_HOST, GATEWAY_PORT), Gateway)
    # ── Phase 8: Graceful shutdown — drain in-flight requests on SIGTERM ──────
    try:
        import sys as _sys
        _reliability = ROOT / "services" / "reliability"
        if str(_reliability.parent) not in _sys.path:
            _sys.path.insert(0, str(_reliability.parent))
        from services.reliability.graceful_shutdown import install_shutdown_handler
        install_shutdown_handler(server, service_name="api_gateway", db_path=DB_PATH)
    except ImportError:
        pass
    print(f"api_gateway=http://{GATEWAY_HOST}:{GATEWAY_PORT} upstream=http://{UPSTREAM_HOST}:{UPSTREAM_PORT}")
    server.serve_forever()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
