#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# API Factory governance, traversal, registry, attestation, and compliance CLI.
# =============================================================================

from __future__ import annotations

import argparse
import csv
import fnmatch
import hashlib
import hmac
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, Iterable, List, Sequence

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
ROOT = Path(__file__).resolve().parents[1]
STATE_DIR = ROOT / ".factory_state"
REGISTRY_PATH = STATE_DIR / "polyglot_registry.json"
ATTESTATIONS_DIR = STATE_DIR / "attestations"
REPORTS_DIR = STATE_DIR / "reports"
METERING_DIR = STATE_DIR / "metering"
BILLING_DIR = STATE_DIR / "billing"
COMPLIANCE_DIR = STATE_DIR / "compliance"
TRAVERSAL_PATH = ROOT / ".factory_traversal.yml"
MODULES_PATH = ROOT / ".factory_modules.yml"

DEFAULT_QUARANTINE_PATTERNS = [
    ".git",
    ".DS_Store",
    ".venv",
    "__pycache__",
    ".pytest_cache",
    ".mypy_cache",
    ".ruff_cache",
    "node_modules",
    "target",
    "build",
    "dist",
    ".build",
    "out",
    "rootfs",
    "fixroot",
    "kernel",
    "kernel-src",
    "royal-kernel",
    "logs",
    "*.log",
    "*.pid",
    "*.zip",
    "*.tar",
    "*.tar.gz",
    "*.tgz",
    "*.7z",
    "*.gz",
    "*.pem",
    "*.key",
    "*.p12",
    "*.pfx",
    ".env",
    ".env.*",
    "*.env",
    "*secret*",
    "*credential*",
    "*token*",
]

TEXT_SUFFIXES = {
    ".bash",
    ".cfg",
    ".conf",
    ".css",
    ".csv",
    ".dockerfile",
    ".env",
    ".example",
    ".go",
    ".html",
    ".java",
    ".js",
    ".json",
    ".kt",
    ".md",
    ".py",
    ".rs",
    ".sh",
    ".sql",
    ".toml",
    ".ts",
    ".tsx",
    ".txt",
    ".xml",
    ".yaml",
    ".yml",
}


def utc_now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def ensure_dirs() -> None:
    for path in (STATE_DIR, ATTESTATIONS_DIR, REPORTS_DIR, METERING_DIR, BILLING_DIR, COMPLIANCE_DIR):
        path.mkdir(parents=True, exist_ok=True)


def rel(path: Path) -> str:
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def load_patterns() -> List[str]:
    patterns = list(DEFAULT_QUARANTINE_PATTERNS)
    if TRAVERSAL_PATH.exists():
        in_patterns = False
        for raw in TRAVERSAL_PATH.read_text(encoding="utf-8").splitlines():
            line = raw.strip()
            if line == "quarantine_patterns:":
                in_patterns = True
                continue
            if in_patterns and line and not line.startswith("-") and not raw.startswith(" "):
                break
            if in_patterns and line.startswith("- "):
                patterns.append(line[2:].strip().strip('"').strip("'"))
    return sorted(set(patterns))


def matches_any(name: str, rel_path: str, patterns: Sequence[str]) -> bool:
    lowered_name = name.lower()
    lowered_path = rel_path.lower()
    for pattern in patterns:
        lowered_pattern = pattern.lower()
        if fnmatch.fnmatch(lowered_name, lowered_pattern) or fnmatch.fnmatch(lowered_path, lowered_pattern):
            return True
        if "/" not in lowered_pattern and lowered_pattern in lowered_path.split("/"):
            return True
    return False


def polyglot_depth(path: Path) -> int:
    return sum(1 for part in path.parts if part == "polyglot_algorithm_suite")


def file_is_text(path: Path) -> bool:
    if path.suffix.lower() in TEXT_SUFFIXES:
        return True
    if path.name in {"Makefile", "Dockerfile", "docker-compose.yml"}:
        return True
    try:
        chunk = path.read_bytes()[:4096]
    except OSError:
        return False
    return b"\0" not in chunk


