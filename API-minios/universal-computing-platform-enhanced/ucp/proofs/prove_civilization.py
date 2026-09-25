# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..core.filesystem import read_json
from ..civilization.simulation import run_civilization_simulation


def run():
    doc = read_json("examples/city.civilization.json")
    report = run_civilization_simulation(doc, steps=30)
    metrics = report["civilization_metrics"]
    ok = "stability_score" in metrics and "resilience_score" in metrics
    return {"layer": "civilization", "passed": ok, "detail": {"stability_score": metrics.get("stability_score")}}
