#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# JAVA1KIND™ API-mini Operator Control Panel
#
# A stdlib-only (http.server) operator dashboard for the whole platform.
# Localhost only. Session-cookie authenticated — the browser never sees the key.
# Panel proxies all backend calls; raw backends are never exposed to the client.
#
# Auth flow:
#   1. Browser GETs / → receives index.html + app.js (no key injected)
#   2. Browser GETs /api/session → 401 (no cookie yet) → shows login form
#   3. User types key, JS POSTs {"key": "..."} to /api/login
#   4. Server validates key with hmac.compare_digest, issues HttpOnly session cookie
#   5. All subsequent API calls carry the cookie automatically (credentials:'same-origin')
# =============================================================================

from __future__ import annotations

import base64
import hashlib
import hmac
import html
import json
import os
import re
import secrets
import sqlite3
import subprocess
import sys
import threading
import time
import traceback
import uuid
import warnings
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from queue import Queue, Empty
from typing import Any, Optional
from urllib import request as urlrequest
from urllib.error import URLError, HTTPError

COPYRIGHT = "Copyright © Devin B. Royal. All Rights Reserved."
PANEL_VERSION = "1.0.0"

# ── Paths ────────────────────────────────────────────────────────────────────
HERE = Path(__file__).resolve().parent            # services/control_panel
ROOT = HERE.parent.parent                          # workspace root
STATIC_DIR = HERE / "static"
DATA_DIR = HERE / "data"
PANEL_DB = DATA_DIR / "panel_audit.db"
FACTORY_DB = ROOT / ".factory_state" / "factory.db"
ATTESTATIONS_DIR = ROOT / ".factory_state" / "attestations"
QUAL_EVIDENCE_MD = ROOT / "release_evidence" / "FINAL_PRODUCTION_QUALIFICATION.md"
SUPERVISOR = ROOT / "API_SUPERVISOR.SH"
API_DESIGNER = ROOT / "API_DESIGNER.SH"
API_ENGINEER = ROOT / "api_engineer.sh"
QUALIFY_WORKER = ROOT / "tools" / "qualification" / "qualify_worker.py"
GATEWAY_PY = ROOT / "services" / "api_gateway" / "gateway.py"
ROYALTY_YAML = ROOT / "royalty.yaml"
NODE_CLI = ROOT / "services" / "royalty_sdk" / "node" / "dist" / "cjs" / "cli.js"
NODE_DIR = ROOT / "services" / "royalty_sdk" / "node"
PY_SDK_DIR = ROOT / "services" / "royalty_sdk" / "python"
DEMO_ROYALTY = HERE / "demo_royalty.py"

PANEL_HOST = "127.0.0.1"
PANEL_PORT = int(os.getenv("PANEL_PORT", "8099"))
# ── REM-009: Ports derived from config_contract, not hardcoded literals ───────
try:
    _cc_root = str(ROOT)
    if _cc_root not in sys.path:
        sys.path.insert(0, _cc_root)
    from services.config_contract import (
        GATEWAY_PORT as _CC_GATEWAY_PORT,
        GOVERNANCE_PORT as _CC_GOV_PORT,
        THREATSHIELD_PORT as _CC_TS_PORT,
    )
except ImportError:
    _CC_GATEWAY_PORT = 8787
    _CC_GOV_PORT = 8090
    _CC_TS_PORT = 8900

GATEWAY_PORT = _CC_GATEWAY_PORT
GOV_PORT = _CC_GOV_PORT
TS_PORT = _CC_TS_PORT

# Session configuration
SESSION_TTL_SECONDS = 8 * 3600          # 8 hours
SESSION_COOKIE_NAME = "j1k_session"
LOGIN_RATE_LIMIT_ATTEMPTS = 5
LOGIN_RATE_LIMIT_WINDOW = 300           # 5 minutes

# ── .env loader (env wins; .env fills gaps) ──────────────────────────────────
def _load_env_file() -> None:
    env_file = ROOT / ".env"
    if not env_file.exists():
        return
    for raw in env_file.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, _, val = line.partition("=")
        key = key.strip()
        val = val.strip()
        if len(val) >= 2 and val[0] == val[-1] and val[0] in ("'", '"'):
            val = val[1:-1]
        if key and key not in os.environ:
            os.environ[key] = val


_load_env_file()

PANEL_KEY = os.getenv("GOVERNANCE_API_KEY", "").strip()
FACTORY_ATTESTATION_KEY = os.getenv("FACTORY_ATTESTATION_KEY", "").strip()
THREATSHIELD_URL = os.getenv("THREATSHIELD_URL", f"http://127.0.0.1:{TS_PORT}")

# ── Startup key validation ────────────────────────────────────────────────────
_WEAK_PATTERNS = {
    "REPLACE_ME", "REPLACE_WITH_STRONG_PASSWORD", "dev-governance-key",
    "Consumerinput", "governance-key", "changeme", "password", "secret",
}

if not PANEL_KEY:
    sys.stderr.write(
        "FATAL: GOVERNANCE_API_KEY is not set. The control panel fails closed "
        "without an authentication key. Set it in .env and restart.\n"
    )
    sys.exit(1)

if len(PANEL_KEY) < 24:
    sys.stderr.write(
        f"FATAL: GOVERNANCE_API_KEY is too short ({len(PANEL_KEY)} chars). "
        "A minimum of 24 characters is required. Generate one with: "
        "python3 -c \"import secrets; print('J1K-'+secrets.token_urlsafe(32))\"\n"
    )
    sys.exit(1)

if PANEL_KEY.lower() in {p.lower() for p in _WEAK_PATTERNS}:
    sys.stderr.write("FATAL: GOVERNANCE_API_KEY looks like a placeholder. Set a real key.\n")
    sys.exit(1)


# ── Allowlists for subprocess arguments ─────────────────────────────────────
LIFECYCLE_ACTIONS = {"start", "stop", "restart", "status", "heal"}
DIR_RE = re.compile(r"^[A-Za-z0-9_.\-/]{1,128}$")
IDENTITY_RE = re.compile(r"^[A-Za-z0-9_.\-]{1,64}$")
PROBE_KINDS = {"benign", "noauth", "sqli", "xss"}


def constant_time_eq(a: str, b: str) -> bool:
    if not a or not b:
        return False
    return hmac.compare_digest(a.encode("utf-8"), b.encode("utf-8"))


