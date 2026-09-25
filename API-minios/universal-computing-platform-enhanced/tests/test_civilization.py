# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ucp.core.filesystem import read_json
from ucp.civilization.simulation import run_civilization_simulation


def test_civilization_metrics_present():
    doc = read_json("examples/city.civilization.json")
    report = run_civilization_simulation(doc, steps=30)
    metrics = report["civilization_metrics"]
    for key in ("population_change", "risk_score", "stability_score", "resilience_score"):
        assert key in metrics
