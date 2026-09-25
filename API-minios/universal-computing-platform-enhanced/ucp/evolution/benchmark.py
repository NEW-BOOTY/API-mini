# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Real before/after timing benchmark using the reality simulator as the
workload — not a fabricated number."""
import time
from ..reality.compiler import compile_reality
from ..reality.simulator import simulate


def benchmark_reality_simulate(doc, steps=50, repeats=3):
    times = []
    for _ in range(repeats):
        model, _ = compile_reality(doc)
        start = time.perf_counter()
        simulate(model, steps)
        times.append(time.perf_counter() - start)
    return {"repeats": repeats, "steps": steps, "times_seconds": times, "min_seconds": min(times), "avg_seconds": sum(times) / len(times)}