# ── Session store ─────────────────────────────────────────────────────────────
# { token: {"created": float, "ip": str} }
_sessions: dict[str, dict] = {}
_sessions_lock = threading.Lock()

# Login rate limiter: { ip: [timestamp, ...] }
_login_attempts: dict[str, list] = {}
_login_attempts_lock = threading.Lock()


def _session_create(ip: str) -> str:
    """Generate a 32-byte random session token and store it."""
    token = secrets.token_hex(32)
    with _sessions_lock:
        _sessions[token] = {"created": time.time(), "ip": ip}
    return token


def _session_validate(token: str) -> bool:
    """Return True if the token exists and has not expired."""
    if not token:
        return False
    with _sessions_lock:
        sess = _sessions.get(token)
        if not sess:
            return False
        if time.time() - sess["created"] > SESSION_TTL_SECONDS:
            del _sessions[token]
            return False
        return True


def _session_invalidate(token: str) -> None:
    with _sessions_lock:
        _sessions.pop(token, None)


def _login_rate_limit(ip: str) -> bool:
    """Return True if the IP is rate-limited (too many attempts)."""
    now = time.time()
    cutoff = now - LOGIN_RATE_LIMIT_WINDOW
    with _login_attempts_lock:
        attempts = _login_attempts.get(ip, [])
        # Purge old entries
        attempts = [t for t in attempts if t > cutoff]
        _login_attempts[ip] = attempts
        return len(attempts) >= LOGIN_RATE_LIMIT_ATTEMPTS


def _login_record_attempt(ip: str) -> None:
    now = time.time()
    cutoff = now - LOGIN_RATE_LIMIT_WINDOW
    with _login_attempts_lock:
        attempts = _login_attempts.get(ip, [])
        attempts = [t for t in attempts if t > cutoff]
        attempts.append(now)
        _login_attempts[ip] = attempts


def _get_session_token(handler: "Handler") -> str:
    """Extract the j1k_session token from the Cookie header."""
    cookie_header = handler.headers.get("Cookie", "")
    for part in cookie_header.split(";"):
        part = part.strip()
        if part.startswith(SESSION_COOKIE_NAME + "="):
            return part[len(SESSION_COOKIE_NAME) + 1:]
    return ""


# ── Panel-local tamper-evident audit log ─────────────────────────────────────
_audit_lock = threading.Lock()


def _audit_conn() -> sqlite3.Connection:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(PANEL_DB)
    conn.row_factory = sqlite3.Row
    return conn


def _audit_init() -> None:
    with _audit_conn() as db:
        db.execute(
            """CREATE TABLE IF NOT EXISTS panel_audit (
                seq        INTEGER PRIMARY KEY AUTOINCREMENT,
                ts         TEXT NOT NULL,
                actor      TEXT NOT NULL,
                action     TEXT NOT NULL,
                target     TEXT,
                detail     TEXT,
                request_id TEXT NOT NULL,
                prev_hash  TEXT NOT NULL,
                event_hash TEXT NOT NULL
            )"""
        )


def audit_record(action: str, target: str = "", detail: Any = None, request_id: str = "") -> None:
    ts = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    actor = "operator"
    detail_s = json.dumps(detail, sort_keys=True, default=str) if detail is not None else ""
    with _audit_lock, _audit_conn() as db:
        prev = db.execute("SELECT event_hash FROM panel_audit ORDER BY seq DESC LIMIT 1").fetchone()
        prev_hash = prev["event_hash"] if prev else "GENESIS"
        body = json.dumps(
            {"ts": ts, "actor": actor, "action": action, "target": target,
             "detail": detail_s, "request_id": request_id},
            sort_keys=True, separators=(",", ":"),
        )
        event_hash = hashlib.sha256(f"{prev_hash}|{body}".encode()).hexdigest()
        db.execute(
            "INSERT INTO panel_audit(ts, actor, action, target, detail, request_id, prev_hash, event_hash) "
            "VALUES (?,?,?,?,?,?,?,?)",
            (ts, actor, action, target, detail_s, request_id, prev_hash, event_hash),
        )


def audit_verify() -> dict:
    with _audit_conn() as db:
        rows = [dict(r) for r in db.execute(
            "SELECT seq, prev_hash, event_hash, action, target, ts, detail, request_id "
            "FROM panel_audit ORDER BY seq"
        )]
    prev = "GENESIS"
    for r in rows:
        body = json.dumps(
            {"ts": r["ts"], "actor": "operator", "action": r["action"], "target": r["target"] or "",
             "detail": r["detail"] or "", "request_id": r["request_id"] or ""},
            sort_keys=True, separators=(",", ":"),
        )
        expected = hashlib.sha256(f"{prev}|{body}".encode()).hexdigest()
        if r["event_hash"] != expected:
            return {"valid": False, "broken_at": r["seq"], "total": len(rows)}
        if r["prev_hash"] != prev:
            return {"valid": False, "broken_at": r["seq"], "total": len(rows), "reason": "prev_hash_mismatch"}
        prev = r["event_hash"]
    return {"valid": True, "broken_at": None, "total": len(rows)}


# ── Log ring buffer + SSE fan-out ────────────────────────────────────────────
_log_lock = threading.Lock()
_log_buffer: deque = deque(maxlen=2000)
_subscribers: set[Queue] = set()


def publish_log(source: str, line: str, job_id: str = "", level: str = "info") -> None:
    entry = {"ts": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "source": source,
             "level": level, "job": job_id, "line": line[:4000]}
    with _log_lock:
        _log_buffer.append(entry)
        subs = list(_subscribers)
    for q in subs:
        try:
            q.put_nowait(entry)
        except Exception:
            pass


def subscribe() -> Queue:
    q: Queue = Queue(maxsize=1000)
    with _log_lock:
        _subscribers.add(q)
        snapshot = list(_log_buffer)
    return q, snapshot


def unsubscribe(q: Queue) -> None:
    with _log_lock:
        _subscribers.discard(q)


# ── Background jobs ──────────────────────────────────────────────────────────
_jobs_lock = threading.Lock()
_jobs: dict[str, dict] = {}
_job_mutex = threading.Lock()


