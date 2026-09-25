#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Governance API and dashboard for the Software Production Operating System.
# =============================================================================

from __future__ import annotations

import hashlib
import json
import os
import sqlite3
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parents[3]
DB_PATH = ROOT / ".factory_state" / "factory.db"
STATIC_DIR = Path(__file__).resolve().parents[1] / "static"
COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
QUARANTINE_CACHE = {"created_at": 0.0, "payload": {"items": []}}


def run_factory(*args: str) -> dict:
    proc = subprocess.run([str(ROOT / "factory"), "--json", *args], cwd=ROOT, text=True, capture_output=True, timeout=30)
    try:
        payload = json.loads(proc.stdout or "{}")
    except json.JSONDecodeError:
        payload = {"stdout": proc.stdout}
    payload["returncode"] = proc.returncode
    if proc.stderr:
        payload["stderr"] = proc.stderr
    return payload


def conn() -> sqlite3.Connection:
    connection = sqlite3.connect(DB_PATH)
    connection.row_factory = sqlite3.Row
    return connection


def rows(query: str, params=()):
    with conn() as db:
        return [dict(row) for row in db.execute(query, params)]


def scalar(query: str, params=()) -> int:
    with conn() as db:
        row = db.execute(query, params).fetchone()
        return int(row[0]) if row else 0


def service_rows() -> list[dict]:
    services = []
    pids_dir = ROOT / ".factory_state" / "pids"
    for service in ("api_engineer", "api_regenerator", "governance_api", "api_gateway"):
        pid = None
        status = "stopped"
        pid_file = pids_dir / f"{service}.pid"
        if pid_file.exists():
            try:
                pid = int(pid_file.read_text(encoding="utf-8").strip())
                os.kill(pid, 0)
                status = "running"
            except Exception:
                status = "stale"
        services.append({"service": service, "pid": pid, "status": status})
    return services


def dashboard_status() -> dict:
    return {
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "supervisor": service_rows(),
        "modules": scalar("SELECT COUNT(*) FROM modules"),
        "registry_entries": scalar("SELECT COUNT(*) FROM registry_entries"),
        "tenants": scalar("SELECT COUNT(*) FROM tenants"),
        "attestations": scalar("SELECT COUNT(*) FROM attestations"),
        "policy_violations": scalar("SELECT COUNT(*) FROM policy_violations"),
        "quarantine_items": scalar("SELECT COUNT(*) FROM quarantine_decisions"),
        "security_findings": scalar("SELECT COUNT(*) FROM security_findings"),
        "endpoints": scalar("SELECT COUNT(*) FROM endpoint_inventory"),
        "jobs": scalar("SELECT COUNT(*) FROM jobs WHERE status='queued'"),
        "marketplace_items": scalar("SELECT COUNT(*) FROM marketplace_items"),
        "product_packages": scalar("SELECT COUNT(*) FROM product_packages"),
        "legal_documents": scalar("SELECT COUNT(*) FROM legal_documents"),
        "zero_trust_reports": scalar("SELECT COUNT(*) FROM zero_trust_reports"),
    }


def cached_quarantine() -> dict:
    now = time.time()
    if now - float(QUARANTINE_CACHE["created_at"]) < 60:
        return QUARANTINE_CACHE["payload"]
    payload = run_factory("quarantine", "list")
    QUARANTINE_CACHE["created_at"] = now
    QUARANTINE_CACHE["payload"] = payload
    return payload


def verify_api_key(headers) -> tuple[bool, str]:
    expected = os.getenv("GOVERNANCE_API_KEY", "dev-governance-key")
    provided = headers.get("X-API-Key", "")
    if expected == "dev-governance-key":
        return True, "platform"
    if not provided:
        return False, ""
    expected_hash = hashlib.sha256(expected.encode()).hexdigest()
    provided_hash = hashlib.sha256(provided.encode()).hexdigest()
    return expected_hash == provided_hash, "platform"


