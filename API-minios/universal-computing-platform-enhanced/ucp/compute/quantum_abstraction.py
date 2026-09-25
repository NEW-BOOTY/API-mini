# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Quantum-INSPIRED workload scoring only. This module never executes on a
real quantum backend and never claims to. It is a deterministic heuristic
scorer (annealing-flavored: penalize high-variance workloads) used purely
to rank candidate backends for the planner.
"""


def quantum_inspired_score(workload, backend_name):
    parallelism = workload.get("parallelism", 1)
    variance_penalty = workload.get("variance", 0.0)
    base = {"local_cpu": 1.0, "gpu": 2.0 if parallelism > 4 else 0.8, "cluster": 1.5 if parallelism > 16 else 0.4}
    score = base.get(backend_name, 0.5) * (1.0 - min(0.9, variance_penalty))
    return round(score, 4)