def run_subprocess(argv: list[str], *, env_extra: dict[str, str] = {}, cwd: Optional[Path] = None,
                   timeout: int = 600, job_id: str = "", source: str = "system",
                   on_line=None) -> dict:
    """Run a subprocess with an explicit argv (never shell=True), streaming lines."""
    env = dict(os.environ)
    env.update({k: str(v) for k, v in env_extra.items()})
    publish_log(source, "$ " + " ".join(argv), job_id)
    proc = subprocess.Popen(
        argv, cwd=str(cwd) if cwd else None, env=env,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1,
    )
    out_lines: list[str] = []
    try:
        assert proc.stdout is not None
        for line in proc.stdout:
            line = line.rstrip("\n")
            out_lines.append(line)
            publish_log(source, line, job_id)
            if on_line:
                try:
                    on_line(line)
                except Exception:
                    pass
            if _jobs.get(job_id, {}).get("cancel"):
                proc.terminate()
                break
    finally:
        try:
            proc.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
    rc = proc.returncode
    publish_log(source, f"[exit {rc}]", job_id, level="info" if rc == 0 else "error")
    return {"returncode": rc, "output": "\n".join(out_lines)[-200000:]}


def start_job(name: str, argv: list[str], *, env_extra: dict = {}, cwd: Optional[Path] = None,
              timeout: int = 1800) -> str:
    job_id = "j" + uuid.uuid4().hex[:12]
    with _jobs_lock:
        _jobs[job_id] = {"name": name, "status": "running", "started": time.time(),
                        "returncode": None, "output": ""}

    def worker():
        got = _job_mutex.acquire(blocking=False)
        if not got:
            publish_log(name, "another job is running; waiting for the job lock.", job_id, level="warn")
            _job_mutex.acquire()
        try:
            res = run_subprocess(argv, env_extra=env_extra, cwd=cwd, timeout=timeout,
                                 job_id=job_id, source=name)
            with _jobs_lock:
                if job_id in _jobs:
                    _jobs[job_id].update({"status": "finished", "returncode": res["returncode"],
                                          "output": res["output"]})
            publish_log(name, f"job finished returncode={res['returncode']}", job_id,
                         level="info" if res["returncode"] == 0 else "error")
        except Exception as exc:
            with _jobs_lock:
                if job_id in _jobs:
                    _jobs[job_id].update({"status": "error", "returncode": -1, "output": str(exc)})
            publish_log(name, f"job error: {exc}", job_id, level="error")
        finally:
            _job_mutex.release()

    threading.Thread(target=worker, daemon=True).start()
    return job_id


def job_status(job_id: str) -> Optional[dict]:
    with _jobs_lock:
        j = _jobs.get(job_id)
        return dict(j) if j else None


# ── Demo gateway (:8787) child management ────────────────────────────────────
_gateway_proc: Optional[subprocess.Popen] = None
_gateway_lock = threading.Lock()


def _port_listening(port: int) -> bool:
    import socket
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(0.5)
    try:
        s.connect(("127.0.0.1", port))
        s.close()
        return True
    except Exception:
        return False


def gateway_status() -> dict:
    up = _port_listening(GATEWAY_PORT)
    pid = None
    global _gateway_proc
    if _gateway_proc and _gateway_proc.poll() is None:
        pid = _gateway_proc.pid
    return {"up": up, "port": GATEWAY_PORT, "pid": pid,
            "managed_by_panel": _gateway_proc is not None and _gateway_proc.poll() is None,
            "upstream": f"127.0.0.1:{GOV_PORT}"}


def gateway_start() -> dict:
    global _gateway_proc
    with _gateway_lock:
        if _gateway_proc and _gateway_proc.poll() is None:
            return {"ok": True, "already_running": True, "pid": _gateway_proc.pid}
        if _port_listening(GATEWAY_PORT):
            return {"ok": True, "already_running": True, "pid": None,
                    "note": "port 8787 already in use by an external process; panel will reuse it"}
        env = dict(os.environ)
        env.update({
            "GATEWAY_HOST": "127.0.0.1",
            "GATEWAY_PORT": str(GATEWAY_PORT),
            "GATEWAY_UPSTREAM_HOST": "127.0.0.1",
            "GATEWAY_UPSTREAM_PORT": str(GOV_PORT),
            "GATEWAY_BOOTSTRAP_KEY": PANEL_KEY,
            "GOVERNANCE_API_KEY": PANEL_KEY,
            "THREATSHIELD_URL": THREATSHIELD_URL,
            "THREATSHIELD_ENABLED": os.getenv("THREATSHIELD_ENABLED", "true"),
        })
        log_path = DATA_DIR / "gateway8787.log"
        DATA_DIR.mkdir(parents=True, exist_ok=True)
        log_f = open(log_path, "ab", buffering=0)
        _gateway_proc = subprocess.Popen(
            [sys.executable, str(GATEWAY_PY)],
            cwd=str(ROOT), env=env, stdout=log_f, stderr=subprocess.STDOUT,
            start_new_session=True,
        )
        # wait up to 6s for the port
        for _ in range(24):
            if _port_listening(GATEWAY_PORT):
                return {"ok": True, "pid": _gateway_proc.pid, "log": str(log_path)}
            if _gateway_proc.poll() is not None:
                return {"ok": False, "error": "gateway exited during startup",
                         "log_tail": log_path.read_bytes()[-2000:].decode("utf-8", "ignore")}
            time.sleep(0.25)
        return {"ok": False, "error": "gateway did not bind 8787 in time", "pid": _gateway_proc.pid}


def gateway_stop() -> dict:
    global _gateway_proc
    with _gateway_lock:
        if not _gateway_proc or _gateway_proc.poll() is not None:
            _gateway_proc = None
            return {"ok": True, "already_stopped": True}
        try:
            _gateway_proc.terminate()
            try:
                _gateway_proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                _gateway_proc.kill()
                _gateway_proc.wait(timeout=3)
            pid = _gateway_proc.pid
            _gateway_proc = None
            return {"ok": True, "pid": pid}
        except Exception as exc:
            return {"ok": False, "error": str(exc)}


def _http_request(method: str, url: str, headers: dict, body: Optional[bytes] = None,
                   timeout: float = 8.0) -> dict:
    req = urlrequest.Request(url, data=body, method=method)
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urlrequest.urlopen(req, timeout=timeout) as resp:
            data = resp.read()
            return {"status": resp.status, "body": data, "headers": dict(resp.headers)}
    except HTTPError as e:
        return {"status": e.code, "body": e.read() or b"", "headers": dict(e.headers or {})}
    except (URLError, TimeoutError, ConnectionError, OSError) as e:
        return {"status": 0, "error": str(e), "body": b""}