class Handler(BaseHTTPRequestHandler):
    server_version = "SPOSGovernanceAPI/1.0"

    def log_message(self, fmt, *args):
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))

    def send_json(self, payload: dict, status: int = 200):
        data = json.dumps(payload, indent=2, sort_keys=True).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(data)

    def send_static(self, name: str = "index.html"):
        path = (STATIC_DIR / name).resolve()
        if not str(path).startswith(str(STATIC_DIR.resolve())) or not path.exists():
            self.send_json({"error": "not found"}, 404)
            return
        data = path.read_bytes()
        content_type = "text/html; charset=utf-8" if path.suffix == ".html" else "text/plain; charset=utf-8"
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def require_auth(self) -> bool:
        ok, tenant = verify_api_key(self.headers)
        if not ok:
            self.send_json({"error": "unauthorized"}, 401)
            return False
        self.tenant = tenant
        return True

    def do_GET(self):
        parsed = urlparse(self.path)
        path = parsed.path
        if path in {"/", "/dashboard"}:
            self.send_static("index.html")
            return
        if path == "/health":
            self.send_json({"status": "ok", "service": "governance_api", "copyright": COPYRIGHT_TEXT})
            return
        if not self.require_auth():
            return
        if path == "/api/status":
            self.send_json(dashboard_status())
        elif path == "/api/modules":
            self.send_json({"modules": rows("SELECT * FROM modules ORDER BY name")})
        elif path == "/api/registry":
            self.send_json({"registry": rows("SELECT * FROM registry_entries ORDER BY name")})
        elif path == "/api/tenants":
            self.send_json({"tenants": rows("SELECT * FROM tenants ORDER BY id")})
        elif path == "/api/attestations":
            self.send_json({"attestations": rows("SELECT * FROM attestations ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/policy":
            self.send_json({"violations": rows("SELECT * FROM policy_violations ORDER BY created_at DESC LIMIT 500")})
        elif path == "/api/quarantine":
            self.send_json(cached_quarantine())
        elif path == "/api/billing":
            self.send_json({"billing": rows("SELECT * FROM billing_events ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/metering":
            self.send_json({"metering": rows("SELECT * FROM usage_events ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/compliance":
            files = sorted((ROOT / ".factory_state" / "compliance").glob("*.json"), reverse=True)
            self.send_json({"exports": [str(path.relative_to(ROOT)) for path in files[:200]]})
        elif path == "/api/security":
            self.send_json({"findings": rows("SELECT * FROM security_findings ORDER BY created_at DESC LIMIT 500")})
        elif path == "/api/endpoints":
            self.send_json({"endpoints": rows("SELECT * FROM endpoint_inventory ORDER BY module, route LIMIT 1000")})
        elif path == "/api/jobs":
            self.send_json({"jobs": rows("SELECT * FROM jobs ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/marketplace":
            self.send_json({"items": rows("SELECT * FROM marketplace_items ORDER BY module LIMIT 500")})
        elif path == "/api/releases":
            self.send_json({"releases": rows("SELECT * FROM releases ORDER BY created_at DESC LIMIT 200"), "products": rows("SELECT * FROM product_packages ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/invoices":
            self.send_json({"invoices": rows("SELECT * FROM invoices ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/verification":
            self.send_json({"events": rows("SELECT * FROM verification_events ORDER BY created_at DESC LIMIT 200")})
        elif path == "/api/legal":
            self.send_json({"documents": rows("SELECT * FROM legal_documents ORDER BY name, version DESC LIMIT 200")})
        elif path == "/api/zero-trust":
            self.send_json({"reports": rows("SELECT * FROM zero_trust_reports ORDER BY created_at DESC LIMIT 200"), "gateway_policies": rows("SELECT * FROM gateway_policies ORDER BY created_at DESC LIMIT 50")})
        elif path == "/api/audit-chain":
            self.send_json(run_factory("audit", "verify"))
        else:
            self.send_json({"error": "not found"}, 404)

    def do_POST(self):
        parsed = urlparse(self.path)
        path = parsed.path
        if not self.require_auth():
            return
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf-8") if length else ""
        data = json.loads(body or "{}")
        module = data.get("module", "")
        if path == "/api/actions/heal":
            self.send_json(run_factory("heal"))
        elif path == "/api/actions/build":
            self.send_json(run_factory("build", "module", module))
        elif path == "/api/actions/test":
            self.send_json(run_factory("test", "module", module))
        elif path == "/api/actions/deploy":
            self.send_json(run_factory("deploy", "module", module))
        elif path == "/api/actions/attest":
            self.send_json(run_factory("attest", "module", module))
        elif path == "/api/actions/release":
            self.send_json(run_factory("release", module))
        elif path == "/api/actions/productize":
            self.send_json(run_factory("productize", module))
        elif path == "/api/actions/compliance":
            self.send_json(run_factory("compliance", "export", module))
        elif path == "/api/actions/security-scan":
            self.send_json(run_factory("security", "scan", module))
        elif path == "/api/actions/zero-trust":
            self.send_json(run_factory("zero-trust", "check", module))
        elif path == "/api/actions/legal-generate":
            self.send_json(run_factory("legal", "generate"))
        elif path == "/api/actions/gateway-policy":
            self.send_json(run_factory("gateway", "policy"))
        elif path == "/api/actions/discover-endpoints":
            self.send_json(run_factory("endpoints", "discover", module))
        elif path == "/api/actions/queue":
            self.send_json(run_factory("queue", "submit", data.get("job_type", "security"), module))
        elif path == "/api/actions/queue-run-once":
            self.send_json(run_factory("queue", "run-once"))
        elif path == "/api/actions/verify":
            self.send_json(run_factory("verify", "artifact", data.get("path", "")))
        elif path == "/api/actions/publish":
            self.send_json(run_factory("marketplace", "publish", module, "--category", data.get("category", "api"), "--price", data.get("price", "Contact sales")))
        elif path == "/api/actions/invoice":
            self.send_json(run_factory("billing", "invoice", data.get("tenant", "platform")))
        elif path == "/api/actions/generate":
            self.send_json(run_factory("generate", "api", data.get("name", "Generated API"), "--language", data.get("language", "python"), "--tenant", data.get("tenant", "platform")))
        else:
            self.send_json({"error": "not found"}, 404)


def main():
    run_factory("registry", "sync")
    host = os.getenv("GOVERNANCE_HOST", "0.0.0.0")
    port = int(os.getenv("GOVERNANCE_PORT", "8765"))
    server = ThreadingHTTPServer((host, port), Handler)
    print(f"governance_api=http://{host}:{port}")
    server.serve_forever()


if __name__ == "__main__":
    main()

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