def iter_scannable_files(mode: str) -> Iterable[Path]:
    patterns = load_patterns()
    include_quarantine_metadata = mode in {"full-but-quiet", "diagnostics"}
    max_depth = 7
    for current, dirnames, filenames in os.walk(ROOT):
        current_path = Path(current)
        current_rel = rel(current_path)
        if current_path != ROOT and polyglot_depth(current_path) > max_depth:
            dirnames[:] = []
            continue
        kept_dirs = []
        for dirname in dirnames:
            child = current_path / dirname
            child_rel = rel(child)
            if child.is_symlink():
                continue
            if dirname == "polyglot_algorithm_suite" and polyglot_depth(child) > 1 and mode != "diagnostics":
                continue
            quarantined = matches_any(dirname, child_rel, patterns)
            if quarantined:
                continue
            kept_dirs.append(dirname)
        dirnames[:] = kept_dirs
        for filename in filenames:
            path = current_path / filename
            path_rel = rel(path)
            quarantined = matches_any(filename, path_rel, patterns)
            if quarantined and mode not in {"diagnostics"}:
                continue
            if mode == "products-only" and not path_rel.startswith(("generated_apis/", "polyglot_algorithm_suite/")):
                continue
            yield path


def scan(args: argparse.Namespace) -> int:
    ensure_dirs()
    total_files = 0
    text_files = 0
    binary_files = 0
    total_bytes = 0
    quarantined_candidates = []
    patterns = load_patterns()
    for path in iter_scannable_files(args.mode):
        total_files += 1
        try:
            stat = path.stat()
            total_bytes += stat.st_size
        except OSError:
            continue
        path_rel = rel(path)
        if matches_any(path.name, path_rel, patterns):
            quarantined_candidates.append(path_rel)
        if file_is_text(path):
            text_files += 1
        else:
            binary_files += 1
    report = {
        "generated_at": utc_now(),
        "mode": args.mode,
        "root": str(ROOT),
        "files": total_files,
        "text_files": text_files,
        "binary_files": binary_files,
        "bytes": total_bytes,
        "quarantine_candidates_sample": quarantined_candidates[:200],
        "polyglot_depth_limit": 7,
    }
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    output = REPORTS_DIR / f"scan-{args.mode}-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}.json"
    output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    print(f"report={output}")
    return 0


def make_global_id(kind: str, name: str, owner_path: str, language: str) -> str:
    seed = f"{kind}|{name}|{owner_path}|{language}".encode("utf-8")
    return hashlib.sha256(seed).hexdigest()[:24]


def detect_language(path: Path) -> str:
    if (path / "pom.xml").exists() or list(path.glob("**/*.java")):
        return "java"
    if (path / "requirements.txt").exists() or list(path.glob("**/*.py")):
        return "python"
    if (path / "Cargo.toml").exists():
        return "rust"
    if (path / "package.json").exists():
        return "node"
    return "mixed"


def discover_registry_entries() -> List[Dict[str, Any]]:
    entries: List[Dict[str, Any]] = []
    generated = ROOT / "generated_apis"
    if generated.exists():
        for module in sorted(p for p in generated.iterdir() if p.is_dir()):
            for implementation in sorted(p for p in module.iterdir() if p.is_dir()):
                language = detect_language(implementation)
                name = module.name
                owner_path = rel(implementation)
                entries.append(
                    {
                        "global_id": make_global_id("api", name, owner_path, language),
                        "kind": "api",
                        "name": name,
                        "namespace": f"generated_apis.{name}.{implementation.name}",
                        "owning_suite_path": owner_path,
                        "language": language,
                        "status": "active",
                    }
                )
    suite = ROOT / "polyglot_algorithm_suite"
    if suite.exists():
        suite_roots = []
        current_suite = suite
        while current_suite.exists() and current_suite.is_dir() and polyglot_depth(current_suite) <= 7:
            suite_roots.append(current_suite)
            current_suite = current_suite / "polyglot_algorithm_suite"
        for suite_root in suite_roots:
            if polyglot_depth(suite_root) > 7:
                continue
            for child_name in ("algorithms", "apis"):
                child = suite_root / child_name
                if not child.exists():
                    continue
                for item in sorted(p for p in child.iterdir() if p.is_dir() and not p.is_symlink()):
                    language = detect_language(item)
                    kind = "algorithm" if child.name == "algorithms" else "api"
                    owner_path = rel(item)
                    entries.append(
                        {
                            "global_id": make_global_id(kind, item.name, owner_path, language),
                            "kind": kind,
                            "name": item.name,
                            "namespace": owner_path.replace("/", "."),
                            "owning_suite_path": owner_path,
                            "language": language,
                            "status": "active",
                        }
                    )
    deduped: Dict[str, Dict[str, Any]] = {}
    for entry in entries:
        deduped[entry["global_id"]] = entry
    return list(deduped.values())


