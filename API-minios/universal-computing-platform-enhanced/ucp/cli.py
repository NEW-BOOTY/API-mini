# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
ucp CLI entrypoint.
Every command: validates input, emits structured JSON, writes receipts where
applicable, never raises a raw traceback in normal operation, returns a
correct process exit code (0 success, 1 user/input error, 2 not-available).
"""
import argparse
import json
import shutil
import subprocess
import sys

from .core import config
from .core.errors import UCPError, NotAvailableError, ValidationError
from .core.filesystem import read_json, write_json_atomic
from .core.receipts import write_receipt
from .core.registry import CAPABILITIES
from .core.validation import validate_reality_doc
from .core.audit import audit_project
from .reality.compiler import compile_reality
from .reality.simulator import simulate
from .intelligence.node import IntelligenceNode
from .intelligence.graph import topological_order
from .intelligence.router import route as intel_route
from .intelligence.consensus import confidence_weighted
from .compute.planner import plan as compute_plan_fn
from .trust.identity import identity_for
from .trust.policy import evaluate as trust_policy_evaluate
from .trust.scoring import compute_trust_score
from .trust.attestations import attest
from .evolution.analyzer import analyze_module
from .evolution.mutation import (
    propose_docstring_fix,
    propose_unused_import_removal,
    propose_long_function_split_marker,
    propose_magic_number_extraction,
)
from .evolution.safety import is_mutation_safe
from .civilization.simulation import run_civilization_simulation
from .knowledge.genome import KnowledgeUnit
from .knowledge.lineage import build_lineage
from .knowledge.evidence import grade_evidence
from .knowledge.search import detect_contradictions
from .proofs import prove_all as prove_all_module


REQUIRED_TOOLS = ["python3", "git", "make", "sqlite3", "openssl", "curl", "jq"]
OPTIONAL_TOOLS = ["node", "npm", "podman", "docker", "kubectl", "redis-server", "psql"]


def _print(obj):
    print(json.dumps(obj, indent=2, sort_keys=True))


def cmd_doctor(args):
    result = {"required_tools": {}, "optional_tools": {}, "python_version": sys.version}
    for tool in REQUIRED_TOOLS:
        result["required_tools"][tool] = shutil.which(tool) is not None
    for tool in OPTIONAL_TOOLS:
        result["optional_tools"][tool] = shutil.which(tool) is not None
    try:
        import cryptography  # noqa: F401
        result["cryptography_available"] = True
    except ImportError:
        result["cryptography_available"] = False
    result["capabilities"] = CAPABILITIES
    missing_required = [t for t, ok in result["required_tools"].items() if not ok]
    result["status"] = "ok" if not missing_required else "missing_required_tools"
    result["missing_required"] = missing_required
    _print(result)
    return 0 if not missing_required else 1


def cmd_init(args):
    for d in ["reports", "receipts", "data"]:
        import os

        os.makedirs(d, exist_ok=True)
    _print({"status": "initialized", "directories": ["reports", "receipts", "data"]})
    return 0


def cmd_validate(args):
    doc = read_json(args.file)
    _, plan = compile_reality(doc)
    _print({"status": "valid", "file": args.file, "plan": plan})
    return 0


def cmd_describe(args):
    doc = read_json(args.file)
    model, plan = compile_reality(doc)
    _print(
        {
            "name": model.name,
            "entities": [e.to_dict() for e in model.entities],
            "systems": [{"id": s.id, "type": s.type, "rule_count": len(s.rules)} for s in model.systems],
            "constraints": model.constraints,
            "plan": plan,
        }
    )
    return 0


def cmd_simulate(args):
    if args.steps < 1 or args.steps > 100000:
        raise ValidationError("--steps must be between 1 and 100000")
    doc = read_json(args.file)
    is_civilization = doc.get("domain") == "civilization"
    if is_civilization:
        report = run_civilization_simulation(doc, args.steps)
        report_path = "reports/civilization_simulation_report.json"
        receipt_path = "receipts/civilization_simulation_receipt.json"
    else:
        model, plan = compile_reality(doc)
        report = simulate(model, args.steps)
        report["plan"] = plan
        report_path = "reports/reality_simulation_report.json"
        receipt_path = "receipts/reality_simulation_receipt.json"
    write_json_atomic(report_path, report)
    receipt = write_receipt(receipt_path, "ucp simulate", report)
    summary = {
        "status": report["status"],
        "report_path": report_path,
        "receipt_path": receipt_path,
        "signature_method": receipt["signature_method"],
        "invariant_violation_count": report["invariant_violation_count"],
        "steps_executed": report["steps_executed"],
    }
    if is_civilization:
        summary["civilization_metrics"] = report["civilization_metrics"]
    _print(summary)
    return 0


def cmd_intelligence_plan(args):
    doc = read_json(args.file)
    nodes = [IntelligenceNode.from_dict(n) for n in doc.get("nodes", [])]
    order = topological_order(doc.get("tasks", []))
    by_id = {t["id"]: t for t in doc.get("tasks", [])}
    task_results = []
    for task_id in order:
        task = by_id[task_id]
        matched = intel_route(task, nodes)
        proposals = [n.propose(task) for n in matched]
        consensus = confidence_weighted(proposals)
        task_results.append({"task_id": task_id, "matched_nodes": [n.id for n in matched], "proposals": proposals, "consensus": consensus})
    report = {
        "name": doc.get("name"),
        "execution_order": order,
        "task_results": task_results,
        "external_model_used": False,
        "mode": "local_deterministic",
    }
    write_json_atomic("reports/intelligence_plan_report.json", report)
    write_receipt("receipts/intelligence_plan_receipt.json", "ucp intelligence-plan", report)
    _print({"status": "ok", "report_path": "reports/intelligence_plan_report.json", "execution_order": order})
    return 0


def cmd_compute_plan(args):
    doc = read_json(args.file)
    workload = doc.get("workload", {"parallelism": 1, "variance": 0.0})
    result = compute_plan_fn(workload)
    write_json_atomic("reports/compute_plan_report.json", result)
    write_receipt("receipts/compute_plan_receipt.json", "ucp compute-plan", result)
    _print(result)
    return 0


def cmd_trust_score(args):
    doc = read_json(args.file)
    try:
        validate_reality_doc(doc)
        schema_valid = True
    except ValidationError:
        schema_valid = False
    identity = identity_for(doc, args.file)
    policy_result = trust_policy_evaluate(doc, schema_valid)
    score = compute_trust_score(True, "ed25519", schema_valid, policy_result["decision"])
    attestation = attest({"identity": identity, "score": score, "policy": policy_result})
    report = {"file": args.file, "identity": identity, "schema_valid": schema_valid, "policy": policy_result, "trust_score": score, "attestation": attestation}
    write_json_atomic("reports/trust_score_report.json", report)
    write_receipt("receipts/trust_score_receipt.json", "ucp trust-score", report)
    _print({"status": "ok", "trust_score": score, "policy_decision": policy_result["decision"], "report_path": "reports/trust_score_report.json"})
    return 0


def cmd_evolve(args):
    findings = analyze_module(args.file)
    proposals = []
    for f in findings:
        issue = f["issue"]
        safe, reason = is_mutation_safe(f["file"])
        if not safe:
            proposals.append({"file": f["file"], "issue": issue, "applied": False, "reason": reason})
            continue

        fix = None
        if issue == "missing_docstring":
            fix = propose_docstring_fix(f["file"], f["function"])
        elif issue == "unused_import":
            fix = propose_unused_import_removal(f["file"], f["import_name"], f["line"])
        elif issue == "function_too_long":
            fix = propose_long_function_split_marker(f["file"], f["function"], f["lines"])
        elif issue == "repeated_magic_number":
            fix = propose_magic_number_extraction(f["file"], f["value"], f["occurrences"])
        else:
            continue  # high_complexity has no mutation type yet — findable, not yet fixable

        if fix is None:
            continue

        applied = False
        if args.apply:
            with open(f["file"], "w", encoding="utf-8") as fh:
                fh.writelines(fix["new_lines"])
            applied = True
        proposal = {"file": f["file"], "issue": issue, "diff": fix["diff"], "applied": applied}
        proposal.update({k: v for k, v in fix.items() if k not in ("diff", "new_lines", "file")})
        proposals.append(proposal)

    report = {"target": args.file, "findings": findings, "proposals": proposals, "dry_run": not args.apply}
    write_json_atomic("reports/evolution_report.json", report)
    write_receipt("receipts/evolution_receipt.json", "ucp evolve", report)
    _print({"status": "ok", "finding_count": len(findings), "proposal_count": len(proposals), "dry_run": not args.apply, "report_path": "reports/evolution_report.json"})
    return 0


def cmd_knowledge_ingest(args):
    doc = read_json(args.file)
    units = [KnowledgeUnit.from_dict(u) for u in doc.get("units", [])]
    for u in units:
        u.evidence = grade_evidence(u.evidence)
    contradictions = detect_contradictions(units)
    store = {"units": [u.to_dict() for u in units]}
    write_json_atomic("data/knowledge_store.json", store)
    report = {"ingested_count": len(units), "contradiction_count": len(contradictions), "contradictions": contradictions}
    write_json_atomic("reports/knowledge_ingest_report.json", report)
    write_receipt("receipts/knowledge_ingest_receipt.json", "ucp knowledge-ingest", report)
    _print({"status": "ok", "ingested_count": len(units), "contradiction_count": len(contradictions)})
    return 0


def cmd_knowledge_lineage(args):
    import os

    if not os.path.exists("data/knowledge_store.json"):
        _print({"error": True, "code": "not_ingested", "message": "Run 'ucp knowledge-ingest <file>' first."})
        return 1
    store = read_json("data/knowledge_store.json")
    units = [KnowledgeUnit.from_dict(u) for u in store["units"]]
    lineage = build_lineage(units)
    report = {"unit_count": len(units), "lineage": lineage}
    write_json_atomic("reports/knowledge_lineage_report.json", report)
    write_receipt("receipts/knowledge_lineage_receipt.json", "ucp knowledge-lineage", report)
    _print({"status": "ok", "unit_count": len(units), "report_path": "reports/knowledge_lineage_report.json"})
    return 0


def cmd_prove_all(args):
    result = prove_all_module.run()
    write_json_atomic("reports/final_proof_report.json", result)
    write_receipt("receipts/final_proof_receipt.json", "ucp prove-all", result)
    _print({"status": result["status"], "passed": result["passed"], "failed": result["failed"], "production_ready": result["production_ready"], "report_path": "reports/final_proof_report.json"})
    return 0 if result["status"] == "pass" else 1


def cmd_audit(args):
    result = audit_project(args.root)
    write_json_atomic("reports/project_audit_report.json", result)
    write_receipt("receipts/project_audit_receipt.json", "ucp audit", {k: v for k, v in result.items() if k != "manifest_sha256"})
    _print({"status": result["status"], "file_count": result.get("file_count", 0), "finding_count": result.get("finding_count", 0), "blocking_finding_count": result.get("blocking_finding_count", 0), "report_path": "reports/project_audit_report.json"})
    return 0 if result["status"] == "pass" else 1


def cmd_report(args):
    import os

    if not os.path.isdir("reports"):
        _print({"reports": []})
        return 0
    files = sorted(f for f in os.listdir("reports") if f.endswith(".json"))
    _print({"reports": files})
    return 0


def cmd_api(args):
    from .api.server import HAVE_FASTAPI

    if not HAVE_FASTAPI:
        _print({"error": True, "code": "requires_optional_dependency", "message": "Install fastapi + uvicorn to run the API server: pip install fastapi uvicorn"})
        return 2
    import uvicorn

    uvicorn.run("ucp.api.server:app", host="127.0.0.1", port=8787)
    return 0


def cmd_not_available(name):
    def handler(args):
        err = NotAvailableError(
            f"'{name}' is not implemented in this bootstrap revision.",
            details={"capability": name, "roadmap": "see README.md Roadmap section"},
        )
        _print(err.to_dict())
        return 2

    return handler


def build_parser():
    p = argparse.ArgumentParser(prog="ucp")
    sub = p.add_subparsers(dest="command", required=True)

    sub.add_parser("doctor").set_defaults(func=cmd_doctor)
    sub.add_parser("init").set_defaults(func=cmd_init)

    p_validate = sub.add_parser("validate")
    p_validate.add_argument("file")
    p_validate.set_defaults(func=cmd_validate)

    p_describe = sub.add_parser("describe")
    p_describe.add_argument("file")
    p_describe.set_defaults(func=cmd_describe)

    p_simulate = sub.add_parser("simulate")
    p_simulate.add_argument("file")
    p_simulate.add_argument("--steps", type=int, default=10)
    p_simulate.set_defaults(func=cmd_simulate)

    p_intel = sub.add_parser("intelligence-plan")
    p_intel.add_argument("file")
    p_intel.set_defaults(func=cmd_intelligence_plan)

    p_compute = sub.add_parser("compute-plan")
    p_compute.add_argument("file")
    p_compute.set_defaults(func=cmd_compute_plan)

    p_trust = sub.add_parser("trust-score")
    p_trust.add_argument("file")
    p_trust.set_defaults(func=cmd_trust_score)

    p_evolve = sub.add_parser("evolve")
    p_evolve.add_argument("file")
    p_evolve.add_argument("--apply", action="store_true")
    p_evolve.set_defaults(func=cmd_evolve)

    p_kingest = sub.add_parser("knowledge-ingest")
    p_kingest.add_argument("file")
    p_kingest.set_defaults(func=cmd_knowledge_ingest)

    p_klineage = sub.add_parser("knowledge-lineage")
    p_klineage.set_defaults(func=cmd_knowledge_lineage)

    p_prove = sub.add_parser("prove-all")
    p_prove.set_defaults(func=cmd_prove_all)

    p_audit = sub.add_parser("audit")
    p_audit.add_argument("--root", default=".")
    p_audit.set_defaults(func=cmd_audit)

    p_report = sub.add_parser("report")
    p_report.set_defaults(func=cmd_report)

    p_api = sub.add_parser("api")
    p_api.set_defaults(func=cmd_api)

    return p


def main():
    config.load_env()
    parser = build_parser()
    args = parser.parse_args()
    try:
        code = args.func(args)
        sys.exit(code)
    except UCPError as e:
        _print(e.to_dict())
        sys.exit(1)
    except Exception as e:  # last-resort safety net: never a raw traceback
        _print({"error": True, "code": "internal_error", "message": str(e)})
        sys.exit(1)


if __name__ == "__main__":
    main()