def gateway_probe(kind: str) -> dict:
    base = f"http://127.0.0.1:{GATEWAY_PORT}"
    auth_headers = {"Authorization": f"Bearer {PANEL_KEY}", "X-API-Key": PANEL_KEY}
    t0 = time.time()
    if kind == "benign":
        res = _http_request("GET", base + "/api/status", auth_headers)
    elif kind == "noauth":
        res = _http_request("GET", base + "/api/status", {})
    elif kind == "sqli":
        res = _http_request("GET", base + "/api/status?id=1+UNION+SELECT+ALL+1,2,3", auth_headers)
    elif kind == "xss":
        res = _http_request("GET", base + "/api/status?x=<script>alert(1)</script>", auth_headers)
    else:
        return {"error": "unknown kind"}
    elapsed = round((time.time() - t0) * 1000, 1)
    if res.get("status") == 0:
        return {"kind": kind, "error": "gateway_not_reachable", "hint": "Start the demo gateway on :8787 first.",
                "elapsed_ms": elapsed}
    body = res.get("body", b"") or b""
    try:
        body_text = body.decode("utf-8", "ignore")
    except Exception:
        body_text = ""
    masked = body_text
    if PANEL_KEY and PANEL_KEY in masked:
        masked = masked.replace(PANEL_KEY, "[REDACTED]")
    return {
        "kind": kind,
        "status": res["status"],
        "reason": {200: "passed (allowed by gateway)", 401: "blocked (unauthorized)",
                   403: "blocked (WAF / threat)", 400: "blocked (bad request)",
                   429: "blocked (rate limited)", 502: "gateway reached upstream-error",
                   503: "gateway degraded"}.get(res["status"], f"status {res['status']}"),
        "body_preview": masked[:240],
        "elapsed_ms": elapsed,
        "audit_note": "an audit_chain record was written by the gateway for this request.",
    }


# ── Read-only audit_chain reader + integrity verification ────────────────────
def read_audit_chain(limit: int = 25) -> dict:
    if not FACTORY_DB.exists():
        return {"error": "factory.db not found", "total": 0}
    uri = f"file:{FACTORY_DB}?mode=ro"
    conn = sqlite3.connect(uri, uri=True)
    conn.row_factory = sqlite3.Row
    try:
        total = conn.execute("SELECT COUNT(*) FROM audit_chain").fetchone()[0]
        rows = [dict(r) for r in conn.execute(
            "SELECT event_id, previous_hash, event_hash, payload, created_at "
            "FROM audit_chain ORDER BY rowid ASC"
        )]
    except sqlite3.OperationalError as e:
        conn.close()
        return {"error": str(e), "total": 0}
    conn.close()
    prev = "GENESIS"
    broken_at = None
    by_action: dict[str, int] = {}
    by_reason: dict[str, int] = {}
    for i, r in enumerate(rows):
        try:
            payload_obj = json.loads(r["payload"]) if r["payload"] else {}
        except Exception:
            payload_obj = {}
        act = payload_obj.get("action", "?")
        by_action[act] = by_action.get(act, 0) + 1
        meta = payload_obj.get("metadata", {}) or {}
        reason = meta.get("reason")
        if reason:
            by_reason[reason] = by_reason.get(reason, 0) + 1
        expected = hashlib.sha256(f'{prev}|{r["payload"]}'.encode()).hexdigest()
        if r["event_hash"] != expected or r["previous_hash"] != prev:
            if broken_at is None:
                broken_at = i
        prev = r["event_hash"]
    recent = []
    for r in rows[-limit:]:
        try:
            pobj = json.loads(r["payload"]) if r["payload"] else {}
        except Exception:
            pobj = {}
        recent.append({
            "event_id": r["event_id"][:16],
            "previous_hash": r["previous_hash"][:16],
            "event_hash": r["event_hash"][:16],
            "action": pobj.get("action", "?"),
            "target": pobj.get("target", "")[:80],
            "reason": (pobj.get("metadata", {}) or {}).get("reason"),
            "threat_score": (pobj.get("metadata", {}) or {}).get("threat_score"),
            "created_at": r["created_at"],
        })
    return {
        "total": total,
        "by_action": by_action,
        "by_reason": by_reason,
        "integrity": {"valid": broken_at is None, "broken_at": broken_at},
        "recent": list(reversed(recent)),
    }


# ── Attestation reader + HMAC verification ───────────────────────────────────
def read_attestations(limit: int = 25) -> dict:
    if not ATTESTATIONS_DIR.exists():
        return {"error": "attestations dir not found", "total": 0}
    files = sorted(ATTESTATIONS_DIR.glob("*.json"), reverse=True)
    total = len(files)
    signed = unsigned = verified = 0
    sample = []
    for f in files[:limit]:
        try:
            rec = json.loads(f.read_text(encoding="utf-8"))
        except Exception:
            continue
        sig_status = str(rec.get("signature_status", ""))
        is_signed = sig_status.lower().startswith("signed") and rec.get("signature")
        if is_signed:
            signed += 1
        else:
            unsigned += 1
        sig_ok = None
        if is_signed and FACTORY_ATTESTATION_KEY:
            data_only = {k: v for k, v in rec.items()
                         if k not in ("signature", "signature_algorithm", "signature_status")}
            payload = json.dumps(data_only, sort_keys=True, separators=(",", ":")).encode("utf-8")
            expected = hmac.new(FACTORY_ATTESTATION_KEY.encode(), payload, hashlib.sha256).hexdigest()
            sig_ok = hmac.compare_digest(str(rec.get("signature", "")), expected)
            if sig_ok:
                verified += 1
        sample.append({
            "file": f.name,
            "module": str(rec.get("module", ""))[:80],
            "build_time": rec.get("build_time"),
            "artifact_digest": str(rec.get("artifact_digest", ""))[:24],
            "signature_status": sig_status[:80],
            "signature_algorithm": rec.get("signature_algorithm"),
            "verified": sig_ok,
        })
    return {"total": total, "signed": signed, "unsigned": unsigned,
            "verified": verified, "factory_attestation_key_set": bool(FACTORY_ATTESTATION_KEY),
            "sample": sample}


