# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Compute planner: picks a backend for a workload using real availability
and the quantum-inspired scorer. Output shape matches the platform spec
exactly (available_backends, selected_backend, reason, real_quantum_used,
quantum_inspired)."""
from .backends import available_backends
from .quantum_abstraction import quantum_inspired_score


def plan(workload):
    backends = available_backends()
    available_names = [b["name"] for b in backends if b["available"]]
    if not available_names:
        available_names = ["local_cpu"]  # local_cpu is always available in practice

    scored = {name: quantum_inspired_score(workload, name) for name in available_names}
    selected = max(scored, key=scored.get)

    return {
        "available_backends": available_names,
        "selected_backend": selected,
        "reason": f"highest quantum-inspired heuristic score ({scored[selected]}) among available backends {scored}",
        "real_quantum_used": False,
        "quantum_inspired": True,
        "scores": scored,
        "backend_detail": backends,
    }
