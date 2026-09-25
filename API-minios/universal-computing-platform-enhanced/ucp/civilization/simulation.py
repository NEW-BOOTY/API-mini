# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Civilization simulation reuses ucp.reality's Entity/System/RealityModel and
simulator wholesale (no fork), then computes derived civilization metrics
from the resulting final entity state. Every metric below is a documented,
deterministic formula over real simulated values — not a random score.
"""
from ..reality.compiler import compile_reality
from ..reality.simulator import simulate
from .calibration import calibrated_risk_score, SYNTHETIC_ANCHORS


def _sum_attr(entities, entity_type, attr, default=0):
    return sum(e["attributes"].get(attr, default) for e in entities if e["type"] == entity_type)


def run_civilization_simulation(doc, steps):
    model, plan = compile_reality(doc)
    initial_population = _sum_attr([e.to_dict() for e in model.entities], "population", "count")
    report = simulate(model, steps)
    final_entities = report["final_state"]

    final_population = _sum_attr(final_entities, "population", "count")
    economic_output = _sum_attr(final_entities, "economy", "output")
    infra_capacity = _sum_attr(final_entities, "infrastructure", "capacity")
    infra_load = _sum_attr(final_entities, "infrastructure", "load")
    infra_load_ratio = round(infra_load / infra_capacity, 4) if infra_capacity else 0.0
    risk_inputs = _sum_attr(final_entities, "risk_factor", "severity")

    # risk_score now uses a piecewise-linear fit calibrated against a
    # DOCUMENTED SYNTHETIC dataset (see ucp/civilization/calibration.py) —
    # not real-world measured data. stability/resilience formulas are
    # unchanged and remain uncalibrated (illustrative).
    risk_score = calibrated_risk_score(infra_load_ratio, risk_inputs)
    stability_score = max(0.0, 100.0 - risk_score)
    resilience_score = max(0.0, min(100.0, (1 - infra_load_ratio) * 100))

    report["civilization_metrics"] = {
        "population_change": final_population - initial_population,
        "initial_population": initial_population,
        "final_population": final_population,
        "economic_output": economic_output,
        "infrastructure_load_ratio": infra_load_ratio,
        "risk_score": round(risk_score, 2),
        "stability_score": round(stability_score, 2),
        "resilience_score": round(resilience_score, 2),
        "formulas": {
            "risk_score": "piecewise-linear fit against SYNTHETIC_ANCHORS (documented, not real-world data) + sum(risk_factor.severity)*5 (uncalibrated)",
            "stability_score": "100 - risk_score",
            "resilience_score": "clamp(0,100, (1 - infra_load_ratio) * 100) (uncalibrated)",
        },
        "calibration_anchors_used": SYNTHETIC_ANCHORS,
    }
    report["plan"] = plan
    return report
