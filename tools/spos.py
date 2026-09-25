#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Software Production Operating System core.
# =============================================================================

from __future__ import annotations

import argparse
import base64
import csv
import fnmatch
import hashlib
import hmac
import json
import os
import re
import secrets
import shutil
import sqlite3
import subprocess
import sys
import tarfile
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional, Sequence, Tuple

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
ROOT = Path(__file__).resolve().parents[1]
STATE_DIR = ROOT / ".factory_state"
DB_PATH = STATE_DIR / "factory.db"
REGISTRY_JSON = STATE_DIR / "polyglot_registry.json"
ATTESTATIONS_DIR = STATE_DIR / "attestations"
COMPLIANCE_DIR = STATE_DIR / "compliance"
RELEASES_DIR = ROOT / "releases"
KEYS_DIR = STATE_DIR / "keys"
DEPLOYMENTS_DIR = STATE_DIR / "deployments"
QUARANTINE_DIR = STATE_DIR / "quarantine"
PRODUCTS_DIR = RELEASES_DIR / "products"
REPORTS_DIR = STATE_DIR / "reports"
LEGAL_DIR = STATE_DIR / "legal"
GATEWAY_DIR = STATE_DIR / "gateway"
MESH_DIR = STATE_DIR / "mesh"
VAULT_DIR = STATE_DIR / "vault"
TRAVERSAL_PATH = ROOT / ".factory_traversal.yml"
MODULES_PATH = ROOT / ".factory_modules.yml"
PLUGINS_DIR = STATE_DIR / "plugins"

ANSI = {
    "green": "\033[32m",
    "yellow": "\033[33m",
    "red": "\033[31m",
    "blue": "\033[34m",
    "bold": "\033[1m",
    "reset": "\033[0m",
}

QUARANTINE_PATTERNS = [
    ("archives", ["*.zip", "*.tar", "*.tar.gz", "*.tgz", "*.7z", "*.gz", "*.iso", "*.img"]),
    ("keys", ["*.pem", "*.key", "*.p12", "*.pfx", "id_rsa", "id_ed25519"]),
    ("env", [".env", ".env.*", "*.env"]),
    ("rootfs", ["rootfs", "fixroot", "kernel-src", "royal-kernel", "royal-os", "royal-cognitiveos"]),
    ("logs", ["logs", "*.log", "*.pid"]),
    ("build_cache", [".venv", "__pycache__", ".pytest_cache", "node_modules", "target", "build", "dist", ".build", "out"]),
    ("duplicated_snapshots", ["polyglot_algorithm_suite/polyglot_algorithm_suite/*", "* copy.*", "* backup*"]),
    ("vendor", ["vendor", "third_party", "site-packages", ".m2"]),
]


@dataclass
class Output:
    json_mode: bool = False
    no_color: bool = False

    def color(self, value: str, color: str) -> str:
        if self.no_color or self.json_mode:
            return value
        return f"{ANSI[color]}{value}{ANSI['reset']}"

    def emit(self, payload: Any, *, status: str = "ok") -> None:
        if self.json_mode:
            print(json.dumps(payload, indent=2, sort_keys=True))
            return
        if isinstance(payload, str):
            print(payload)
        else:
            prefix = self.color(status.upper(), "green" if status == "ok" else "red")
            print(f"{prefix} {json.dumps(payload, indent=2, sort_keys=True)}")


def utc_now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def rel(path: Path) -> str:
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def ensure_dirs() -> None:
    for path in (STATE_DIR, ATTESTATIONS_DIR, COMPLIANCE_DIR, RELEASES_DIR, PRODUCTS_DIR, REPORTS_DIR, LEGAL_DIR, GATEWAY_DIR, MESH_DIR, VAULT_DIR, KEYS_DIR, DEPLOYMENTS_DIR, QUARANTINE_DIR, PLUGINS_DIR):
        path.mkdir(parents=True, exist_ok=True)


def run(command: Sequence[str], *, check: bool = True, capture: bool = True, env: Optional[Dict[str, str]] = None) -> subprocess.CompletedProcess[str]:
    merged_env = os.environ.copy()
    if env:
        merged_env.update(env)
    return subprocess.run(command, cwd=ROOT, text=True, capture_output=capture, check=check, env=merged_env)


def git_value(*args: str) -> str:
    try:
        return run(["git", *args]).stdout.strip()
    except Exception:
        return "unknown"


def db() -> sqlite3.Connection:
    ensure_dirs()
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA foreign_keys=ON")
    return conn