# ── Governance evidence client (:8090, X-API-Key) ────────────────────────────
def gov_get(path: str) -> Any:
    res = _http_request("GET", f"http://127.0.0.1:{GOV_PORT}{path}",
                        {"X-API-Key": PANEL_KEY}, timeout=8.0)
    if res.get("status") == 0:
        return {"error": "governance_api not reachable on :8090", "detail": res.get("error", "")}
    if res["status"] == 401:
        return {"error": "governance rejected panel credentials"}
    try:
        return json.loads(res["body"].decode("utf-8"))
    except Exception:
        return {"error": "unparseable governance response", "status": res["status"]}


def lifecycle_status() -> dict:
    pids_dir = ROOT / ".factory_state" / "pids"
    services = ["api_engineer", "api_regenerator", "governance_api", "api_gateway",
                "uprs_worker", "threatsuite"]
    out = []
    for svc in services:
        pid_file = pids_dir / f"{svc}.pid"
        pid = None
        status = "stopped"
        if pid_file.exists():
            try:
                pid = int(pid_file.read_text(encoding="utf-8").strip())
                os.kill(pid, 0)
                status = "running"
            except Exception:
                status = "stale"
        port = {"governance_api": GOV_PORT, "api_gateway": 8000, "threatsuite": TS_PORT}.get(svc)
        port_up = _port_listening(port) if port else None
        out.append({"service": svc, "pid": pid, "status": status, "port": port, "port_up": port_up})
    return {"services": out, "demo_gateway_8787": gateway_status()}


def run_lifecycle(action: str) -> dict:
    if action not in LIFECYCLE_ACTIONS:
        return {"error": "invalid action"}
    argv = ["bash", str(SUPERVISOR), action]
    res = run_subprocess(argv, cwd=ROOT, timeout=120, source="API_SUPERVISOR")
    return {"action": action, "returncode": res["returncode"], "output": res["output"][-8000:]}


# ── Test-count evidence parser ────────────────────────────────────────────────
def read_test_counts() -> dict:
    out = {"platform": None, "qualification_engine": None, "source": str(QUAL_EVIDENCE_MD)}
    if not QUAL_EVIDENCE_MD.exists():
        return {"error": "evidence file not found", "source": str(QUAL_EVIDENCE_MD)}
    text = QUAL_EVIDENCE_MD.read_text(encoding="utf-8")
    matches = re.findall(r"\*\*(\d+)\s+tests?:\s*(\d+)\s+passed,?\s*(\d+)\s+skipped\*\*", text)
    if matches:
        t, p, s = matches[-1]
        out["platform"] = {"total": int(t), "passed": int(p), "skipped": int(s)}
    m2 = re.search(r"Qualification Engine is now operational.*?(\d+)\s+regression tests pass", text, re.S)
    if m2:
        out["qualification_engine"] = {"regression_tests": int(m2.group(1)), "pipeline_steps": 12}
    m3 = re.search(r"(\d+)\s+tests:\s*(\d+)\s+passed,?\s*(\d+)\s+skipped", text)
    if m3 and not out["platform"]:
        out["platform"] = {"total": int(m3.group(1)), "passed": int(m3.group(2)), "skipped": int(m3.group(3))}
    return out


# ── Royalty Python demo runner ────────────────────────────────────────────────
def run_royalty_python() -> dict:
    if not DEMO_ROYALTY.exists():
        return {"error": "demo_royalty.py missing"}
    if not ROYALTY_YAML.exists():
        return {"error": "royalty.yaml missing"}
    env = dict(os.environ)
    env["PYTHONPATH"] = str(PY_SDK_DIR) + (os.pathsep + env.get("PYTHONPATH", ""))
    env["ROYALTY_SECRET"] = os.getenv("ROYALTY_SECRET", "panel-demo-sovereign-secret-32")
    res = run_subprocess([sys.executable, str(DEMO_ROYALTY)], cwd=ROOT, env_extra={"PYTHONPATH": str(PY_SDK_DIR),
                          "ROYALTY_SECRET": env["ROYALTY_SECRET"]}, timeout=60, source="royalty-python")
    if res["returncode"] != 0:
        return {"error": "demo failed", "returncode": res["returncode"], "output": res["output"][-4000:]}
    try:
        return json.loads(res["output"].strip().splitlines()[-1])
    except Exception:
        return {"error": "unparseable demo output", "output": res["output"][-4000:]}


# ── Royalty Node demo runner ──────────────────────────────────────────────────
def run_royalty_node(identity: str) -> dict:
    if not NODE_CLI.exists():
        return {"error": "node CLI not built (run npm run build in services/royalty_sdk/node)"}
    if not IDENTITY_RE.match(identity):
        return {"error": "invalid identity (allowed: A-Z a-z 0-9 . _ - up to 64 chars)"}
    gp = run_subprocess(["node", str(NODE_CLI), "generate-proof", "--identity", identity],
                        cwd=NODE_DIR, timeout=30, source="royalty-node",
                        env_extra={"ROYALTY_SECRET": os.getenv("ROYALTY_SECRET", "panel-demo-sovereign-secret-32-bytes!")})
    token = ""
    if gp["returncode"] == 0:
        for line in gp["output"].splitlines():
            if line and not line.startswith("JAVA1KIND") and not line.startswith("Copyright") and not line.startswith("ZK-Proof Token"):
                token = line.strip()
                break
        if not token:
            lines = [l.strip() for l in gp["output"].splitlines() if l.strip()]
            token = lines[-1] if lines else ""
    vd = run_subprocess(["node", str(NODE_CLI), "validate", str(ROYALTY_YAML)],
                        cwd=NODE_DIR, timeout=20, source="royalty-node")
    validate_ok = vd["returncode"] == 0
    return {"identity": identity, "token": token, "token_len": len(token),
            "validate_ok": validate_ok, "validate_output": vd["output"][-600:]}


# ── ThreatShield probe ───────────────────────────────────────────────────────
def threatshield_status() -> dict:
    health = _http_request("GET", f"http://127.0.0.1:{TS_PORT}/health", {}, timeout=3.0)
    metrics = _http_request("GET", f"http://127.0.0.1:{TS_PORT}/metrics", {}, timeout=3.0)
    out = {"url": THREATSHIELD_URL, "enabled": os.getenv("THREATSHIELD_ENABLED", "true").lower() not in ("false", "0", "no", "off"),
           "health": None, "metrics": None}
    if health.get("status") == 200:
        try:
            out["health"] = json.loads(health["body"].decode("utf-8"))
        except Exception:
            out["health"] = {"raw": health["body"].decode("utf-8", "ignore")[:200]}
    else:
        out["health"] = {"status": health.get("status"), "reachable": health.get("status") != 0}
    if metrics.get("status") == 200:
        try:
            out["metrics"] = json.loads(metrics["body"].decode("utf-8"))
        except Exception:
            out["metrics"] = {"raw": metrics["body"].decode("utf-8", "ignore")[:200]}
    else:
        out["metrics"] = {"status": metrics.get("status"),
                          "note": "metrics endpoint unavailable (running build may predate /metrics)"}
    ac = read_audit_chain(limit=200)
    out["gateway_threatshield_blocks"] = ac.get("by_reason", {}).get("threatshield", 0)
    out["gateway_waf_blocks"] = ac.get("by_reason", {}).get("waf", 0)
    return out


