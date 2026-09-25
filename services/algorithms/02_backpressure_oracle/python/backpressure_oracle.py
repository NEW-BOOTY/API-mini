#!/usr/bin/env python3
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

"""BackpressureOracle: adaptive API rate limiting and backoff planner."""

from __future__ import annotations

import argparse
import csv
import json
import math
import sys
from dataclasses import dataclass, asdict
from pathlib import Path
from typing import Dict, Iterable, List, Optional


@dataclass
class Event:
    timestamp: str
    status: int
    latency_ms: float
    retry_after: Optional[float]


@dataclass
class Decision:
    sequence: int
    timestamp: str
    status: int
    latency_ms: float
    ewma_error: float
    ewma_latency_ms: float
    recommended_rps: float
    recommended_concurrency: int
    next_delay_ms: int
    reason: str


class BackpressureOracle:
    def __init__(self, base_rps: float, min_rps: float, max_rps: float, target_latency_ms: float, alpha: float) -> None:
        if min_rps <= 0 or max_rps <= 0 or base_rps <= 0:
            raise ValueError("RPS values must be positive")
        if min_rps > max_rps:
            raise ValueError("min-rps cannot exceed max-rps")
        self.base_rps = max(min(base_rps, max_rps), min_rps)
        self.min_rps = min_rps
        self.max_rps = max_rps
        self.target_latency_ms = max(target_latency_ms, 1.0)
        self.alpha = min(max(alpha, 0.01), 0.99)
        self.ewma_error = 0.0
        self.ewma_latency_ms = self.target_latency_ms
        self.current_rps = self.base_rps

    @staticmethod
    def _is_error(status: int) -> bool:
        return status == 429 or status >= 500

    def observe(self, index: int, event: Event) -> Decision:
        error_signal = 1.0 if self._is_error(event.status) else 0.0
        self.ewma_error = (self.alpha * error_signal) + ((1.0 - self.alpha) * self.ewma_error)
        self.ewma_latency_ms = (self.alpha * event.latency_ms) + ((1.0 - self.alpha) * self.ewma_latency_ms)

        latency_pressure = max(0.0, (self.ewma_latency_ms - self.target_latency_ms) / self.target_latency_ms)
        error_pressure = min(1.0, self.ewma_error * 1.8)
        pressure = min(1.0, (error_pressure * 0.70) + (latency_pressure * 0.30))

        if event.retry_after is not None and event.retry_after > 0:
            delay_ms = int(event.retry_after * 1000)
            reason = "server retry-after honored"
            self.current_rps = max(self.min_rps, self.current_rps * 0.55)
        elif pressure > 0.50:
            delay_ms = int(250 + (pressure * 1750))
            reason = "high backpressure: throttling and increasing delay"
            self.current_rps = max(self.min_rps, self.current_rps * (1.0 - min(0.70, pressure * 0.65)))
        elif pressure > 0.20:
            delay_ms = int(75 + (pressure * 400))
            reason = "moderate backpressure: controlled ramp"
            self.current_rps = max(self.min_rps, self.current_rps * 0.92)
        else:
            delay_ms = int(max(0.0, 1000.0 / max(self.current_rps, 0.01) * 0.05))
            reason = "healthy: cautious additive increase"
            self.current_rps = min(self.max_rps, self.current_rps + max(0.10, self.base_rps * 0.03))

        concurrency = max(1, int(math.ceil((self.current_rps * max(self.ewma_latency_ms, 1.0)) / 1000.0)))
        return Decision(
            sequence=index,
            timestamp=event.timestamp,
            status=event.status,
            latency_ms=round(event.latency_ms, 3),
            ewma_error=round(self.ewma_error, 5),
            ewma_latency_ms=round(self.ewma_latency_ms, 3),
            recommended_rps=round(self.current_rps, 3),
            recommended_concurrency=concurrency,
            next_delay_ms=delay_ms,
            reason=reason,
        )


def parse_events(path: Path) -> Iterable[Event]:
    with path.open("r", encoding="utf-8") as handle:
        first = ""
        while True:
            pos = handle.tell()
            line = handle.readline()
            if not line:
                return
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            first = stripped
            handle.seek(pos)
            break

        if first.startswith("{"):
            for line in handle:
                stripped = line.strip()
                if not stripped or stripped.startswith("#"):
                    continue
                obj = json.loads(stripped)
                yield Event(
                    timestamp=str(obj.get("timestamp", "")),
                    status=int(obj.get("status", 0)),
                    latency_ms=float(obj.get("latency_ms", 0.0)),
                    retry_after=float(obj["retry_after"]) if obj.get("retry_after") not in (None, "") else None,
                )
        else:
            filtered = (line for line in handle if line.strip() and not line.lstrip().startswith("#"))
            reader = csv.DictReader(filtered)
            for row in reader:
                yield Event(
                    timestamp=str(row.get("timestamp", "")),
                    status=int(row.get("status", 0)),
                    latency_ms=float(row.get("latency_ms", 0.0)),
                    retry_after=float(row["retry_after"]) if row.get("retry_after") not in (None, "") else None,
                )


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Adaptive API rate limiting and backoff planner.")
    parser.add_argument("--input", "-i", required=True, type=Path, help="CSV or NDJSON event file")
    parser.add_argument("--base-rps", type=float, default=20.0, help="Starting requests per second")
    parser.add_argument("--min-rps", type=float, default=1.0, help="Minimum allowed requests per second")
    parser.add_argument("--max-rps", type=float, default=100.0, help="Maximum allowed requests per second")
    parser.add_argument("--target-latency-ms", type=float, default=250.0, help="Latency objective")
    parser.add_argument("--alpha", type=float, default=0.35, help="EWMA smoothing factor")
    parser.add_argument("--format", choices=("json", "table"), default="json", help="Output format")
    args = parser.parse_args(argv)

    if not args.input.exists():
        raise FileNotFoundError(f"Input file not found: {args.input}")

    oracle = BackpressureOracle(args.base_rps, args.min_rps, args.max_rps, args.target_latency_ms, args.alpha)
    decisions = [oracle.observe(index, event) for index, event in enumerate(parse_events(args.input), start=1)]

    if args.format == "json":
        print(json.dumps({"algorithm": "BackpressureOracle", "decisions": [asdict(d) for d in decisions]}, indent=2, sort_keys=True))
    else:
        print("seq\tstatus\tlatency_ms\tewma_error\trps\tconcurrency\tdelay_ms\treason")
        for d in decisions:
            print(f"{d.sequence}\t{d.status}\t{d.latency_ms}\t{d.ewma_error}\t{d.recommended_rps}\t{d.recommended_concurrency}\t{d.next_delay_ms}\t{d.reason}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"BackpressureOracle error: {exc}", file=sys.stderr)
        raise SystemExit(1)

# End of file. © 2026 Devin B. Royal. All rights reserved.
