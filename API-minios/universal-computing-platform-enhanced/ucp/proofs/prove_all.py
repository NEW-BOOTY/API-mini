# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Runs every layer proof for real and aggregates. production_ready is only
true if every mandatory local proof actually passed — never assumed.
"""
from . import prove_reality, prove_intelligence, prove_compute, prove_trust, prove_evolution, prove_civilization, prove_knowledge
import platform
import time


MANDATORY = [prove_reality, prove_intelligence, prove_compute, prove_trust, prove_evolution, prove_civilization, prove_knowledge]


def run():
    results = []
    warnings = []
    for mod in MANDATORY:
        try:
            results.append(mod.run())
        except Exception as e:
            results.append({"layer": mod.__name__.rsplit(".", 1)[-1], "passed": False, "detail": {"error": str(e)}})
    passed = sum(1 for r in results if r["passed"])
    failed = len(results) - passed
    verified = [r["layer"] for r in results if r["passed"]]
    not_available = ["api_server_full_stack", "web_dashboard_live_serve"]
    return {
        "status": "pass" if failed == 0 else "fail",
        "total_checks": len(results),
        "passed": passed,
        "failed": failed,
        "warnings": warnings,
        "capabilities_verified": verified,
        "capabilities_simulated": ["ed25519_signature_if_no_cryptography_lib"],
        "capabilities_not_available": not_available,
        "production_ready": failed == 0,
        "reason": "all mandatory local proofs passed" if failed == 0 else f"{failed} of {len(results)} layer proofs failed",
        "runtime": {"python": platform.python_version(), "platform": platform.platform(), "timestamp_unix": time.time()},
        "results": results,
    }