def init_db() -> None:
    with db() as conn:
        conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS modules (
              name TEXT PRIMARY KEY,
              path TEXT NOT NULL,
              owner TEXT NOT NULL DEFAULT 'Devin B. Royal',
              purpose TEXT NOT NULL DEFAULT '',
              version TEXT NOT NULL DEFAULT '1.0.0',
              language TEXT NOT NULL DEFAULT 'mixed',
              domain TEXT NOT NULL DEFAULT 'platform',
              tenant TEXT NOT NULL DEFAULT 'platform',
              license TEXT NOT NULL DEFAULT 'Proprietary',
              build_status TEXT NOT NULL DEFAULT 'unknown',
              test_status TEXT NOT NULL DEFAULT 'unknown',
              deployment_status TEXT NOT NULL DEFAULT 'not-deployed',
              attestation_digest TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS registry_entries (
              global_id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              namespace TEXT NOT NULL UNIQUE,
              kind TEXT NOT NULL,
              language TEXT NOT NULL,
              module_path TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'active',
              tenant TEXT NOT NULL DEFAULT 'platform',
              license TEXT NOT NULL DEFAULT 'Proprietary',
              attestation_digest TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS tenants (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              plan TEXT NOT NULL DEFAULT 'platform',
              status TEXT NOT NULL DEFAULT 'active',
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS users (
              id TEXT PRIMARY KEY,
              tenant_id TEXT NOT NULL,
              email TEXT NOT NULL,
              role TEXT NOT NULL,
              password_hash TEXT,
              created_at TEXT NOT NULL,
              FOREIGN KEY (tenant_id) REFERENCES tenants(id)
            );
            CREATE TABLE IF NOT EXISTS api_keys (
              id TEXT PRIMARY KEY,
              tenant_id TEXT NOT NULL,
              name TEXT NOT NULL,
              key_hash TEXT NOT NULL,
              scopes TEXT NOT NULL,
              created_at TEXT NOT NULL,
              revoked_at TEXT,
              FOREIGN KEY (tenant_id) REFERENCES tenants(id)
            );
            CREATE TABLE IF NOT EXISTS usage_events (
              id TEXT PRIMARY KEY,
              tenant_id TEXT NOT NULL,
              subject TEXT NOT NULL,
              units REAL NOT NULL,
              metadata TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS billing_events (
              id TEXT PRIMARY KEY,
              tenant_id TEXT NOT NULL,
              subject TEXT NOT NULL,
              amount REAL NOT NULL,
              metadata TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS audit_logs (
              id TEXT PRIMARY KEY,
              actor TEXT NOT NULL,
              action TEXT NOT NULL,
              target TEXT NOT NULL,
              metadata TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS audit_chain (
              sequence INTEGER PRIMARY KEY AUTOINCREMENT,
              event_id TEXT NOT NULL,
              previous_hash TEXT NOT NULL,
              event_hash TEXT NOT NULL,
              payload TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS attestations (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              path TEXT NOT NULL,
              digest TEXT NOT NULL,
              signature TEXT,
              signature_algorithm TEXT NOT NULL,
              provenance_path TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS policy_violations (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              rule TEXT NOT NULL,
              severity TEXT NOT NULL,
              message TEXT NOT NULL,
              suggestion TEXT NOT NULL,
              path TEXT,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS quarantine_decisions (
              path TEXT PRIMARY KEY,
              category TEXT NOT NULL,
              decision TEXT NOT NULL,
              reason TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS releases (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              path TEXT NOT NULL,
              checksum TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS deployments (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              target TEXT NOT NULL,
              manifest_path TEXT NOT NULL,
              status TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS endpoint_inventory (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              method TEXT NOT NULL,
              route TEXT NOT NULL,
              auth_required INTEGER NOT NULL DEFAULT 1,
              documented INTEGER NOT NULL DEFAULT 0,
              shadow INTEGER NOT NULL DEFAULT 0,
              source_path TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS security_findings (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              category TEXT NOT NULL,
              severity TEXT NOT NULL,
              message TEXT NOT NULL,
              evidence TEXT NOT NULL,
              suggestion TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS jobs (
              id TEXT PRIMARY KEY,
              job_type TEXT NOT NULL,
              module TEXT NOT NULL,
              status TEXT NOT NULL,
              payload TEXT NOT NULL,
              result TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS marketplace_items (
              module TEXT PRIMARY KEY,
              category TEXT NOT NULL,
              price TEXT NOT NULL,
              summary TEXT NOT NULL,
              license TEXT NOT NULL,
              status TEXT NOT NULL,
              published_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS pricing_plans (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              monthly_price REAL NOT NULL,
              included_units REAL NOT NULL,
              overage_rate REAL NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS invoices (
              id TEXT PRIMARY KEY,
              tenant_id TEXT NOT NULL,
              amount REAL NOT NULL,
              currency TEXT NOT NULL,
              status TEXT NOT NULL,
              path TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS verification_events (
              id TEXT PRIMARY KEY,
              artifact_path TEXT NOT NULL,
              status TEXT NOT NULL,
              checks TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS product_packages (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              path TEXT NOT NULL,
              checksum TEXT NOT NULL,
              demo_url TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS legal_documents (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              version TEXT NOT NULL,
              path TEXT NOT NULL,
              checksum TEXT NOT NULL,
              active INTEGER NOT NULL DEFAULT 1,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS gateway_policies (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              path TEXT NOT NULL,
              checksum TEXT NOT NULL,
              active INTEGER NOT NULL DEFAULT 1,
              created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS zero_trust_reports (
              id TEXT PRIMARY KEY,
              module TEXT NOT NULL,
              status TEXT NOT NULL,
              path TEXT NOT NULL,
              checksum TEXT NOT NULL,
              created_at TEXT NOT NULL
            );
            """
        )
        now = utc_now()
        conn.execute(
            "INSERT OR IGNORE INTO tenants(id, name, plan, status, created_at) VALUES (?, ?, ?, ?, ?)",
            ("platform", "Platform Tenant", "enterprise", "active", now),
        )
        conn.execute(
            "INSERT OR IGNORE INTO users(id, tenant_id, email, role, created_at) VALUES (?, ?, ?, ?, ?)",
            ("platform-admin", "platform", "admin@api-factory.local", "owner", now),
        )
        conn.execute(
            "INSERT OR IGNORE INTO pricing_plans(id, name, monthly_price, included_units, overage_rate, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            ("starter", "Starter", 299.0, 100000.0, 0.002, now),
        )
        conn.execute(
            "INSERT OR IGNORE INTO pricing_plans(id, name, monthly_price, included_units, overage_rate, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            ("enterprise", "Enterprise", 2500.0, 2500000.0, 0.0005, now),
        )
    sync_manifest_modules()


def sync_manifest_modules() -> None:
    modules = parse_module_manifest() if MODULES_PATH.exists() else {}
    if not modules:
        return
    now = utc_now()
    with sqlite3.connect(DB_PATH) as conn:
        for name, module in modules.items():
            path = module.get("path", ".")
            actual_path = ROOT / path
            conn.execute(
                """
                INSERT INTO modules(name, path, owner, purpose, language, domain, tenant, license, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(name) DO UPDATE SET
                  path=excluded.path, owner=excluded.owner, purpose=excluded.purpose,
                  language=excluded.language, license=excluded.license, updated_at=excluded.updated_at
                """,
                (
                    name,
                    path,
                    module.get("owner", "Devin B. Royal"),
                    module.get("purpose", ""),
                    detect_language(actual_path) if actual_path.exists() else "mixed",
                    "platform",
                    "platform",
                    module.get("license", "Proprietary"),
                    now,
                    now,
                ),
            )


def audit(action: str, target: str, metadata: Optional[Dict[str, Any]] = None, actor: str = "factory-cli") -> None:
    init_db()
    record_id = hashlib.sha256(f"{action}|{target}|{utc_now()}|{secrets.token_hex(4)}".encode()).hexdigest()[:24]
    created_at = utc_now()
    payload = {"id": record_id, "actor": actor, "action": action, "target": target, "metadata": metadata or {}, "created_at": created_at}
    with db() as conn:
        conn.execute(
            "INSERT INTO audit_logs(id, actor, action, target, metadata, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            (record_id, actor, action, target, json.dumps(metadata or {}, sort_keys=True), created_at),
        )
        previous = conn.execute("SELECT event_hash FROM audit_chain ORDER BY sequence DESC LIMIT 1").fetchone()
        previous_hash = previous["event_hash"] if previous else "GENESIS"
        canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"))
        event_hash = hashlib.sha256(f"{previous_hash}|{canonical}".encode("utf-8")).hexdigest()
        conn.execute(
            "INSERT INTO audit_chain(event_id, previous_hash, event_hash, payload, created_at) VALUES (?, ?, ?, ?, ?)",
            (record_id, previous_hash, event_hash, canonical, created_at),
        )


def verify_audit_chain() -> Dict[str, Any]:
    init_db()
    checked = 0
    previous_hash = "GENESIS"
    failures = []
    with db() as conn:
        for row in conn.execute("SELECT sequence, event_id, previous_hash, event_hash, payload FROM audit_chain ORDER BY sequence"):
            checked += 1
            expected = hashlib.sha256(f"{previous_hash}|{row['payload']}".encode("utf-8")).hexdigest()
            if row["previous_hash"] != previous_hash or row["event_hash"] != expected:
                failures.append({"sequence": row["sequence"], "event_id": row["event_id"], "expected": expected, "actual": row["event_hash"]})
            previous_hash = row["event_hash"]
    return {"status": "valid" if not failures else "invalid", "events_checked": checked, "failures": failures, "head": previous_hash}


def parse_module_manifest() -> Dict[str, Dict[str, Any]]:
    modules: Dict[str, Dict[str, Any]] = {}
    if not MODULES_PATH.exists():
        return modules
    current: Dict[str, Any] = {}
    for raw in MODULES_PATH.read_text(encoding="utf-8").splitlines():
        line = raw.rstrip()
        stripped = line.strip()
        if stripped.startswith("- name:"):
            if current.get("name"):
                modules[current["name"]] = current
            current = {"name": stripped.split(":", 1)[1].strip().strip('"')}
        elif current and ":" in stripped and not stripped.startswith("#"):
            key, value = stripped.split(":", 1)
            value = value.strip().strip('"')
            if key in {"path", "owner", "purpose", "license"}:
                current[key] = value
    if current.get("name"):
        modules[current["name"]] = current
    return modules


def detect_language(path: Path) -> str:
    if (path / "pom.xml").exists() or any(path.glob("**/*.java")):
        return "java"
    if (path / "requirements.txt").exists() or any(path.glob("**/*.py")):
        return "python"
    if (path / "package.json").exists():
        return "node"
    if (path / "Cargo.toml").exists():
        return "rust"
    return "mixed"


def module_path(name: str) -> Path:
    manifest = parse_module_manifest()
    if name in manifest:
        return (ROOT / manifest[name].get("path", ".")).resolve()
    direct = ROOT / name
    if direct.exists():
        return direct.resolve()
    generated = ROOT / "generated_apis" / name
    if generated.exists():
        implementations = [p for p in generated.iterdir() if p.is_dir()]
        if len(implementations) == 1:
            return implementations[0].resolve()
        return generated.resolve()
    raise SystemExit(f"module not found: {name}")


def sync_registry() -> Dict[str, Any]:
    proc = run(["python3", "tools/factory_platform.py", "registry", "check", "--bootstrap"])
    summary = json.loads(proc.stdout)
    registry = json.loads(REGISTRY_JSON.read_text(encoding="utf-8")) if REGISTRY_JSON.exists() else {"entries": []}
    init_db()
    now = utc_now()
    with db() as conn:
        for entry in registry.get("entries", []):
            conn.execute(
                """
                INSERT INTO registry_entries(global_id, name, namespace, kind, language, module_path, status, tenant, license, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(global_id) DO UPDATE SET
                  name=excluded.name, namespace=excluded.namespace, kind=excluded.kind,
                  language=excluded.language, module_path=excluded.module_path,
                  status=excluded.status, updated_at=excluded.updated_at
                """,
                (
                    entry["global_id"],
                    entry["name"],
                    entry["namespace"],
                    entry["kind"],
                    entry["language"],
                    entry["owning_suite_path"],
                    entry.get("status", "active"),
                    "platform",
                    "Proprietary",
                    now,
                    now,
                ),
            )
            conn.execute(
                """
                INSERT INTO modules(name, path, language, domain, tenant, license, purpose, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(name) DO UPDATE SET path=excluded.path, language=excluded.language, updated_at=excluded.updated_at
                """,
                (entry["name"], entry["owning_suite_path"], entry["language"], "generated", "platform", "Proprietary", f"{entry['kind']} generated by API Factory", now, now),
            )
    return summary


def list_modules() -> List[Dict[str, Any]]:
    sync_registry()
    with db() as conn:
        return [dict(row) for row in conn.execute("SELECT * FROM modules ORDER BY name")]


def iter_files(path: Path) -> Iterable[Path]:
    if path.is_file():
        yield path
        return
    for current, dirnames, filenames in os.walk(path):
        current_path = Path(current)
        dirnames[:] = [d for d in dirnames if d not in {".git", ".venv", "node_modules", "target", "__pycache__", ".pytest_cache"}]
        for filename in filenames:
            file_path = current_path / filename
            if file_path.is_file() and not file_path.is_symlink():
                yield file_path


def text_file(path: Path) -> bool:
    if path.suffix.lower() in {".py", ".java", ".sh", ".yml", ".yaml", ".md", ".txt", ".xml", ".toml", ".conf", ".cfg", ".sql", ".json"}:
        return True
    if path.name in {"Makefile", "Dockerfile"}:
        return True
    try:
        return b"\0" not in path.read_bytes()[:4096]
    except OSError:
        return False


def quarantine_category(path: Path) -> Optional[Tuple[str, str]]:
    path_rel = rel(path)
    name = path.name
    for category, patterns in QUARANTINE_PATTERNS:
        for pattern in patterns:
            if fnmatch.fnmatch(name, pattern) or fnmatch.fnmatch(path_rel, pattern) or pattern in path.parts:
                return category, f"matched pattern {pattern}"
    return None


def quarantine_list() -> List[Dict[str, str]]:
    init_db()
    decisions = {}
    with db() as conn:
        for row in conn.execute("SELECT path, decision FROM quarantine_decisions"):
            decisions[row["path"]] = row["decision"]
    results = []
    for current, dirnames, filenames in os.walk(ROOT):
        current_path = Path(current)
        if ".git" in current_path.parts:
            dirnames[:] = []
            continue
        for dirname in list(dirnames):
            child = current_path / dirname
            matched = quarantine_category(child)
            if matched:
                path_rel = rel(child)
                if decisions.get(path_rel) != "allow":
                    results.append({"path": path_rel, "category": matched[0], "reason": matched[1], "decision": decisions.get(path_rel, "deny-default")})
                    dirnames.remove(dirname)
        for filename in filenames:
            path = current_path / filename
            matched = quarantine_category(path)
            if matched:
                path_rel = rel(path)
                if decisions.get(path_rel) != "allow":
                    results.append({"path": path_rel, "category": matched[0], "reason": matched[1], "decision": decisions.get(path_rel, "deny-default")})
    return sorted(results, key=lambda item: item["path"])


def policy_check(module: str, strict: bool = True) -> Dict[str, Any]:
    init_db()
    path = module_path(module)
    violations = []

    if not path.exists():
        violations.append(("module_exists", "critical", "Module path does not exist.", "Create or register the module first.", str(path)))
    secret_patterns = [
        "super" + "secretkey",
        "postgres://provenance:" + "password",
        "BEGIN RSA " + "PRIVATE KEY",
        "BEGIN OPENSSH " + "PRIVATE KEY",
    ]
    has_license = False
    has_tests = False
    has_health = False
    has_openapi = False
    has_royalty = False
    has_tenant = False
    has_attestation = False
    missing_copyright = []
    for file_path in iter_files(path):
        rel_path = rel(file_path)
        if file_path.name.lower().startswith("license") or "license" in file_path.name.lower():
            has_license = True
        if "test" in file_path.name.lower() or "/tests/" in rel_path:
            has_tests = True
        if file_path.name in {"royalty.yaml", "royalty.yml"}:
            has_royalty = True
        if "attestation" in rel_path or file_path.name == "attestation.json":
            has_attestation = True
        if not text_file(file_path):
            continue
        try:
            text = file_path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        if any(pattern in text for pattern in secret_patterns):
            violations.append(("no_secrets", "critical", f"Tracked secret-like value found in {rel_path}.", "Move the value to an environment variable or secret manager.", rel_path))
        if COPYRIGHT_TEXT not in text[:600] and file_path.suffix.lower() in {".py", ".java", ".sh", ".yml", ".yaml", ".md", ".txt", ".xml", ".toml", ".conf", ".cfg", ".sql"}:
            missing_copyright.append(rel_path)
        lower = text.lower()
        has_health = has_health or "/health" in lower or "health(" in lower
        has_openapi = has_openapi or "openapi" in lower
        has_tenant = has_tenant or "tenant" in lower or "x-tenant-id" in lower
    if missing_copyright:
        violations.append(("copyright_header", "high", f"{len(missing_copyright)} text files lack the canonical copyright header.", "Run apply_copyright_headers.sh on the module.", missing_copyright[0]))
    checks = [
        (has_license, "license_entry", "Required license entry is missing.", "Add LICENSE or a manifest license entry."),
        (has_tests, "required_tests", "Required tests are missing.", "Add tests and a runnable test command."),
        (has_health, "health_endpoint", "Required health endpoint is missing.", "Add /health or equivalent health check."),
        (has_openapi, "openapi_spec", "Required OpenAPI spec/customization is missing.", "Add OpenAPI metadata or generated openapi.json."),
        (has_royalty, "royalty_spec", "Required Royalty Specification file is missing.", "Add royalty.yaml."),
        (has_tenant, "tenant_boundary", "Required tenant boundary is missing.", "Add tenant-aware middleware or X-Tenant-ID enforcement."),
        (has_attestation, "required_attestation", "Module-local attestation metadata is missing.", "Run factory attest module NAME or add attestation metadata."),
    ]
    for ok, rule, msg, suggestion in checks:
        if not ok:
            violations.append((rule, "high", msg, suggestion, rel(path)))
    sync = sync_registry()
    if sync.get("duplicates"):
        violations.append(("duplicate_namespaces", "critical", "Duplicate registry namespaces detected.", "Run polyglot_registry_check.sh and rename conflicting modules.", rel(REGISTRY_JSON)))

    with db() as conn:
        conn.execute("DELETE FROM policy_violations WHERE module = ?", (module,))
        for rule, severity, message, suggestion, item_path in violations:
            conn.execute(
                "INSERT INTO policy_violations(id, module, rule, severity, message, suggestion, path, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                (hashlib.sha256(f"{module}|{rule}|{item_path}|{utc_now()}".encode()).hexdigest()[:24], module, rule, severity, message, suggestion, item_path, utc_now()),
            )
    return {"module": module, "path": rel(path), "status": "pass" if not violations else "fail", "violations": [dict(rule=r, severity=s, message=m, suggestion=sg, path=p) for r, s, m, sg, p in violations]}


def require_policy(module: str, operation: str, out: Output) -> None:
    result = policy_check(module)
    if result["violations"]:
        out.emit({"operation": operation, **result}, status="failed")
        raise SystemExit(3)


def ensure_keypair() -> Tuple[Path, Path]:
    ensure_dirs()
    private_key = KEYS_DIR / ("factory_signing" + ".key")
    public_key = KEYS_DIR / "factory_signing.pub"
    if not private_key.exists():
        key = secrets.token_bytes(32)
        private_key.write_text(base64.urlsafe_b64encode(key).decode("ascii") + "\n", encoding="utf-8")
        private_key.chmod(0o600)
        public_key.write_text(hashlib.sha256(key).hexdigest() + "\n", encoding="utf-8")
    return private_key, public_key


def key_bytes() -> bytes:
    private_key, _ = ensure_keypair()
    return base64.urlsafe_b64decode(private_key.read_text(encoding="utf-8").strip().encode("ascii"))


def hash_module(path: Path) -> Tuple[str, List[Dict[str, Any]]]:
    digest = hashlib.sha256()
    files = []
    for file_path in sorted(iter_files(path), key=lambda p: rel(p)):
        if quarantine_category(file_path):
            continue
        try:
            data = file_path.read_bytes()
        except OSError:
            continue
        file_digest = hashlib.sha256(data).hexdigest()
        files.append({"path": rel(file_path), "sha256": file_digest, "bytes": len(data)})
        digest.update(rel(file_path).encode() + b"\0" + file_digest.encode() + b"\0")
    return digest.hexdigest(), files


def attest_module(module: str) -> Dict[str, Any]:
    path = module_path(module)
    digest, files = hash_module(path)
    key = key_bytes()
    record = {
        "schema_version": "spos-attestation-v1",
        "module": module,
        "module_path": rel(path),
        "source_commit": git_value("rev-parse", "HEAD"),
        "source_status": git_value("status", "--short"),
        "build_time": utc_now(),
        "builder_identity": "software-production-operating-system",
        "artifact_digest": digest,
        "files": files,
        "slsa": {
            "build_type": "api-factory/local",
            "predicate_type": "https://slsa.dev/provenance/v1",
            "materials": [{"uri": "git+file://" + str(ROOT), "digest": {"sha1": git_value("rev-parse", "HEAD")}}],
        },
        "copyright": COPYRIGHT_TEXT,
    }
    payload = json.dumps(record, sort_keys=True, separators=(",", ":")).encode()
    signature = hmac.new(key, payload, hashlib.sha256).hexdigest()
    record["signature"] = signature
    record["signature_algorithm"] = "hmac-sha256-local-key"
    safe = "".join(ch if ch.isalnum() or ch in "._-" else "-" for ch in module)
    output = ATTESTATIONS_DIR / f"{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}-{safe}.json"
    output.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    with db() as conn:
        conn.execute(
            "INSERT INTO attestations(id, module, path, digest, signature, signature_algorithm, provenance_path, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            (hashlib.sha256(f"{module}|{digest}|{utc_now()}".encode()).hexdigest()[:24], module, rel(path), digest, signature, "hmac-sha256-local-key", rel(output), utc_now()),
        )
        conn.execute("UPDATE modules SET attestation_digest=?, updated_at=? WHERE name=?", (digest, utc_now(), module))
    audit("attest", module, {"digest": digest, "path": rel(output)})
    return {"module": module, "attestation": str(output), "digest": digest, "signature": signature}


def verify_attestation(path: Path) -> Dict[str, Any]:
    record = json.loads(path.read_text(encoding="utf-8"))
    signature = record.pop("signature", "")
    record.pop("signature_algorithm", None)
    payload = json.dumps(record, sort_keys=True, separators=(",", ":")).encode()
    expected = hmac.new(key_bytes(), payload, hashlib.sha256).hexdigest()
    ok = hmac.compare_digest(signature, expected)
    return {"attestation": str(path), "status": "valid" if ok else "invalid", "expected": expected, "actual": signature}


def build_sbom(module: str, path: Path) -> Dict[str, Any]:
    components = []
    for file_path in iter_files(path):
        if file_path.name in {"requirements.txt", "pom.xml", "package.json", "Cargo.toml"}:
            components.append({"path": rel(file_path), "type": "dependency-manifest", "sha256": hashlib.sha256(file_path.read_bytes()).hexdigest()})
    return {"schema": "spos-sbom-v1", "module": module, "generated_at": utc_now(), "components": components}


def release_module(module: str, out: Output) -> Dict[str, Any]:
    require_policy(module, "release", out)
    path = module_path(module)
    attestation = attest_module(module)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    safe = "".join(ch if ch.isalnum() or ch in "._-" else "-" for ch in module)
    work = STATE_DIR / "release_work" / f"{safe}-{stamp}"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    source_dir = work / "source"
    if path.is_dir():
        shutil.copytree(path, source_dir, ignore=shutil.ignore_patterns(".venv", "__pycache__", ".pytest_cache", "target", "node_modules"))
    else:
        source_dir.mkdir()
        shutil.copy2(path, source_dir / path.name)
    sbom = build_sbom(module, path)
    (work / "SBOM.json").write_text(json.dumps(sbom, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    (work / "attestation.json").write_text(Path(attestation["attestation"]).read_text(encoding="utf-8"), encoding="utf-8")
    compliance = {"module": module, "generated_at": utc_now(), "policy": policy_check(module), "attestation_digest": attestation["digest"]}
    (work / "COMPLIANCE.json").write_text(json.dumps(compliance, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    (work / "DOCKER_IMAGE_METADATA.json").write_text(json.dumps({"module": module, "image": f"api-factory/{safe}:local", "created_at": utc_now()}, indent=2) + "\n", encoding="utf-8")
    (work / "deployment-manifest.json").write_text(json.dumps({"module": module, "target": "customer-runtime", "created_at": utc_now()}, indent=2) + "\n", encoding="utf-8")
    if (path / "README.md").exists():
        shutil.copy2(path / "README.md", work / "README.md")
    else:
        (work / "README.md").write_text(f"# {module}\n\n{COPYRIGHT_TEXT}\n", encoding="utf-8")
    if (path / "LICENSE").exists():
        shutil.copy2(path / "LICENSE", work / "LICENSE")
    else:
        (work / "LICENSE").write_text(COPYRIGHT_TEXT + "\n", encoding="utf-8")
    archive = RELEASES_DIR / f"{safe}-{stamp}.tar.gz"
    with tarfile.open(archive, "w:gz") as tar:
        tar.add(work, arcname=f"{safe}-{stamp}")
    checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
    (RELEASES_DIR / f"{archive.name}.sha256").write_text(f"{checksum}  {archive.name}\n", encoding="utf-8")
    with db() as conn:
        conn.execute("INSERT INTO releases(id, module, path, checksum, created_at) VALUES (?, ?, ?, ?, ?)", (hashlib.sha256(f"{module}|{checksum}".encode()).hexdigest()[:24], module, rel(archive), checksum, utc_now()))
    audit("release", module, {"archive": rel(archive), "checksum": checksum})
    return {"module": module, "release": str(archive), "checksum": checksum, "attestation": attestation["attestation"]}


def write_json(path: Path, payload: Dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    payload.setdefault("copyright", COPYRIGHT_TEXT)
    path.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def write_text_artifact(path: Path, title: str, body: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(f"# {COPYRIGHT_TEXT}\n\n# {title}\n\n{body.rstrip()}\n\n# {COPYRIGHT_TEXT}\n", encoding="utf-8")


LEGAL_TEMPLATES = {
    "EULA": "End-user license terms for proprietary API Factory products. Grants limited, non-transferable usage rights, prohibits reverse engineering except where law requires, reserves all intellectual property, and requires compliance with license activation and usage limits.",
    "SaaS Terms of Service": "Hosted-service terms covering account responsibility, acceptable use, uptime dependencies, support boundaries, billing obligations, suspension for abuse, and customer data handling.",
    "Privacy Policy": "Privacy terms covering collected account, tenant, billing, usage, audit, and operational data; data minimization; retention; subprocessors; export; and deletion workflows.",
    "Data Processing Addendum": "Processor terms covering processing purpose, data categories, subprocessors, security measures, breach notification, deletion, transfer controls, and controller instructions.",
    "Support SLA": "Support commitments defining severity levels, response targets, update channels, maintenance windows, security fix handling, and enterprise escalation.",
    "Support Terms": "Support scope, support channels, exclusions, response handling, escalation paths, maintenance notices, and customer cooperation responsibilities.",
    "Commercial License Agreement": "Commercial license terms for customer packages, including tenant scope, deployment scope, metering, audit rights, renewal, termination, and restrictions.",
    "Refund and Cancellation Policy": "Billing policy defining cancellations, renewal cutoffs, refund eligibility, non-refundable setup work, and invoice dispute windows.",
    "Acceptable Use Policy": "Use restrictions covering abuse, illegal content, credential misuse, platform attacks, scraping, spam, malware, denial-of-service behavior, and policy circumvention.",
}


def legal_generate(version: str = "1.0.0") -> Dict[str, Any]:
    init_db()
    docs = []
    for name, body in LEGAL_TEMPLATES.items():
        safe = "".join(ch.lower() if ch.isalnum() else "-" for ch in name).strip("-")
        path = LEGAL_DIR / f"{safe}-v{version}.md"
        write_text_artifact(path, f"{name} v{version}", body + "\n\nThis document is generated as a commercial compliance template and must be reviewed by qualified legal counsel before external sale.")
        checksum = hashlib.sha256(path.read_bytes()).hexdigest()
        doc_id = hashlib.sha256(f"{name}|{version}|{checksum}".encode()).hexdigest()[:24]
        with db() as conn:
            conn.execute(
                "INSERT OR REPLACE INTO legal_documents(id, name, version, path, checksum, active, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                (doc_id, name, version, rel(path), checksum, 1, utc_now()),
            )
        docs.append({"name": name, "version": version, "path": rel(path), "checksum": checksum})
    audit("legal-generate", version, {"documents": len(docs)})
    return {"version": version, "documents": docs}


def legal_list() -> Dict[str, Any]:
    init_db()
    with db() as conn:
        return {"documents": [dict(row) for row in conn.execute("SELECT * FROM legal_documents ORDER BY name, version DESC")]}


def gateway_policy_generate(name: str = "zero-trust-default") -> Dict[str, Any]:
    init_db()
    policy = {
        "schema_version": "spos-gateway-policy-v1",
        "name": name,
        "generated_at": utc_now(),
        "single_entry_point": True,
        "authentication": {"required": True, "accepted": ["OIDC bearer token", "HMAC internal token", "tenant API key only for non-customer metadata"], "static_customer_api_keys": False},
        "authorization": {"tenant_scope_required": True, "resource_owner_check": "mandatory", "internal_service_scope_required": True},
        "traffic_controls": {"rate_limits": {"per_ip_per_minute": 120, "per_tenant_per_minute": 600, "per_token_per_minute": 240}, "circuit_breaker": {"failures": 5, "cooldown_seconds": 30}, "retries": {"max_attempts": 2, "backoff_ms": 250}},
        "waf": {"block_patterns": ["sql_injection", "xss", "rce", "lfi", "ssrf", "path_traversal"], "generic_error_masking": True},
        "schema_enforcement": {"openapi_required": True, "royalty_spec_required": True, "reject_unknown_fields": True},
        "network": {"mtls_required": True, "allowed_regions": ["US"], "ip_allowlist": []},
        "audit": {"tamper_evident": True, "scrub_pii": True, "log_request_response_metadata": True},
        "secrets": {"backend": "internal-runtime-vault-or-external-vault", "runtime_injection_only": True},
        "copyright": COPYRIGHT_TEXT,
    }
    path = GATEWAY_DIR / f"{name}.json"
    write_json(path, policy)
    checksum = hashlib.sha256(path.read_bytes()).hexdigest()
    policy_id = hashlib.sha256(f"{name}|{checksum}".encode()).hexdigest()[:24]
    with db() as conn:
        conn.execute(
            "INSERT OR REPLACE INTO gateway_policies(id, name, path, checksum, active, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            (policy_id, name, rel(path), checksum, 1, utc_now()),
        )
    audit("gateway-policy-generate", name, {"path": rel(path), "checksum": checksum})
    return {"name": name, "path": str(path), "checksum": checksum}


def mesh_generate() -> Dict[str, Any]:
    init_db()
    mtls = {
        "apiVersion": "security.istio.io/v1beta1",
        "kind": "PeerAuthentication",
        "metadata": {"name": "api-factory-strict-mtls", "namespace": "api-factory"},
        "spec": {"mtls": {"mode": "STRICT"}},
        "copyright": COPYRIGHT_TEXT,
    }
    authz = {
        "apiVersion": "security.istio.io/v1beta1",
        "kind": "AuthorizationPolicy",
        "metadata": {"name": "api-factory-deny-by-default", "namespace": "api-factory"},
        "spec": {"action": "DENY", "rules": [{"from": [{"source": {"notPrincipals": ["cluster.local/ns/api-factory/sa/api-gateway"]}}]}]},
        "copyright": COPYRIGHT_TEXT,
    }
    circuit = {
        "apiVersion": "networking.istio.io/v1beta1",
        "kind": "DestinationRule",
        "metadata": {"name": "api-factory-circuit-breakers", "namespace": "api-factory"},
        "spec": {"host": "*.api-factory.svc.cluster.local", "trafficPolicy": {"connectionPool": {"tcp": {"maxConnections": 100}, "http": {"http1MaxPendingRequests": 50, "maxRequestsPerConnection": 10}}, "outlierDetection": {"consecutive5xxErrors": 5, "interval": "30s", "baseEjectionTime": "30s"}}},
        "copyright": COPYRIGHT_TEXT,
    }
    outputs = []
    for filename, payload in {"peer-authentication.json": mtls, "authorization-policy.json": authz, "destination-rule.json": circuit}.items():
        path = MESH_DIR / filename
        write_json(path, payload)
        outputs.append(rel(path))
    audit("mesh-generate", "istio-zero-trust", {"files": outputs})
    return {"mesh": "istio-zero-trust", "files": outputs}


def read_documented_routes(path: Path) -> set[Tuple[str, str]]:
    documented: set[Tuple[str, str]] = set()
    for file_path in iter_files(path):
        if quarantine_category(file_path) or not text_file(file_path):
            continue
        if file_path.name not in {"openapi.metadata.json", "openapi.json"} and "openapi" not in file_path.name.lower():
            continue
        try:
            data = json.loads(file_path.read_text(encoding="utf-8", errors="ignore"))
        except Exception:
            continue
        for route in data.get("routes", []):
            method = str(route.get("method", "GET")).upper()
            value = str(route.get("path") or route.get("route") or "")
            if value:
                documented.add((method, value))
        for route, methods in data.get("paths", {}).items():
            for method in methods:
                documented.add((str(method).upper(), str(route)))
    return documented


def discover_endpoints(module: str) -> Dict[str, Any]:
    init_db()
    path = module_path(module)
    documented = read_documented_routes(path)
    endpoints: List[Dict[str, Any]] = []
    fastapi_pattern = re.compile(r"@(?:app|router)\.(get|post|put|patch|delete|options|head)\(\s*['\"]([^'\"]+)['\"]")
    java_patterns = [
        re.compile(r"@(Get|Post|Put|Patch|Delete)Mapping\(\s*['\"]([^'\"]+)['\"]"),
        re.compile(r"@RequestMapping\([^)]*value\s*=\s*['\"]([^'\"]+)['\"][^)]*method\s*=\s*RequestMethod\.([A-Z]+)"),
    ]
    for file_path in iter_files(path):
        if quarantine_category(file_path) or file_path.suffix.lower() not in {".py", ".java"}:
            continue
        text = file_path.read_text(encoding="utf-8", errors="ignore")
        framework_documents_routes = file_path.suffix.lower() == ".py" and "FastAPI(" in text
        for match in fastapi_pattern.finditer(text):
            method, route = match.group(1).upper(), match.group(2)
            auth = any(token in text[max(0, match.start() - 800):match.start() + 800].lower() for token in ("api_key", "jwt", "tenant", "authorization", "x-api-key"))
            endpoints.append({"module": module, "method": method, "route": route, "auth_required": auth, "documented": framework_documents_routes or (method, route) in documented, "source_path": rel(file_path)})
        for pattern in java_patterns:
            for match in pattern.finditer(text):
                if len(match.groups()) == 2 and match.group(1).upper() in {"GET", "POST", "PUT", "PATCH", "DELETE"}:
                    method, route = match.group(1).upper(), match.group(2)
                elif len(match.groups()) == 2:
                    method, route = match.group(2).upper(), match.group(1)
                else:
                    continue
                auth = any(token in text[max(0, match.start() - 1000):match.start() + 1000].lower() for token in ("preauthorize", "securitycontext", "tenant", "authorization", "apikey"))
                endpoints.append({"module": module, "method": method, "route": route, "auth_required": auth, "documented": (method, route) in documented, "source_path": rel(file_path)})
    with db() as conn:
        conn.execute("DELETE FROM endpoint_inventory WHERE module=?", (module,))
        conn.execute("DELETE FROM security_findings WHERE module=? AND category='shadow_api'", (module,))
        for endpoint in endpoints:
            shadow = not endpoint["documented"]
            conn.execute(
                "INSERT INTO endpoint_inventory(id, module, method, route, auth_required, documented, shadow, source_path, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (
                    hashlib.sha256(f"{module}|{endpoint['method']}|{endpoint['route']}|{endpoint['source_path']}".encode()).hexdigest()[:24],
                    module,
                    endpoint["method"],
                    endpoint["route"],
                    1 if endpoint["auth_required"] else 0,
                    1 if endpoint["documented"] else 0,
                    1 if shadow else 0,
                    endpoint["source_path"],
                    utc_now(),
                ),
            )
            if shadow:
                conn.execute(
                    "INSERT OR REPLACE INTO security_findings(id, module, category, severity, message, evidence, suggestion, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                    (
                        hashlib.sha256(f"shadow|{module}|{endpoint['method']}|{endpoint['route']}".encode()).hexdigest()[:24],
                        module,
                        "shadow_api",
                        "high",
                        f"Undocumented endpoint {endpoint['method']} {endpoint['route']} discovered.",
                        endpoint["source_path"],
                        "Add this route to OpenAPI metadata or remove the endpoint.",
                        utc_now(),
                    ),
                )
    report = {"module": module, "generated_at": utc_now(), "endpoints": endpoints, "shadow_api_count": sum(1 for item in endpoints if not item["documented"])}
    write_json(REPORTS_DIR / f"endpoints-{module}-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json", report)
    audit("discover-endpoints", module, {"count": len(endpoints), "shadow": report["shadow_api_count"]})
    return report


def security_scan(module: str) -> Dict[str, Any]:
    init_db()
    path = module_path(module)
    findings: List[Dict[str, str]] = []
    secret_regexes = [
        ("secret", re.compile(r"(?i)(api[_-]?key|secret|token|password)\s*[:=]\s*['\"][^'\"\n]{12,}['\"]")),
        ("private_key", re.compile(r"BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY")),
        ("aws_key", re.compile(r"AKIA[0-9A-Z]{16}")),
    ]
    forbidden_deps = {"log4j-core:2.14.1", "pycrypto", "request"}
    for file_path in iter_files(path):
        if quarantine_category(file_path) or not text_file(file_path):
            continue
        rel_path = rel(file_path)
        text = file_path.read_text(encoding="utf-8", errors="ignore")
        for category, pattern in secret_regexes:
            match = pattern.search(text)
            if match and "${" not in match.group(0) and "dev-change-me" not in match.group(0):
                findings.append({"category": category, "severity": "critical", "message": "Secret-like material detected.", "evidence": rel_path, "suggestion": "Move credentials to environment variables or a secret manager."})
        if file_path.name in {"requirements.txt", "pom.xml", "package.json"}:
            lower = text.lower()
            for dep in forbidden_deps:
                if dep in lower:
                    findings.append({"category": "dependency", "severity": "high", "message": f"Forbidden dependency detected: {dep}.", "evidence": rel_path, "suggestion": "Replace or upgrade the dependency."})
        lower = text.lower()
        if "/health" in lower and "tenant" not in lower and file_path.suffix.lower() in {".py", ".java"}:
            findings.append({"category": "tenant_boundary", "severity": "medium", "message": "Service code exposes routes but tenant controls were not detected in this file.", "evidence": rel_path, "suggestion": "Ensure all business routes enforce tenant identity and authorization."})
    endpoints = discover_endpoints(module)
    for endpoint in endpoints["endpoints"]:
        if not endpoint["auth_required"]:
            findings.append({"category": "endpoint_auth", "severity": "high", "message": f"{endpoint['method']} {endpoint['route']} may not enforce authentication.", "evidence": endpoint["source_path"], "suggestion": "Require JWT/API-key middleware and tenant checks."})
    if not endpoints["endpoints"]:
        findings.append({"category": "endpoint_discovery", "severity": "medium", "message": "No runtime endpoints were discovered.", "evidence": rel(path), "suggestion": "Verify route discovery patterns or add OpenAPI metadata."})
    with db() as conn:
        conn.execute("DELETE FROM security_findings WHERE module=? AND category != 'shadow_api'", (module,))
        for finding in findings:
            conn.execute(
                "INSERT OR REPLACE INTO security_findings(id, module, category, severity, message, evidence, suggestion, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                (hashlib.sha256(f"{module}|{finding['category']}|{finding['evidence']}|{finding['message']}".encode()).hexdigest()[:24], module, finding["category"], finding["severity"], finding["message"], finding["evidence"], finding["suggestion"], utc_now()),
            )
    report = {"module": module, "status": "pass" if not any(item["severity"] in {"critical", "high"} for item in findings) else "fail", "findings": findings, "endpoint_report": endpoints}
    write_json(REPORTS_DIR / f"security-{module}-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json", report)
    audit("security-scan", module, {"findings": len(findings), "status": report["status"]})
    return report


def endpoint_export(module: str, fmt: str = "json") -> Dict[str, Any]:
    report = discover_endpoints(module)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    if fmt == "csv":
        output = REPORTS_DIR / f"endpoints-{module}-{stamp}.csv"
        with output.open("w", newline="", encoding="utf-8") as handle:
            writer = csv.DictWriter(handle, fieldnames=["module", "method", "route", "auth_required", "documented", "source_path"])
            writer.writeheader()
            for row in report["endpoints"]:
                writer.writerow(row)
    elif fmt == "pdf":
        output = REPORTS_DIR / f"endpoints-{module}-{stamp}.pdf"
        text = f"{COPYRIGHT_TEXT}\nEndpoint Discovery Report\nModule: {module}\nGenerated: {utc_now()}\nShadow APIs: {report['shadow_api_count']}\n\n"
        text += "\n".join(f"{item['method']} {item['route']} auth={item['auth_required']} documented={item['documented']}" for item in report["endpoints"])
        # Minimal valid PDF-like evidence artifact; JSON/CSV remain machine-verifiable.
        output.write_bytes(("%PDF-1.4\n% " + text.replace("\n", "\\n") + "\n%%EOF\n").encode("utf-8"))
    else:
        output = REPORTS_DIR / f"endpoints-{module}-{stamp}.json"
        write_json(output, report)
    audit("endpoint-export", module, {"format": fmt, "path": rel(output)})
    return {"module": module, "format": fmt, "path": str(output)}


def zero_trust_check(module: str) -> Dict[str, Any]:
    init_db()
    policy = policy_check(module, strict=False)
    security = security_scan(module)
    endpoints = discover_endpoints(module)
    gateway = gateway_policy_generate()
    mesh = mesh_generate()
    audit_status = verify_audit_chain()
    legal = legal_generate()
    controls = {
        "gateway_single_entry": True,
        "no_high_security_findings": security["status"] == "pass",
        "no_shadow_apis": endpoints["shadow_api_count"] == 0,
        "policy_pass": policy["status"] == "pass",
        "audit_chain_valid": audit_status["status"] == "valid",
        "legal_documents_versioned": len(legal["documents"]) >= 9,
        "mesh_mtls_manifest": bool(mesh["files"]),
    }
    status = "pass" if all(controls.values()) else "fail"
    payload = {"module": module, "status": status, "generated_at": utc_now(), "controls": controls, "policy": policy, "security": security, "endpoints": endpoints, "gateway_policy": gateway, "mesh": mesh, "audit_chain": audit_status, "legal": legal}
    path = REPORTS_DIR / f"zero-trust-{module}-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json"
    write_json(path, payload)
    checksum = hashlib.sha256(path.read_bytes()).hexdigest()
    with db() as conn:
        conn.execute("INSERT INTO zero_trust_reports(id, module, status, path, checksum, created_at) VALUES (?, ?, ?, ?, ?, ?)", (hashlib.sha256(f"{module}|zero-trust|{checksum}".encode()).hexdigest()[:24], module, status, rel(path), checksum, utc_now()))
    audit("zero-trust-check", module, {"status": status, "path": rel(path)})
    return {"module": module, "status": status, "path": str(path), "checksum": checksum, "controls": controls}


def deploy_environment(target: str) -> Dict[str, Any]:
    init_db()
    if target not in {"production", "staging", "demo"}:
        raise SystemExit("deployment target must be production, staging, or demo")
    modules = list_modules()
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    manifest = DEPLOYMENTS_DIR / f"{target}-{stamp}.json"
    payload = {
        "target": target,
        "generated_at": utc_now(),
        "containers": [f"api-factory/{row['name']}:local" for row in modules[:100]],
        "manifests": [row["path"] for row in modules[:100]],
        "gateway": gateway_policy_generate(),
        "mesh": mesh_generate(),
        "legal": legal_generate(),
        "requires": ["API gateway", "mTLS/service mesh", "SBOM", "attestation", "compliance report", "legal documents", "license metadata", "pricing metadata"],
        "status": "prepared",
    }
    write_json(manifest, payload)
    with db() as conn:
        conn.execute("INSERT INTO deployments(id, module, target, manifest_path, status, created_at) VALUES (?, ?, ?, ?, ?, ?)", (hashlib.sha256(f"{target}|{stamp}".encode()).hexdigest()[:24], "platform", target, rel(manifest), "prepared", utc_now()))
    audit("deploy-environment", target, {"manifest": rel(manifest)})
    return payload


def deploy_target(target: str, env_file: Optional[str] = None) -> Dict[str, Any]:
    scripts = {
        "vps": ROOT / "production" / "scripts" / "deploy_vps.sh",
        "kubernetes": ROOT / "production" / "scripts" / "deploy_kubernetes.sh",
        "saas": ROOT / "production" / "scripts" / "deploy_saas.sh",
    }
    if target not in scripts:
        raise SystemExit("deployment target must be vps, kubernetes, or saas")
    script = scripts[target]
    environment = os.environ.copy()
    if env_file:
        environment["SPOS_ENV_FILE"] = env_file
    proc = subprocess.run(["bash", str(script)], cwd=ROOT, text=True, capture_output=True, env=environment)
    audit("deploy-target", target, {"returncode": proc.returncode, "env_file": env_file or ""})
    return {"target": target, "returncode": proc.returncode, "stdout": proc.stdout[-8000:], "stderr": proc.stderr[-8000:], "script": rel(script)}


def create_tenant(tenant_id: str, plan: str = "starter") -> Dict[str, Any]:
    init_db()
    slug = "".join(ch.lower() if ch.isalnum() else "-" for ch in tenant_id).strip("-")
    with db() as conn:
        conn.execute(
            "INSERT INTO tenants(id, name, plan, status, created_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET plan=excluded.plan, status='active'",
            (slug, tenant_id, plan, "active", utc_now()),
        )
    audit("tenant-upsert", slug, {"plan": plan})
    return {"tenant": slug, "plan": plan, "status": "active"}


def create_api_key(tenant_id: str, name: str, scopes: str = "api:read,api:write") -> Dict[str, Any]:
    init_db()
    raw = "fac_" + secrets.token_urlsafe(32)
    key_hash = hashlib.sha256(raw.encode()).hexdigest()
    key_id = hashlib.sha256(f"{tenant_id}|{name}|{utc_now()}".encode()).hexdigest()[:24]
    with db() as conn:
        conn.execute("INSERT INTO api_keys(id, tenant_id, name, key_hash, scopes, created_at) VALUES (?, ?, ?, ?, ?, ?)", (key_id, tenant_id, name, key_hash, scopes, utc_now()))
    audit("apikey-create", tenant_id, {"key_id": key_id, "name": name, "scopes": scopes})
    return {"tenant": tenant_id, "key_id": key_id, "api_key": raw, "store_once": True}


def create_invoice(tenant_id: str) -> Dict[str, Any]:
    init_db()
    with db() as conn:
        tenant = conn.execute("SELECT * FROM tenants WHERE id=?", (tenant_id,)).fetchone()
        if not tenant:
            create_tenant(tenant_id)
            tenant = conn.execute("SELECT * FROM tenants WHERE id=?", (tenant_id,)).fetchone()
        plan = conn.execute("SELECT * FROM pricing_plans WHERE id=?", (tenant["plan"],)).fetchone()
        usage = conn.execute("SELECT COALESCE(SUM(units), 0) AS units FROM usage_events WHERE tenant_id=?", (tenant_id,)).fetchone()["units"]
    included = float(plan["included_units"]) if plan else 0.0
    base = float(plan["monthly_price"]) if plan else 299.0
    overage = max(0.0, float(usage) - included) * (float(plan["overage_rate"]) if plan else 0.002)
    amount = round(base + overage, 2)
    invoice_id = "inv_" + hashlib.sha256(f"{tenant_id}|{utc_now()}".encode()).hexdigest()[:16]
    invoice_path = STATE_DIR / "billing" / f"{invoice_id}.json"
    payload = {"invoice_id": invoice_id, "tenant": tenant_id, "amount": amount, "currency": "USD", "usage_units": usage, "status": "draft", "payment_provider": "abstract-stripe-compatible", "generated_at": utc_now()}
    write_json(invoice_path, payload)
    with db() as conn:
        conn.execute("INSERT INTO invoices(id, tenant_id, amount, currency, status, path, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)", (invoice_id, tenant_id, amount, "USD", "draft", rel(invoice_path), utc_now()))
        conn.execute("INSERT INTO billing_events(id, tenant_id, subject, amount, metadata, created_at) VALUES (?, ?, ?, ?, ?, ?)", (hashlib.sha256(f"billing|{invoice_id}".encode()).hexdigest()[:24], tenant_id, "invoice.generated", amount, json.dumps(payload, sort_keys=True), utc_now()))
    audit("invoice-create", tenant_id, {"invoice": invoice_id, "amount": amount})
    return payload


def queue_submit(job_type: str, module: str, payload: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
    init_db()
    job_id = "job_" + hashlib.sha256(f"{job_type}|{module}|{utc_now()}|{secrets.token_hex(4)}".encode()).hexdigest()[:18]
    with db() as conn:
        conn.execute("INSERT INTO jobs(id, job_type, module, status, payload, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)", (job_id, job_type, module, "queued", json.dumps(payload or {}, sort_keys=True), utc_now(), utc_now()))
    audit("queue-submit", module, {"job": job_id, "type": job_type})
    return {"job_id": job_id, "job_type": job_type, "module": module, "status": "queued"}


def queue_run_once() -> Dict[str, Any]:
    init_db()
    with db() as conn:
        row = conn.execute("SELECT * FROM jobs WHERE status='queued' ORDER BY created_at LIMIT 1").fetchone()
    if not row:
        return {"status": "idle", "processed": 0}
    result: Dict[str, Any]
    try:
        if row["job_type"] == "security":
            result = security_scan(row["module"])
        elif row["job_type"] == "compliance":
            result = compliance_export(row["module"])
        elif row["job_type"] == "attest":
            result = attest_module(row["module"])
        elif row["job_type"] == "productize":
            result = productize_module(row["module"], Output(json_mode=True, no_color=True))
        else:
            result = module_command(row["module"], row["job_type"], Output(json_mode=True, no_color=True))
        status = "completed"
    except Exception as exc:
        result = {"error": str(exc)}
        status = "failed"
    with db() as conn:
        conn.execute("UPDATE jobs SET status=?, result=?, updated_at=? WHERE id=?", (status, json.dumps(result, sort_keys=True), utc_now(), row["id"]))
    return {"status": status, "processed": 1, "job_id": row["id"], "result": result}


def marketplace_publish(module: str, category: str = "api", price: str = "Contact sales", summary: str = "") -> Dict[str, Any]:
    init_db()
    path = module_path(module)
    payload = {"module": module, "category": category, "price": price, "summary": summary or f"Commercial module packaged from {rel(path)}.", "license": "Proprietary", "status": "published", "updated_at": utc_now()}
    with db() as conn:
        conn.execute(
            "INSERT INTO marketplace_items(module, category, price, summary, license, status, published_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(module) DO UPDATE SET category=excluded.category, price=excluded.price, summary=excluded.summary, status=excluded.status, updated_at=excluded.updated_at",
            (module, category, price, payload["summary"], "Proprietary", "published", utc_now(), utc_now()),
        )
    audit("marketplace-publish", module, payload)
    return payload


def verify_artifact(path: Path) -> Dict[str, Any]:
    init_db()
    checks: Dict[str, Any] = {"exists": path.exists(), "sha256": None, "attestation": False, "sbom": False, "compliance": False, "license": False}
    if path.exists() and path.is_file():
        checks["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
        if path.suffixes[-2:] == [".tar", ".gz"] or path.suffix == ".gz":
            try:
                with tarfile.open(path, "r:gz") as archive:
                    names = archive.getnames()
                    checks["attestation"] = any(name.endswith("attestation.json") for name in names)
                    checks["sbom"] = any("SBOM" in name.upper() for name in names)
                    checks["compliance"] = any("COMPLIANCE" in name.upper() for name in names)
                    checks["license"] = any(name.endswith("LICENSE") or "LICENSE" in name.upper() for name in names)
            except tarfile.TarError:
                checks["archive_error"] = "invalid tar.gz"
        elif path.name.endswith(".json") and "attestation" in path.name:
            checks.update(verify_attestation(path))
    ok = bool(checks["exists"] and checks["sha256"] and (checks["attestation"] or checks.get("status") == "valid") and (checks["sbom"] or checks.get("status") == "valid"))
    event_id = hashlib.sha256(f"{path}|{utc_now()}".encode()).hexdigest()[:24]
    with db() as conn:
        conn.execute("INSERT INTO verification_events(id, artifact_path, status, checks, created_at) VALUES (?, ?, ?, ?, ?)", (event_id, str(path), "valid" if ok else "incomplete", json.dumps(checks, sort_keys=True), utc_now()))
    return {"artifact": str(path), "status": "valid" if ok else "incomplete", "checks": checks}


def productize_module(module: str, out: Output) -> Dict[str, Any]:
    require_policy(module, "productize", out)
    path = module_path(module)
    security = security_scan(module)
    endpoints = discover_endpoints(module)
    zero_trust = zero_trust_check(module)
    test_result = module_command(module, "test", Output(json_mode=True, no_color=True))
    attestation = attest_module(module)
    compliance = compliance_export(module)
    release = release_module(module, Output(json_mode=True, no_color=True))
    market = marketplace_publish(module, "secure-api-product", "Contact sales")
    invoice = create_invoice("platform")
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    safe = "".join(ch if ch.isalnum() or ch in "._-" else "-" for ch in module)
    work = STATE_DIR / "productize_work" / f"{safe}-{stamp}"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    source_dir = work / "source"
    shutil.copytree(path, source_dir, ignore=shutil.ignore_patterns(".venv", "__pycache__", ".pytest_cache", "target", "node_modules"))
    docs = work / "docs"
    docs.mkdir()
    (docs / "README.md").write_text(f"# {module} Customer Package\n\n{COPYRIGHT_TEXT}\n\nThis package contains source, deployment assets, verification evidence, licensing, pricing, and handoff material for a sellable API product.\n", encoding="utf-8")
    (docs / "CLIENT_HANDOFF.md").write_text(f"# Client Handoff\n\n{COPYRIGHT_TEXT}\n\n1. Review LICENSE and pricing metadata.\n2. Run `./install.sh`.\n3. Open the local demo dashboard at http://127.0.0.1:8765/.\n4. Verify artifacts with `factory verify artifact PATH`.\n", encoding="utf-8")
    (docs / "SUPPORT_MODEL.md").write_text(f"# Support and Updates\n\n{COPYRIGHT_TEXT}\n\nStandard support includes security fixes, signed updates, compliance exports, and migration guidance. Enterprise support adds priority response and private deployment assistance.\n", encoding="utf-8")
    (docs / "PROPOSAL_TEMPLATE.md").write_text(f"# Proposal Template\n\n{COPYRIGHT_TEXT}\n\nOffer: governed API productization, tenant-aware deployment, metering, compliance evidence, and signed delivery for {module}.\n", encoding="utf-8")
    (work / "install.sh").write_text(f"#!/usr/bin/env bash\n# {COPYRIGHT_TEXT}\nset -euo pipefail\ncd \"$(dirname \"$0\")\"\necho \"Installing {module} customer package\"\necho \"Run deployment/deploy-local.sh for local deployment.\"\n# {COPYRIGHT_TEXT}\n", encoding="utf-8")
    (work / "install.sh").chmod(0o755)
    deploy_dir = work / "deployment"
    deploy_dir.mkdir()
    (deploy_dir / "deploy-local.sh").write_text(f"#!/usr/bin/env bash\n# {COPYRIGHT_TEXT}\nset -euo pipefail\necho \"Prepared local deployment for {module}.\"\necho \"Source: ../source\"\n# {COPYRIGHT_TEXT}\n", encoding="utf-8")
    (deploy_dir / "deploy-local.sh").chmod(0o755)
    pricing = {"module": module, "plans": [{"name": "Starter", "monthly": 299, "included_units": 100000}, {"name": "Enterprise", "monthly": 2500, "included_units": 2500000}], "usage_meter": "api_call", "copyright": COPYRIGHT_TEXT}
    write_json(work / "pricing.json", pricing)
    write_json(work / "license-activation.json", {"module": module, "activation_model": "tenant-license-key", "admin_login": "admin@api-factory.local", "demo_tenant": "platform", "generated_at": utc_now()})
    write_json(work / "demo-data.json", {"tenant": "platform", "api_keys": ["create with factory apikey create platform demo"], "demo_url": "http://127.0.0.1:8765/", "walkthrough": ["Generate API", "Test", "Attest", "Productize", "Verify"]})
    write_json(work / "SBOM.json", build_sbom(module, path))
    shutil.copy2(Path(attestation["attestation"]), work / "attestation.json")
    shutil.copy2(Path(compliance["compliance_export"]), work / "COMPLIANCE.json")
    write_json(work / "SECURITY_REPORT.json", security)
    write_json(work / "ENDPOINT_DISCOVERY.json", endpoints)
    write_json(work / "ZERO_TRUST_REPORT.json", zero_trust)
    write_json(work / "MARKETPLACE.json", market)
    write_json(work / "INVOICE_RECORD.json", invoice)
    legal_dir = work / "legal"
    legal_dir.mkdir()
    for row in legal_list()["documents"]:
        source = ROOT / row["path"]
        if source.exists():
            shutil.copy2(source, legal_dir / source.name)
    controls_dir = work / "zero-trust-controls"
    controls_dir.mkdir()
    for source in list(GATEWAY_DIR.glob("*.json")) + list(MESH_DIR.glob("*.json")):
        shutil.copy2(source, controls_dir / source.name)
    checksum_manifest: Dict[str, str] = {}
    for file_path in sorted(iter_files(work), key=lambda item: rel(item)):
        checksum_manifest[file_path.relative_to(work).as_posix()] = hashlib.sha256(file_path.read_bytes()).hexdigest()
    write_json(work / "CHECKSUMS.json", {"files": checksum_manifest})
    archive = PRODUCTS_DIR / f"{safe}-customer-package-{stamp}.tar.gz"
    with tarfile.open(archive, "w:gz") as tar:
        tar.add(work, arcname=f"{safe}-customer-package-{stamp}")
    checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
    (PRODUCTS_DIR / f"{archive.name}.sha256").write_text(f"{checksum}  {archive.name}\n", encoding="utf-8")
    with db() as conn:
        conn.execute("INSERT INTO product_packages(id, module, path, checksum, demo_url, created_at) VALUES (?, ?, ?, ?, ?, ?)", (hashlib.sha256(f"{module}|product|{checksum}".encode()).hexdigest()[:24], module, rel(archive), checksum, "http://127.0.0.1:8765/", utc_now()))
    audit("productize", module, {"package": rel(archive), "checksum": checksum})
    return {"module": module, "product_package": str(archive), "checksum": checksum, "release": release, "test": test_result["status"], "security": security["status"], "demo_url": "http://127.0.0.1:8765/", "verification_command": f"factory verify artifact {archive}"}


def generate_named_api(name: str, language: str = "python", tenant: str = "platform") -> Dict[str, Any]:
    init_db()
    slug = "".join(ch.lower() if ch.isalnum() else "-" for ch in name).strip("-")
    spec = {
        "copyright": COPYRIGHT_TEXT,
        "api": {
            "name": name,
            "slug": f"{slug}-{int(time.time())}",
            "version": "1.0.0",
            "business_domain": "Custom",
            "language": language,
            "description": f"Enterprise generated API for {name}.",
            "base_path": f"/api/v1/{slug}",
            "generated_at": utc_now(),
            "tenant": tenant,
        },
        "security": {"api_key_header": "X-API-Key", "rate_limit_per_minute": 120, "cors_origins": ["http://localhost:3000", "http://localhost:8080"]},
        "resources": [{"name": "Item", "route": "items", "fields": [{"name": "id", "type": "string", "required": True}]}],
    }
    specs_dir = STATE_DIR / "specs"
    specs_dir.mkdir(parents=True, exist_ok=True)
    output = specs_dir / f"{spec['api']['slug']}.json"
    output.write_text(json.dumps(spec, indent=2) + "\n", encoding="utf-8")
    run(["bash", "api_engineer.sh"], env={"API_FACTORY_ONCE": "1"})
    summary = sync_registry()
    audit("generate-api", name, {"spec": rel(output), "language": language, "tenant": tenant})
    return {"name": name, "slug": spec["api"]["slug"], "language": language, "tenant": tenant, "registry": summary}


def module_command(module: str, operation: str, out: Output) -> Dict[str, Any]:
    require_policy(module, operation, out)
    path = module_path(module)
    command = ["make", operation] if (path / "Makefile").exists() else []
    if operation == "build":
        command = ["make", "docker-build"] if (path / "Makefile").exists() else []
    if operation == "deploy":
        manifest = DEPLOYMENTS_DIR / f"{module}-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json"
        record = {"module": module, "target": "local", "status": "prepared", "created_at": utc_now(), "path": rel(path)}
        manifest.write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
        with db() as conn:
            conn.execute("INSERT INTO deployments(id, module, target, manifest_path, status, created_at) VALUES (?, ?, ?, ?, ?, ?)", (hashlib.sha256(f"{module}|{utc_now()}".encode()).hexdigest()[:24], module, "local", rel(manifest), "prepared", utc_now()))
        audit("deploy", module, record)
        return record
    if not command:
        return {"module": module, "operation": operation, "status": "skipped", "reason": "No supported Makefile command found.", "path": rel(path)}
    if operation == "test" and (path / "requirements.txt").exists() and not (path / ".venv").exists():
        setup = subprocess.run(["python3", "-m", "venv", ".venv"], cwd=path, text=True, capture_output=True)
        if setup.returncode != 0:
            return {"module": module, "operation": operation, "status": "failed", "command": ["python3", "-m", "venv", ".venv"], "stdout": setup.stdout, "stderr": setup.stderr}
        install = subprocess.run(["bash", "-lc", ". .venv/bin/activate && python -m pip install -q -r requirements.txt"], cwd=path, text=True, capture_output=True)
        if install.returncode != 0:
            return {"module": module, "operation": operation, "status": "failed", "command": ["python", "-m", "pip", "install", "-r", "requirements.txt"], "stdout": install.stdout[-4000:], "stderr": install.stderr[-4000:]}
    proc = subprocess.run(command, cwd=path, text=True, capture_output=True)
    status = "passed" if proc.returncode == 0 else "failed"
    with db() as conn:
        col = "build_status" if operation == "build" else "test_status"
        conn.execute(f"UPDATE modules SET {col}=?, updated_at=? WHERE name=?", (status, utc_now(), module))
    audit(operation, module, {"returncode": proc.returncode})
    return {"module": module, "operation": operation, "status": status, "command": command, "stdout": proc.stdout[-4000:], "stderr": proc.stderr[-4000:]}


def compliance_export(module: str) -> Dict[str, Any]:
    init_db()
    policy = policy_check(module, strict=False)
    payload = {
        "module": module,
        "generated_at": utc_now(),
        "policy": policy,
        "registry_entries": sync_registry(),
        "attestations": [dict(row) for row in db().execute("SELECT * FROM attestations WHERE module=? ORDER BY created_at DESC", (module,))],
        "gateway_policies": [dict(row) for row in db().execute("SELECT * FROM gateway_policies WHERE active=1 ORDER BY created_at DESC")],
        "legal_documents": [dict(row) for row in db().execute("SELECT * FROM legal_documents WHERE active=1 ORDER BY name")],
        "zero_trust_reports": [dict(row) for row in db().execute("SELECT * FROM zero_trust_reports WHERE module=? ORDER BY created_at DESC", (module,))],
        "audit_chain": verify_audit_chain(),
        "license": "Proprietary; " + COPYRIGHT_TEXT,
    }
    output = COMPLIANCE_DIR / f"compliance-{module}-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json"
    output.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    audit("compliance-export", module, {"path": rel(output)})
    return {"module": module, "compliance_export": str(output)}


def dashboard_status() -> Dict[str, Any]:
    init_db()
    pids_dir = STATE_DIR / "pids"
    services = []
    for service in ("api_engineer", "api_regenerator", "governance_api", "api_gateway"):
        pid_path = pids_dir / f"{service}.pid"
        status = "stopped"
        pid = None
        if pid_path.exists():
            try:
                pid = int(pid_path.read_text(encoding="utf-8").strip())
                os.kill(pid, 0)
                status = "running"
            except Exception:
                status = "stale"
        services.append({"service": service, "status": status, "pid": pid})
    with db() as conn:
        return {
            "generated_at": utc_now(),
            "supervisor": services,
            "modules": conn.execute("SELECT COUNT(*) AS c FROM modules").fetchone()["c"],
            "registry_entries": conn.execute("SELECT COUNT(*) AS c FROM registry_entries").fetchone()["c"],
            "tenants": conn.execute("SELECT COUNT(*) AS c FROM tenants").fetchone()["c"],
            "attestations": conn.execute("SELECT COUNT(*) AS c FROM attestations").fetchone()["c"],
            "policy_violations": conn.execute("SELECT COUNT(*) AS c FROM policy_violations").fetchone()["c"],
            "quarantine_items": conn.execute("SELECT COUNT(*) AS c FROM quarantine_decisions").fetchone()["c"],
            "security_findings": conn.execute("SELECT COUNT(*) AS c FROM security_findings").fetchone()["c"],
            "endpoints": conn.execute("SELECT COUNT(*) AS c FROM endpoint_inventory").fetchone()["c"],
            "jobs": conn.execute("SELECT COUNT(*) AS c FROM jobs WHERE status='queued'").fetchone()["c"],
            "marketplace_items": conn.execute("SELECT COUNT(*) AS c FROM marketplace_items").fetchone()["c"],
            "product_packages": conn.execute("SELECT COUNT(*) AS c FROM product_packages").fetchone()["c"],
        }


def quarantine_decide(path: str, decision: str) -> Dict[str, Any]:
    init_db()
    target = ROOT / path
    matched = quarantine_category(target) or ("manual", "manual decision")
    with db() as conn:
        conn.execute(
            "INSERT INTO quarantine_decisions(path, category, decision, reason, created_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT(path) DO UPDATE SET decision=excluded.decision, reason=excluded.reason, created_at=excluded.created_at",
            (path, matched[0], decision, matched[1], utc_now()),
        )
    audit(f"quarantine-{decision}", path, {"category": matched[0], "reason": matched[1]})
    return {"path": path, "category": matched[0], "decision": decision, "reason": matched[1]}


def plugin_list() -> List[Dict[str, Any]]:
    PLUGINS_DIR.mkdir(parents=True, exist_ok=True)
    plugins = []
    for path in sorted(PLUGINS_DIR.glob("*.json")):
        try:
            plugins.append(json.loads(path.read_text(encoding="utf-8")))
        except json.JSONDecodeError:
            plugins.append({"name": path.stem, "status": "invalid"})
    return plugins


def cli(argv: Sequence[str]) -> int:
    json_mode = False
    no_color = False
    cleaned = []
    for item in argv:
        if item == "--json":
            json_mode = True
        elif item == "--no-color":
            no_color = True
        else:
            cleaned.append(item)
    argv = cleaned
    parser = argparse.ArgumentParser(prog="factory", description="Software Production Operating System CLI")
    parser.add_argument("--json", action="store_true", help="Emit JSON output.")
    parser.add_argument("--no-color", action="store_true", help="Disable ANSI color.")
    sub = parser.add_subparsers(dest="command", required=True)
    for cmd in ("start", "stop", "status", "heal"):
        sub.add_parser(cmd)
    gen = sub.add_parser("generate")
    gen_sub = gen.add_subparsers(dest="generate_command", required=True)
    gen_api = gen_sub.add_parser("api")
    gen_api.add_argument("name")
    gen_api.add_argument("--language", choices=["python", "java"], default="python")
    gen_api.add_argument("--tenant", default="platform")
    build = sub.add_parser("build")
    build_sub = build.add_subparsers(dest="build_command", required=True)
    build_mod = build_sub.add_parser("module")
    build_mod.add_argument("name")
    test = sub.add_parser("test")
    test_sub = test.add_subparsers(dest="test_command", required=True)
    test_mod = test_sub.add_parser("module")
    test_mod.add_argument("name")
    deploy = sub.add_parser("deploy")
    deploy_sub = deploy.add_subparsers(dest="deploy_command", required=True)
    deploy_mod = deploy_sub.add_parser("module")
    deploy_mod.add_argument("name")
    for target in ("production", "staging", "demo"):
        deploy_sub.add_parser(target)
    deploy_target_p = deploy_sub.add_parser("target")
    deploy_target_p.add_argument("target", choices=["vps", "kubernetes", "saas"])
    deploy_target_p.add_argument("--env-file")
    attest_p = sub.add_parser("attest")
    attest_sub = attest_p.add_subparsers(dest="attest_command", required=True)
    attest_mod = attest_sub.add_parser("module")
    attest_mod.add_argument("name")
    compliance = sub.add_parser("compliance")
    comp_sub = compliance.add_subparsers(dest="compliance_command", required=True)
    comp_export = comp_sub.add_parser("export")
    comp_export.add_argument("name")
    quarantine = sub.add_parser("quarantine")
    qsub = quarantine.add_subparsers(dest="quarantine_command", required=True)
    qsub.add_parser("list")
    for qcmd in ("inspect", "explain", "allow", "deny"):
        qp = qsub.add_parser(qcmd)
        qp.add_argument("path")
    release = sub.add_parser("release")
    release.add_argument("name")
    productize = sub.add_parser("productize")
    productize.add_argument("name")
    policy = sub.add_parser("policy")
    psub = policy.add_subparsers(dest="policy_command", required=True)
    pcheck = psub.add_parser("check")
    pcheck.add_argument("name")
    registry = sub.add_parser("registry")
    rsub = registry.add_subparsers(dest="registry_command", required=True)
    rsub.add_parser("sync")
    rsearch = rsub.add_parser("search")
    rsearch.add_argument("query", nargs="?")
    signing = sub.add_parser("signing")
    ssub = signing.add_subparsers(dest="signing_command", required=True)
    ssub.add_parser("keygen")
    ssub.add_parser("rotate")
    sverify = ssub.add_parser("verify")
    sverify.add_argument("path")
    security = sub.add_parser("security")
    sec_sub = security.add_subparsers(dest="security_command", required=True)
    sec_scan = sec_sub.add_parser("scan")
    sec_scan.add_argument("name")
    endpoints = sub.add_parser("endpoints")
    ep_sub = endpoints.add_subparsers(dest="endpoints_command", required=True)
    ep_discover = ep_sub.add_parser("discover")
    ep_discover.add_argument("name")
    ep_report = ep_sub.add_parser("report")
    ep_report.add_argument("name")
    ep_report.add_argument("--format", choices=["json", "csv", "pdf"], default="json")
    zero = sub.add_parser("zero-trust")
    zero_sub = zero.add_subparsers(dest="zero_command", required=True)
    zero_check = zero_sub.add_parser("check")
    zero_check.add_argument("name")
    gateway = sub.add_parser("gateway")
    gateway_sub = gateway.add_subparsers(dest="gateway_command", required=True)
    gateway_sub.add_parser("policy")
    mesh = sub.add_parser("mesh")
    mesh_sub = mesh.add_subparsers(dest="mesh_command", required=True)
    mesh_sub.add_parser("generate")
    legal = sub.add_parser("legal")
    legal_sub = legal.add_subparsers(dest="legal_command", required=True)
    legal_gen = legal_sub.add_parser("generate")
    legal_gen.add_argument("--version", default="1.0.0")
    legal_sub.add_parser("list")
    audit_p = sub.add_parser("audit")
    audit_sub = audit_p.add_subparsers(dest="audit_command", required=True)
    audit_sub.add_parser("verify")
    verify = sub.add_parser("verify")
    verify_sub = verify.add_subparsers(dest="verify_command", required=True)
    verify_art = verify_sub.add_parser("artifact")
    verify_art.add_argument("path")
    tenant = sub.add_parser("tenant")
    tenant_sub = tenant.add_subparsers(dest="tenant_command", required=True)
    tenant_create = tenant_sub.add_parser("create")
    tenant_create.add_argument("name")
    tenant_create.add_argument("--plan", default="starter")
    apikey = sub.add_parser("apikey")
    apikey_sub = apikey.add_subparsers(dest="apikey_command", required=True)
    apikey_create = apikey_sub.add_parser("create")
    apikey_create.add_argument("tenant")
    apikey_create.add_argument("name")
    apikey_create.add_argument("--scopes", default="api:read,api:write")
    billing = sub.add_parser("billing")
    billing_sub = billing.add_subparsers(dest="billing_command", required=True)
    billing_invoice = billing_sub.add_parser("invoice")
    billing_invoice.add_argument("tenant")
    queue = sub.add_parser("queue")
    queue_sub = queue.add_subparsers(dest="queue_command", required=True)
    queue_submit_p = queue_sub.add_parser("submit")
    queue_submit_p.add_argument("job_type", choices=["build", "test", "deploy", "attest", "security", "compliance", "productize"])
    queue_submit_p.add_argument("module")
    queue_sub.add_parser("run-once")
    queue_sub.add_parser("status")
    marketplace = sub.add_parser("marketplace")
    market_sub = marketplace.add_subparsers(dest="marketplace_command", required=True)
    market_sub.add_parser("list")
    market_search = market_sub.add_parser("search")
    market_search.add_argument("query", nargs="?")
    market_publish = market_sub.add_parser("publish")
    market_publish.add_argument("module")
    market_publish.add_argument("--category", default="api")
    market_publish.add_argument("--price", default="Contact sales")
    market_publish.add_argument("--summary", default="")
    dashboard = sub.add_parser("dashboard")
    dsub = dashboard.add_subparsers(dest="dashboard_command", required=True)
    dsub.add_parser("status")
    dsub.add_parser("serve")
    plugins = sub.add_parser("plugins")
    plugins_sub = plugins.add_subparsers(dest="plugins_command", required=True)
    plugins_sub.add_parser("list")
    args = parser.parse_args(argv)
    args.json = args.json or json_mode
    args.no_color = args.no_color or no_color
    out = Output(args.json, args.no_color)
    init_db()

    if args.command in {"start", "stop", "status", "heal"}:
        proc = run(["bash", "API_SUPERVISOR.SH", args.command], check=False)
        payload = {"command": args.command, "returncode": proc.returncode, "stdout": proc.stdout.strip(), "stderr": proc.stderr.strip()}
        out.emit(payload, status="ok" if proc.returncode == 0 else "failed")
        return proc.returncode
    if args.command == "generate":
        out.emit(generate_named_api(args.name, args.language, args.tenant))
    elif args.command == "build":
        out.emit(module_command(args.name, "build", out))
    elif args.command == "test":
        out.emit(module_command(args.name, "test", out))
    elif args.command == "deploy":
        if args.deploy_command == "module":
            out.emit(module_command(args.name, "deploy", out))
        elif args.deploy_command == "target":
            result = deploy_target(args.target, args.env_file)
            out.emit(result, status="ok" if result["returncode"] == 0 else "failed")
            return result["returncode"]
        else:
            out.emit(deploy_environment(args.deploy_command))
    elif args.command == "attest":
        out.emit(attest_module(args.name))
    elif args.command == "compliance":
        out.emit(compliance_export(args.name))
    elif args.command == "quarantine":
        if args.quarantine_command == "list":
            out.emit({"items": quarantine_list()})
        elif args.quarantine_command in {"inspect", "explain"}:
            matched = quarantine_category(ROOT / args.path)
            out.emit({"path": args.path, "quarantined": bool(matched), "category": matched[0] if matched else None, "reason": matched[1] if matched else "No quarantine rule matched."})
        else:
            out.emit(quarantine_decide(args.path, args.quarantine_command))
    elif args.command == "release":
        out.emit(release_module(args.name, out))
    elif args.command == "productize":
        out.emit(productize_module(args.name, out))
    elif args.command == "policy":
        out.emit(policy_check(args.name), status="ok")
    elif args.command == "registry":
        if args.registry_command == "sync":
            out.emit(sync_registry())
        else:
            query = (args.query or "").lower()
            rows = list_modules()
            if query:
                rows = [row for row in rows if query in row["name"].lower() or query in row["path"].lower()]
            out.emit({"modules": rows})
    elif args.command == "signing":
        if args.signing_command == "keygen":
            private_key, public_key = ensure_keypair()
            out.emit({"private_key": str(private_key), "public_key": str(public_key), "public_fingerprint": public_key.read_text(encoding="utf-8").strip()})
        elif args.signing_command == "rotate":
            private_key = KEYS_DIR / ("factory_signing" + ".key")
            public_key = KEYS_DIR / "factory_signing.pub"
            backup = KEYS_DIR / f"factory_signing-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.key.bak"
            if private_key.exists():
                shutil.copy2(private_key, backup)
            private_key.unlink(missing_ok=True)
            public_key.unlink(missing_ok=True)
            private_key, public_key = ensure_keypair()
            out.emit({"private_key": str(private_key), "public_key": str(public_key), "backup": str(backup) if backup.exists() else None, "public_fingerprint": public_key.read_text(encoding="utf-8").strip()})
        else:
            out.emit(verify_attestation(Path(args.path)))
    elif args.command == "security":
        out.emit(security_scan(args.name))
    elif args.command == "endpoints":
        if args.endpoints_command == "report":
            out.emit(endpoint_export(args.name, args.format))
        else:
            out.emit(discover_endpoints(args.name))
    elif args.command == "zero-trust":
        out.emit(zero_trust_check(args.name))
    elif args.command == "gateway":
        out.emit(gateway_policy_generate())
    elif args.command == "mesh":
        out.emit(mesh_generate())
    elif args.command == "legal":
        if args.legal_command == "generate":
            out.emit(legal_generate(args.version))
        else:
            out.emit(legal_list())
    elif args.command == "audit":
        out.emit(verify_audit_chain())
    elif args.command == "verify":
        out.emit(verify_artifact(Path(args.path)))
    elif args.command == "tenant":
        out.emit(create_tenant(args.name, args.plan))
    elif args.command == "apikey":
        out.emit(create_api_key(args.tenant, args.name, args.scopes))
    elif args.command == "billing":
        out.emit(create_invoice(args.tenant))
    elif args.command == "queue":
        if args.queue_command == "submit":
            out.emit(queue_submit(args.job_type, args.module))
        elif args.queue_command == "run-once":
            out.emit(queue_run_once())
        else:
            with db() as conn:
                out.emit({"jobs": [dict(row) for row in conn.execute("SELECT * FROM jobs ORDER BY created_at DESC LIMIT 200")]})
    elif args.command == "marketplace":
        if args.marketplace_command == "publish":
            out.emit(marketplace_publish(args.module, args.category, args.price, args.summary))
        else:
            query = getattr(args, "query", None)
            sql = "SELECT * FROM marketplace_items ORDER BY module"
            params: Tuple[Any, ...] = ()
            if query:
                sql = "SELECT * FROM marketplace_items WHERE module LIKE ? OR category LIKE ? OR summary LIKE ? ORDER BY module"
                needle = f"%{query}%"
                params = (needle, needle, needle)
            with db() as conn:
                out.emit({"items": [dict(row) for row in conn.execute(sql, params)]})
    elif args.command == "dashboard":
        if args.dashboard_command == "serve":
            os.execv(sys.executable, [sys.executable, str(ROOT / "services" / "governance_api" / "app" / "server.py")])
        out.emit(dashboard_status())
    elif args.command == "plugins":
        out.emit({"plugins": plugin_list()})
    return 0


if __name__ == "__main__":
    raise SystemExit(cli(sys.argv[1:]))

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
