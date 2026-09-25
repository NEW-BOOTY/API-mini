<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Reality Fabric Framework

Declarative entities + systems + constraints, compiled into a model and
stepped forward in time.

- **Entities** (`ucp/reality/entities.py`): `id`, `type`, `attributes` dict.
- **Systems** (`ucp/reality/systems.py`): own a list of rules, applied
  every step. Rule kinds are an explicit whitelist — `increment`,
  `consume`, `threshold_flag` — deliberately small so no user-supplied
  expression is ever evaluated as code.
- **Constraints**: `min_max` bounds checked every step; violations are
  recorded per-step in the report, not silently ignored.
- **Simulator** (`ucp/reality/simulator.py`): runs N discrete steps,
  snapshots state at intervals, returns `final_state`,
  `invariant_violations`, and a `status` of `pass` or
  `completed_with_violations`.

Example: `examples/hospital.reality.json` — a hospital with rooms,
patients, an oxygen resource, and a staff pool with fatigue tracking.
Run: `ucp simulate examples/hospital.reality.json --steps 100`.
