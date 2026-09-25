<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Quantum-Abstraction Computing Framework

No real quantum computing is claimed or performed anywhere in this
codebase. `real_quantum_used` is hardcoded `False` in every output of
`ucp/compute/planner.py` — this is intentional, not an oversight.

- **Backend detection** (`ucp/compute/backends.py`): `local_cpu` is always
  available (`os.cpu_count()`); `gpu` is only reported available if
  `nvidia-smi` or `rocm-smi` is found on `PATH`; `cluster` is only
  reported available if the operator explicitly set
  `UCP_CLUSTER_HOSTS`.
- **Quantum-inspired scoring** (`ucp/compute/quantum_abstraction.py`): a
  deterministic heuristic (parallelism- and variance-aware) used purely to
  rank the *actually available* backends. "Quantum-inspired" describes the
  scoring metaphor, not the execution substrate.
- **Planner** (`ucp/compute/planner.py`): selects the highest-scoring
  available backend and returns the exact output shape required by the
  platform spec: `available_backends`, `selected_backend`, `reason`,
  `real_quantum_used`, `quantum_inspired`.

Run: `ucp compute-plan examples/api_factory.ucp.json`.
