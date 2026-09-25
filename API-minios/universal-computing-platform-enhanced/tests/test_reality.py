# Copyright (c) 2026, Devin B. Royal. All rights reserved.

import json
import os
from ucp.core.filesystem import read_json
from ucp.reality.compiler import compile_reality
from ucp.reality.simulator import simulate


def _load_example():
    path = os.path.join(os.path.dirname(__file__), "..", "examples", "hospital.reality.json")
    return read_json(path)


def test_compile_reality_valid_doc():
    doc = _load_example()
    model, plan = compile_reality(doc)
    assert model.name == "hospital-baseline"
    assert plan["entity_count"] == 6
    assert plan["system_count"] == 3


def test_simulate_runs_and_produces_report():
    doc = _load_example()
    model, _ = compile_reality(doc)
    report = simulate(model, steps=20)
    assert report["steps_executed"] == 20
    assert "final_state" in report
    assert report["status"] in ("pass", "completed_with_violations")


def test_simulate_consumes_oxygen_monotonically():
    doc = _load_example()
    model, _ = compile_reality(doc)
    report = simulate(model, steps=10)
    oxygen = [e for e in report["final_state"] if e["id"] == "oxygen-supply"][0]
    assert oxygen["attributes"]["units"] == max(0, 500 - 5 * 10)


def test_invalid_doc_raises():
    from ucp.core.errors import ValidationError
    import pytest

    bad_doc = {"name": "bad"}
    with pytest.raises(ValidationError):
        compile_reality(bad_doc)
