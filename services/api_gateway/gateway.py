#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Zero-trust API gateway for the Software Production Operating System.
# =============================================================================

from __future__ import annotations

import hashlib
import http.client
import json
import os
import re
import sqlite3
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
ROOT = Path(__file__).resolve().parents[2]
DB_PATH = ROOT / ".factory_state" / "factory.db"
POLICY_PATH = ROOT / ".factory_state" / "gateway" / "zero-trust-default.json"
UPSTREAM_HOST = os.getenv("GATEWAY_UPSTREAM_HOST", "127.0.0.1")
UPSTREAM_PORT = int(os.getenv("GATEWAY_UPSTREAM_PORT", "8765"))
GATEWAY_HOST = os.getenv("GATEWAY_HOST", "0.0.0.0")
GATEWAY_PORT = int(os.getenv("GATEWAY_PORT", "8787"))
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
    if not provided or hash_value(provided) != hash_value(BOOTSTRAP_KEY):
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
    return True, 200, "ok"


class Gateway(BaseHTTPRequestHandler):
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
            self.send_json(200, {"status": "ok", "service": "api_gateway", "gateway": "zero-trust", "copyright": COPYRIGHT_TEXT})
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
    print(f"api_gateway=http://{GATEWAY_HOST}:{GATEWAY_PORT} upstream=http://{UPSTREAM_HOST}:{UPSTREAM_PORT}")
    server.serve_forever()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
