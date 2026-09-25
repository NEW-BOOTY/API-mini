# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ucp.compute.planner import plan


def test_plan_never_claims_real_quantum():
    result = plan({"parallelism": 8, "variance": 0.1})
    assert result["real_quantum_used"] is False
    assert result["quantum_inspired"] is True
    assert result["selected_backend"] in result["available_backends"]
