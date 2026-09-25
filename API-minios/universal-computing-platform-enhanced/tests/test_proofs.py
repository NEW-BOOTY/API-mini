# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ucp.proofs import prove_all


def test_prove_all_runs_every_layer():
    result = prove_all.run()
    assert result["total_checks"] == 7
    assert "results" in result