def registry_bootstrap() -> Dict[str, Any]:
    ensure_dirs()
    entries = discover_registry_entries()
    registry = {
        "schema_version": 1,
        "generated_at": utc_now(),
        "root": str(ROOT),
        "copyright": COPYRIGHT_TEXT,
        "entries": entries,
    }
    REGISTRY_PATH.write_text(json.dumps(registry, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return registry


def registry_check(args: argparse.Namespace) -> int:
    registry = registry_bootstrap() if args.bootstrap or not REGISTRY_PATH.exists() else json.loads(REGISTRY_PATH.read_text(encoding="utf-8"))
    seen = {}
    duplicates = []
    for entry in registry.get("entries", []):
        key = (entry.get("kind"), entry.get("name"), entry.get("namespace"), entry.get("language"))
        if key in seen:
            duplicates.append({"first": seen[key], "second": entry})
        seen[key] = entry
    summary = {
        "generated_at": utc_now(),
        "registry": rel(REGISTRY_PATH),
        "entries": len(registry.get("entries", [])),
        "duplicates": duplicates,
        "status": "ok" if not duplicates else "duplicate-conflicts",
    }
    print(json.dumps(summary, indent=2))
    return 0 if not duplicates else 1


def git_value(*args: str) -> str:
    try:
        return subprocess.check_output(["git", *args], cwd=ROOT, text=True, stderr=subprocess.DEVNULL).strip()
    except Exception:
        return "unknown"


def hash_path(path: Path) -> Dict[str, Any]:
    digest = hashlib.sha256()
    files = []
    for file_path in iter_scannable_files("code-only"):
        if path != ROOT and path not in file_path.parents and file_path != path:
            continue
        if not file_path.is_file():
            continue
        try:
            data = file_path.read_bytes()
        except OSError:
            continue
        file_digest = hashlib.sha256(data).hexdigest()
        files.append({"path": rel(file_path), "sha256": file_digest, "bytes": len(data)})
        digest.update(rel(file_path).encode("utf-8") + b"\0" + file_digest.encode("ascii") + b"\0")
    return {"sha256": digest.hexdigest(), "files": files}


def attest(args: argparse.Namespace) -> int:
    ensure_dirs()
    module_path = (ROOT / args.path).resolve()
    if not module_path.exists():
        print(f"module path does not exist: {module_path}", file=sys.stderr)
        return 2
    hashes = hash_path(module_path)
    record = {
        "schema_version": 1,
        "module": args.module,
        "module_path": rel(module_path),
        "source_commit": git_value("rev-parse", "HEAD"),
        "source_status": git_value("status", "--short"),
        "build_time": utc_now(),
        "builder_identity": "api-factory-governance-cli",
        "artifact_digest": hashes["sha256"],
        "files": hashes["files"],
        "copyright": COPYRIGHT_TEXT,
    }
    key = os.getenv("FACTORY_ATTESTATION_KEY", "")
    payload = json.dumps(record, sort_keys=True, separators=(",", ":")).encode("utf-8")
    if key:
        record["signature"] = hmac.new(key.encode("utf-8"), payload, hashlib.sha256).hexdigest()
        record["signature_algorithm"] = "hmac-sha256"
        record["signature_status"] = "signed"
    else:
        record["signature"] = None
        record["signature_algorithm"] = "none"
        record["signature_status"] = "unsigned-local-set-FACTORY_ATTESTATION_KEY-for-hmac"
    safe_module = re.sub(r"[^A-Za-z0-9_.-]+", "-", args.module).strip("-")
    output = ATTESTATIONS_DIR / f"{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}-{safe_module}.json"
    output.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"attestation={output}")
    print(f"digest={record['artifact_digest']}")
    print(f"signature_status={record['signature_status']}")
    return 0


def admin_status(_: argparse.Namespace) -> int:
    ensure_dirs()
    status = {
        "generated_at": utc_now(),
        "root": str(ROOT),
        "registry_exists": REGISTRY_PATH.exists(),
        "attestations": len(list(ATTESTATIONS_DIR.glob("*.json"))),
        "reports": len(list(REPORTS_DIR.glob("*.json"))),
        "metering_events": len(list(METERING_DIR.glob("*.jsonl"))),
        "billing_events": len(list(BILLING_DIR.glob("*.jsonl"))),
        "pid_files": sorted(p.name for p in (STATE_DIR / "pids").glob("*.pid")) if (STATE_DIR / "pids").exists() else [],
    }
    print(json.dumps(status, indent=2))
    return 0


def emit_event(kind: str, tenant: str, subject: str, metadata: Dict[str, Any]) -> Path:
    ensure_dirs()
    target_dir = METERING_DIR if kind == "metering" else BILLING_DIR
    target = target_dir / f"{datetime.now(timezone.utc).strftime('%Y%m%d')}.jsonl"
    record = {
        "event_id": hashlib.sha256(f"{kind}|{tenant}|{subject}|{utc_now()}".encode("utf-8")).hexdigest()[:24],
        "kind": kind,
        "tenant": tenant,
        "subject": subject,
        "metadata": metadata,
        "created_at": utc_now(),
    }
    with target.open("a", encoding="utf-8") as handle:
        handle.write(json.dumps(record, sort_keys=True) + "\n")
    return target


def event_cmd(args: argparse.Namespace) -> int:
    metadata = {"source": "factory_platform", "units": args.units}
    output = emit_event(args.kind, args.tenant, args.subject, metadata)
    print(f"event_log={output}")
    return 0


def compliance_export(args: argparse.Namespace) -> int:
    ensure_dirs()
    registry = json.loads(REGISTRY_PATH.read_text(encoding="utf-8")) if REGISTRY_PATH.exists() else registry_bootstrap()
    attestations = []
    for path in sorted(ATTESTATIONS_DIR.glob("*.json")):
        try:
            attestations.append(json.loads(path.read_text(encoding="utf-8")))
        except json.JSONDecodeError:
            continue
    report = {
        "generated_at": utc_now(),
        "root": str(ROOT),
        "tenant": args.tenant,
        "modules_manifest": rel(MODULES_PATH),
        "traversal_manifest": rel(TRAVERSAL_PATH),
        "registry_entries": len(registry.get("entries", [])),
        "attestations": len(attestations),
        "license_model": "Proprietary; Copyright © Devin B. Royal. All Rights Reserved.",
        "secret_model": "Tracked configs use environment variables; concrete secrets stay in secret managers or ignored local env files.",
    }
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    if args.format == "json":
        output = COMPLIANCE_DIR / f"compliance-{args.tenant}-{stamp}.json"
        output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    else:
        output = COMPLIANCE_DIR / f"compliance-{args.tenant}-{stamp}.csv"
        with output.open("w", encoding="utf-8", newline="") as handle:
            writer = csv.writer(handle)
            writer.writerow(["key", "value"])
            for key, value in report.items():
                writer.writerow([key, json.dumps(value) if isinstance(value, (dict, list)) else value])
    print(f"compliance_export={output}")
    return 0


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="API Factory governance CLI")
    sub = parser.add_subparsers(dest="command", required=True)

    scan_parser = sub.add_parser("scan")
    scan_parser.add_argument("--mode", choices=["code-only", "products-only", "full-but-quiet", "diagnostics"], default="code-only")
    scan_parser.set_defaults(func=scan)

    registry_parser = sub.add_parser("registry")
    registry_sub = registry_parser.add_subparsers(dest="registry_command", required=True)
    registry_check_parser = registry_sub.add_parser("check")
    registry_check_parser.add_argument("--bootstrap", action="store_true")
    registry_check_parser.set_defaults(func=registry_check)
    registry_bootstrap_parser = registry_sub.add_parser("bootstrap")
    registry_bootstrap_parser.set_defaults(func=lambda args: (print(json.dumps(registry_bootstrap(), indent=2)), 0)[1])

    attest_parser = sub.add_parser("attest")
    attest_parser.add_argument("--module", required=True)
    attest_parser.add_argument("--path", required=True)
    attest_parser.set_defaults(func=attest)

    admin_parser = sub.add_parser("admin")
    admin_sub = admin_parser.add_subparsers(dest="admin_command", required=True)
    admin_status_parser = admin_sub.add_parser("status")
    admin_status_parser.set_defaults(func=admin_status)

    event_parser = sub.add_parser("event")
    event_parser.add_argument("--kind", choices=["metering", "billing"], required=True)
    event_parser.add_argument("--tenant", required=True)
    event_parser.add_argument("--subject", required=True)
    event_parser.add_argument("--units", type=float, default=1.0)
    event_parser.set_defaults(func=event_cmd)

    compliance_parser = sub.add_parser("compliance")
    compliance_sub = compliance_parser.add_subparsers(dest="compliance_command", required=True)
    export_parser = compliance_sub.add_parser("export")
    export_parser.add_argument("--tenant", default="platform")
    export_parser.add_argument("--format", choices=["json", "csv"], default="json")
    export_parser.set_defaults(func=compliance_export)

    return parser.parse_args(argv)


def main(argv: Sequence[str]) -> int:
    args = parse_args(argv)
    return int(args.func(args) or 0)


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
