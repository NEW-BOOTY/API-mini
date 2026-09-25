# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..core.filesystem import read_json
from ..reality.compiler import compile_reality
from ..reality.simulator import simulate


def run():
    doc = read_json("examples/hospital.reality.json")
    model, plan = compile_reality(doc)
    report = simulate(model, steps=20)
    ok = report["steps_executed"] == 20 and plan["entity_count"] > 0
    return {"layer": "reality", "passed": ok, "detail": {"steps_executed": report["steps_executed"], "entity_count": plan["entity_count"]}}
