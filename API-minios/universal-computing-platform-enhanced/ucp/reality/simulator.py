# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Runs a RealityModel forward for N discrete time steps."""
import copy
import time


def simulate(model, steps):
    started = time.time()
    warnings = []
    violations_by_step = {}
    state_snapshots = []

    for step in range(steps):
        by_type = model.entities_by_type()
        for system in model.systems:
            system.apply(by_type, warnings)
        step_violations = model.check_invariants()
        if step_violations:
            violations_by_step[str(step)] = step_violations
        if step in (0, steps - 1) or step % max(1, steps // 5) == 0:
            state_snapshots.append(
                {"step": step, "entities": [copy.deepcopy(e.to_dict()) for e in model.entities]}
            )

    finished = time.time()
    return {
        "name": model.name,
        "steps_requested": steps,
        "steps_executed": steps,
        "duration_seconds": round(finished - started, 6),
        "final_state": [e.to_dict() for e in model.entities],
        "state_snapshots": state_snapshots,
        "invariant_violations": violations_by_step,
        "invariant_violation_count": sum(len(v) for v in violations_by_step.values()),
        "warnings": sorted(set(warnings)),
        "status": "pass" if not violations_by_step else "completed_with_violations",
    }