# =============================================================================
# HTTP handler
# =============================================================================
SECURITY_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "Permissions-Policy": ("camera=(),microphone=(),geolocation=(),accelerometer=(),"
                           "autoplay=(),battery=(),display-capture=(),document-domain=(),"
                           "encrypted-media=(),fullscreen=(),gamepad=(),gyroscope=(),"
                           "hid=(),idle-detection=(),magnetometer=(),midi=(),payment=(),"
                           "picture-in-picture=(),publickey-credentials-get=(),"
                           "screen-wake-lock=(),serial=(),speaker-selection=(),usb=(),"
                           "web-share=(),xr-spatial-tracking=()"),
    # script-src 'self' allows /static/app.js; style-src 'self' 'unsafe-inline'
    # permits inline element styles (status pills, etc.) without inline <script>
    "Content-Security-Policy": (
        "default-src 'self'; "
        "script-src 'self'; "
        "style-src 'self' 'unsafe-inline'; "
        "img-src 'self' data:; "
        "connect-src 'self'; "
        "frame-ancestors 'none'; "
        "base-uri 'none'; "
        "form-action 'self'"
    ),
}

STATIC_TYPES = {
    ".html": "text/html; charset=utf-8",
    ".css": "text/css; charset=utf-8",
    ".js": "text/javascript; charset=utf-8",
    ".json": "application/json; charset=utf-8",
    ".svg": "image/svg+xml",
    ".png": "image/png",
    ".ico": "image/x-icon",
    ".woff2": "font/woff2",
}


