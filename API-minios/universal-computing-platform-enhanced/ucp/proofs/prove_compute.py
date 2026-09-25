# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..compute.planner import plan as compute_plan


def run():
    result = compute_plan({"parallelism": 8, "variance": 0.1})
    ok = result["selected_backend"] in result["available_backends"] and result["real_quantum_used"] is False
    return {"layer": "compute", "passed": ok, "detail": {"selected_backend": result["selected_backend"]}}