class Handler(BaseHTTPRequestHandler):
    server_version = "JAVA1KINDControlPanel/1.0"
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))

    # ── response helpers ────────────────────────────────────────────────────
    def _headers(self, status: int, content_type: str, length: Optional[int] = None,
                 extra: Optional[dict] = None) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        if length is not None:
            self.send_header("Content-Length", str(length))
        for k, v in SECURITY_HEADERS.items():
            self.send_header(k, v)
        if extra:
            for k, v in extra.items():
                self.send_header(k, v)
        self.end_headers()

    def send_json(self, obj: Any, status: int = 200, extra: Optional[dict] = None) -> None:
        data = json.dumps(obj, default=str).encode("utf-8")
        self._headers(status, "application/json; charset=utf-8", length=len(data), extra=extra)
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def send_error_json(self, status: int, message: str, corr_id: str,
                        extra: Optional[dict] = None) -> None:
        self.send_json({"error": message, "correlation_id": corr_id}, status=status, extra=extra)

    def send_static_file(self, path: Path) -> None:
        try:
            real = path.resolve()
        except Exception:
            self.send_error_json(404, "not found", uuid.uuid4().hex[:12])
            return
        static_root = STATIC_DIR.resolve()
        if not str(real).startswith(str(static_root)) or not real.exists() or not real.is_file():
            self.send_error_json(404, "not found", uuid.uuid4().hex[:12])
            return
        # Never inject the key into static files — it must not reach the browser.
        data = real.read_bytes()
        ctype = STATIC_TYPES.get(real.suffix, "application/octet-stream")
        self._headers(200, ctype, length=len(data), extra={'Cache-Control': 'no-store, no-cache, must-revalidate'})
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass

    # ── auth: session cookie ─────────────────────────────────────────────────
    def require_session(self) -> bool:
        """Validate the j1k_session cookie. Returns True if authenticated."""
        token = _get_session_token(self)
        if _session_validate(token):
            return True
        self.send_error_json(401, "unauthorized", uuid.uuid4().hex[:12])
        return False

    # ── GET ──────────────────────────────────────────────────────────────────
    def do_GET(self):
        try:
            self._route_get()
        except Exception:
            corr = uuid.uuid4().hex[:12]
            sys.stderr.write("Unhandled error [%s]:\n%s\n" % (corr, traceback.format_exc()))
            self.send_error_json(500, "internal error", corr)

    def do_POST(self):
        try:
            self._route_post()
        except Exception:
            corr = uuid.uuid4().hex[:12]
            sys.stderr.write("Unhandled error [%s]:\n%s\n" % (corr, traceback.format_exc()))
            self.send_error_json(500, "internal error", corr)

    def do_HEAD(self):
        try:
            path = self.path.split("?", 1)[0]
            if path == "/health":
                body = json.dumps({"status": "ok", "service": "control_panel", "version": PANEL_VERSION}).encode()
                self._headers(200, "application/json; charset=utf-8", length=len(body))
                return
            if path == "/" or path == "/index.html":
                p = STATIC_DIR / "index.html"
                self._headers(200, STATIC_TYPES[".html"], length=p.stat().st_size if p.exists() else 0)
                return
            if path.startswith("/static/"):
                name = path[len("/static/"):]
                if "/" in name or ".." in name or not (STATIC_DIR / name).is_file():
                    self._headers(404, "application/json; charset=utf-8", length=0)
                    return
                p = STATIC_DIR / name
                self._headers(200, STATIC_TYPES.get(p.suffix, "application/octet-stream"), length=p.stat().st_size)
                return
            token = _get_session_token(self)
            self._headers(200 if _session_validate(token) else 401,
                          "application/json; charset=utf-8", length=0)
        except Exception:
            self._headers(500, "application/json; charset=utf-8", length=0)

    def _route_get(self):
        path = self.path.split("?", 1)[0]
        if path == "/health":
            self.send_json({"status": "ok", "service": "control_panel", "version": PANEL_VERSION})
            return
        if path == "/" or path == "/index.html":
            self.send_static_file(STATIC_DIR / "index.html")
            return
        if path.startswith("/static/"):
            name = path[len("/static/"):]
            if "/" in name or ".." in name:
                self.send_error_json(404, "not found", uuid.uuid4().hex[:12])
                return
            self.send_static_file(STATIC_DIR / name)
            return
        # everything else requires a valid session cookie
        if not self.require_session():
            return

        if path == "/api/session":
            self.send_json({"ok": True, "version": PANEL_VERSION,
                            "environment": os.getenv("ENVIRONMENT", "development"),
                            "gateway_8787": gateway_status(),
                            "governance_8090_up": _port_listening(GOV_PORT),
                            "threatsuite_8900_up": _port_listening(TS_PORT)})
        elif path == "/api/lifecycle/status":
            self.send_json(lifecycle_status())
        elif path == "/api/gateway/status":
            self.send_json(gateway_status())
        elif path == "/api/gateway/audit":
            self.send_json(read_audit_chain(limit=25))
        elif path == "/api/generation/status":
            gen_count = 0
            gen_dir = ROOT / "generated_apis"
            if gen_dir.exists():
                gen_count = sum(1 for _ in gen_dir.iterdir() if _.is_dir())
            self.send_json({
                "generated_apis_count": gen_count,
                "attestations_count": len(list(ATTESTATIONS_DIR.glob("*.json"))) if ATTESTATIONS_DIR.exists() else 0,
                "qualification_summary": gov_get("/api/qualification/summary"),
                "qualification_latest": gov_get("/api/qualification/latest"),
            })
        elif path == "/api/qualification/summary":
            self.send_json(gov_get("/api/qualification/summary"))
        elif path == "/api/qualification/latest":
            self.send_json(gov_get("/api/qualification/latest"))
        elif path == "/api/attestations":
            self.send_json(read_attestations(limit=25))
        elif path == "/api/proof/tests":
            self.send_json(read_test_counts())
        elif path == "/api/proof/audit-chain":
            self.send_json(read_audit_chain(limit=25))
        elif path == "/api/proof/attestations":
            self.send_json(read_attestations(limit=25))
        elif path == "/api/proof/threatshield":
            self.send_json(threatshield_status())
        elif path == "/api/proof/overview":
            self.send_json({
                "tests": read_test_counts(),
                "qualification_summary": gov_get("/api/qualification/summary"),
                "audit_chain": read_audit_chain(limit=10),
                "attestations": read_attestations(limit=10),
                "threatshield": threatshield_status(),
            })
        elif path == "/api/royalty/python":
            res = run_royalty_python()
            audit_record("royalty.python.demo", "royalty_sdk/python", res, self._rid())
            self.send_json(res)
        elif path == "/api/royalty/node":
            identity = "panel-demo"
            q = self.path.split("?", 1)[1] if "?" in self.path else ""
            for kv in q.split("&"):
                if kv.startswith("identity="):
                    identity = kv[len("identity="):][:64]
            res = run_royalty_node(identity)
            audit_record("royalty.node.demo", "royalty_sdk/node", {"identity": identity}, self._rid())
            self.send_json(res)
        elif path == "/api/delivery/status":
            inv = ROOT / "tools" / "qualification" / "inventory.py"
            self.send_json({"inventory_module_present": inv.exists(),
                            "customer_generation_present": (ROOT / "tools" / "qualification" / "customer_generation.py").exists(),
                            "generated_apis_count": sum(1 for _ in (ROOT / "generated_apis").iterdir() if _.is_dir()) if (ROOT / "generated_apis").exists() else 0})
        elif path == "/api/audit":
            with _audit_conn() as db:
                rows = [dict(r) for r in db.execute(
                    "SELECT seq, ts, action, target, event_hash FROM panel_audit ORDER BY seq DESC LIMIT 100")]
            self.send_json({"records": rows, "integrity": audit_verify()})
        elif path == "/api/jobs":
            with _jobs_lock:
                self.send_json({"jobs": [{"id": jid, **{k: v for k, v in j.items() if k != "output"}} for jid, j in _jobs.items()]})
        elif path.startswith("/api/jobs/"):
            jid = path[len("/api/jobs/"):]
            j = job_status(jid)
            if not j:
                self.send_error_json(404, "job not found", uuid.uuid4().hex[:12])
            else:
                self.send_json(j)
        elif path == "/api/stream/logs":
            self._sse()
        else:
            self.send_error_json(404, "not found", uuid.uuid4().hex[:12])

    def _rid(self) -> str:
        return uuid.uuid4().hex[:12]

    # ── POST ─────────────────────────────────────────────────────────────────
    def _read_json(self) -> dict:
        length = int(self.headers.get("Content-Length", "0") or "0")
        if length == 0 or length > 1_000_000:
            return {}
        body = self.rfile.read(length)
        try:
            obj = json.loads(body.decode("utf-8"))
            return obj if isinstance(obj, dict) else {}
        except Exception:
            return {"_invalid": True}

    def _client_ip(self) -> str:
        return self.client_address[0] if self.client_address else "unknown"

    def _route_post(self):
        path = self.path.split("?", 1)[0]

        # ── /api/login: unauthenticated, validates key from body, issues cookie
        if path == "/api/login":
            ip = self._client_ip()
            if _login_rate_limit(ip):
                self.send_error_json(429, "too many login attempts — wait 5 minutes", self._rid())
                return
            data = self._read_json()
            if data.get("_invalid"):
                self.send_error_json(400, "invalid JSON body", self._rid())
                return
            provided_key = str(data.get("key", ""))
            _login_record_attempt(ip)
            if not constant_time_eq(provided_key, PANEL_KEY):
                audit_record("panel.login.failed", "session", {"ip": ip}, self._rid())
                self.send_error_json(401, "unauthorized", self._rid())
                return
            token = _session_create(ip)
            audit_record("panel.login", "session", {"ip": ip}, self._rid())
            # Issue HttpOnly SameSite=Strict cookie.
            # NOT Secure because panel.py sees plain HTTP from the Cloudflare tunnel;
            # TLS is terminated externally.
            cookie = (
                f"{SESSION_COOKIE_NAME}={token}; "
                f"HttpOnly; SameSite=Strict; Path=/; "
                f"Max-Age={SESSION_TTL_SECONDS}"
            )
            self.send_json({"ok": True, "message": "authenticated"},
                           extra={"Set-Cookie": cookie})
            return

        # ── /api/logout: invalidate session
        if path == "/api/logout":
            token = _get_session_token(self)
            if token:
                _session_invalidate(token)
                audit_record("panel.logout", "session", {}, self._rid())
            # Clear the cookie
            cookie = (
                f"{SESSION_COOKIE_NAME}=; "
                f"HttpOnly; SameSite=Strict; Path=/; Max-Age=0"
            )
            self.send_json({"ok": True}, extra={"Set-Cookie": cookie})
            return

        # All other POST endpoints require a valid session cookie
        if not self.require_session():
            return

        data = self._read_json()
        if data.get("_invalid"):
            self.send_error_json(400, "invalid JSON body", self._rid())
            return

        if path == "/api/lifecycle/start":
            audit_record("lifecycle.start", "platform", {}, self._rid())
            self.send_json(run_lifecycle("start"))
        elif path == "/api/lifecycle/stop":
            if not data.get("confirm"):
                self.send_json({"require_confirm": True,
                                "message": "Stopping services is destructive. Send {\"confirm\":true} to proceed."})
                return
            audit_record("lifecycle.stop", "platform", {}, self._rid())
            self.send_json(run_lifecycle("stop"))
        elif path == "/api/lifecycle/restart":
            if not data.get("confirm"):
                self.send_json({"require_confirm": True,
                                "message": "Restarting services is disruptive. Send {\"confirm\":true} to proceed."})
                return
            audit_record("lifecycle.restart", "platform", {}, self._rid())
            self.send_json(run_lifecycle("restart"))
        elif path == "/api/lifecycle/heal":
            audit_record("lifecycle.heal", "platform", {}, self._rid())
            self.send_json(run_lifecycle("heal"))

        elif path == "/api/gateway/start":
            res = gateway_start()
            audit_record("gateway.start", ":8787", res, self._rid())
            self.send_json(res)
        elif path == "/api/gateway/stop":
            if not data.get("confirm"):
                self.send_json({"require_confirm": True,
                                "message": "Send {\"confirm\":true} to stop the demo gateway."})
                return
            res = gateway_stop()
            audit_record("gateway.stop", ":8787", res, self._rid())
            self.send_json(res)
        elif path == "/api/gateway/probe":
            kind = data.get("kind", "benign")
            if kind not in PROBE_KINDS:
                self.send_error_json(400, "invalid kind", self._rid())
                return
            res = gateway_probe(kind)
            audit_record("gateway.probe", f":8787/{kind}", res, self._rid())
            self.send_json(res)

        elif path == "/api/generation/generate":
            try:
                count = int(data.get("count", 2))
            except (TypeError, ValueError):
                self.send_error_json(400, "count must be an integer 1-5", self._rid())
                return
            if not (1 <= count <= 5):
                self.send_error_json(400, "count must be 1-5", self._rid())
                return
            job = start_job("API_DESIGNER+engineer",
                            ["bash", str(API_DESIGNER)],
                            env_extra={"GENERATE_COUNT": str(count)}, cwd=ROOT, timeout=1200)
            audit_record("generation.generate", f"count={count}", {"job": job}, self._rid())
            self.send_json({"job": job, "note": "runs API_DESIGNER.SH; follow with engineer then qualify"})
        elif path == "/api/generation/engineer":
            job = start_job("api_engineer", ["bash", str(API_ENGINEER)],
                            env_extra={"API_FACTORY_ONCE": "1"}, cwd=ROOT, timeout=1200)
            audit_record("generation.engineer", "api_engineer.sh", {"job": job}, self._rid())
            self.send_json({"job": job})
        elif path == "/api/generation/qualify":
            target = data.get("target", "all")
            if target == "all":
                argv = [sys.executable, str(QUALIFY_WORKER), "--all"]
            elif DIR_RE.match(target):
                argv = [sys.executable, str(QUALIFY_WORKER), target]
            else:
                self.send_error_json(400, "invalid target (use 'all' or a safe dir name)", self._rid())
                return
            job = start_job("qualify_worker", argv, cwd=ROOT, timeout=3600)
            audit_record("generation.qualify", target, {"job": job}, self._rid())
            self.send_json({"job": job, "target": target})
        elif path == "/api/jobs/cancel":
            jid = data.get("job", "")
            with _jobs_lock:
                if jid in _jobs:
                    _jobs[jid]["cancel"] = True
            self.send_json({"ok": True, "job": jid})
        else:
            self.send_error_json(404, "not found", self._rid())

    # ── SSE ───────────────────────────────────────────────────────────────────
    def _sse(self):
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream; charset=utf-8")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "keep-alive")
        self.send_header("X-Accel-Buffering", "no")
        for k, v in SECURITY_HEADERS.items():
            self.send_header(k, v)
        self.end_headers()
        q, snapshot = subscribe()
        try:
            for e in snapshot[-50:]:
                self._sse_write(e)
            last_keepalive = time.time()
            while True:
                try:
                    e = q.get(timeout=15)
                    self._sse_write(e)
                except Empty:
                    if time.time() - last_keepalive > 15:
                        self.wfile.write(b": keepalive\n\n")
                        self.wfile.flush()
                        last_keepalive = time.time()
                except (BrokenPipeError, ConnectionResetError):
                    break
        finally:
            unsubscribe(q)

    def _sse_write(self, e: dict) -> None:
        payload = json.dumps(e, default=str)
        self.wfile.write(("data: " + payload + "\n\n").encode("utf-8"))
        self.wfile.flush()


# ── cleanup ──────────────────────────────────────────────────────────────────
def _cleanup():
    global _gateway_proc
    if _gateway_proc and _gateway_proc.poll() is None:
        try:
            _gateway_proc.terminate()
            _gateway_proc.wait(timeout=5)
        except Exception:
            try:
                _gateway_proc.kill()
            except Exception:
                pass


def main() -> int:
    _audit_init()
    import atexit, signal
    atexit.register(_cleanup)

    def _sig(*_a):
        _cleanup()
        raise SystemExit(0)
    for s in (signal.SIGINT, signal.SIGTERM):
        try:
            signal.signal(s, _sig)
        except Exception:
            pass

    server = ThreadingHTTPServer((PANEL_HOST, PANEL_PORT), Handler)
    server.daemon_threads = True
    sys.stderr.write(f"control_panel=http://{PANEL_HOST}:{PANEL_PORT}  (localhost only)\n")
    sys.stderr.write(f"  gateway demo :{GATEWAY_PORT} | governance :{GOV_PORT} | threatshield :{TS_PORT}\n")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        _cleanup()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
