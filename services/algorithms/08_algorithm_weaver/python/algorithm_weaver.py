#!/usr/bin/env python3
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
"""
AlgorithmWeaver — Cross-algorithm orchestration and signal fusion pipeline.

Embeds BackpressureOracle logic to rate-limit pipeline execution under load,
and PriorityCompass logic to rank which algorithms execute first based on
urgency, impact, and current system pressure.

When all stages complete, the unified signal envelope is written to disk so
MutationForge and GenesisMind can consume it for fusion and generation.

Usage:
  algorithm_weaver.py --plan plan.json [--output envelope.json] [--dry-run]

Plan JSON schema:
  {
    "stages": [
      {
        "id": "stage_id",
        "algorithm": "sentinel_loglens|backpressure_oracle|priority_compass|...",
        "bin": "/path/to/bin/sentinel-loglens",
        "args": ["--input", "logs.txt"],
        "urgency": 8.5,
        "impact": 9.0,
        "effort": 2.0,
        "depends_on": []
      }
    ],
    "base_rps": 4.0,
    "max_rps": 12.0,
    "target_latency_ms": 800
  }
"""

from __future__ import annotations

import argparse
import datetime
import json
import math
import subprocess
import sys
import time
from collections import Counter
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any, Dict, List, Optional, Set


# ---------------------------------------------------------------------------
# Embedded BackpressureOracle
# Mirrors the EWMA rate-limiting logic from algorithm 02 verbatim so this
# orchestrator self-throttles under load without an external dependency.
# ---------------------------------------------------------------------------

class EmbeddedBackpressure:
    def __init__(self, base_rps: float, min_rps: float, max_rps: float,
                 target_latency_ms: float, alpha: float = 0.35) -> None:
        self.base_rps = max(min(base_rps, max_rps), min_rps)
        self.min_rps = min_rps
        self.max_rps = max_rps
        self.target_latency_ms = max(target_latency_ms, 1.0)
        self.alpha = min(max(alpha, 0.01), 0.99)
        self.ewma_error = 0.0
        self.ewma_latency = target_latency_ms
        self.current_rps = self.base_rps

    def observe(self, success: bool, latency_ms: float) -> Dict[str, Any]:
        err = 0.0 if success else 1.0
        self.ewma_error = self.alpha * err + (1 - self.alpha) * self.ewma_error
        self.ewma_latency = self.alpha * latency_ms + (1 - self.alpha) * self.ewma_latency
        lat_p = max(0.0, (self.ewma_latency - self.target_latency_ms) / self.target_latency_ms)
        err_p = min(1.0, self.ewma_error * 1.8)
        pressure = min(1.0, err_p * 0.70 + lat_p * 0.30)
        if pressure > 0.50:
            self.current_rps = max(self.min_rps, self.current_rps * (1.0 - min(0.70, pressure * 0.65)))
            delay_ms = int(250 + pressure * 1750)
            reason = "high_pressure_throttle"
        elif pressure > 0.20:
            self.current_rps = max(self.min_rps, self.current_rps * 0.92)
            delay_ms = int(75 + pressure * 400)
            reason = "moderate_pressure_ramp"
        else:
            self.current_rps = min(self.max_rps, self.current_rps + max(0.10, self.base_rps * 0.03))
            delay_ms = 0
            reason = "healthy_increase"
        return {
            "current_rps": round(self.current_rps, 3),
            "ewma_error": round(self.ewma_error, 5),
            "ewma_latency_ms": round(self.ewma_latency, 3),
            "delay_ms": delay_ms,
            "pressure": round(pressure, 4),
            "reason": reason,
        }

    def wait(self) -> None:
        if self.current_rps > 0:
            time.sleep(1.0 / self.current_rps)


# ---------------------------------------------------------------------------
# Embedded PriorityCompass
# Mirrors the scoring heuristic from algorithm 03 so stages are ranked by
# urgency/impact/effort before execution — no external binary needed.
# ---------------------------------------------------------------------------

def compass_score(urgency: float, impact: float, effort: float,
                  pressure: float, age_seconds: float) -> float:
    effort = max(effort, 1.0)
    leverage = (impact * impact) / effort
    aging_boost = min(8.0, math.log1p(age_seconds / 60.0) * 1.5)
    pressure_penalty = pressure * 4.0
    return round(urgency * 4.0 + leverage * 3.0 + aging_boost - pressure_penalty, 4)


# ---------------------------------------------------------------------------
# Stage and Envelope models
# ---------------------------------------------------------------------------

@dataclass
class Stage:
    id: str
    algorithm: str
    bin: str
    args: List[str]
    urgency: float = 5.0
    impact: float = 5.0
    effort: float = 1.0
    depends_on: List[str] = field(default_factory=list)
    score: float = 0.0
    status: str = "pending"
    output: Optional[Dict[str, Any]] = None
    latency_ms: float = 0.0
    error: Optional[str] = None


@dataclass
class Envelope:
    pipeline_id: str
    generated_at: str
    stages_run: int
    stages_ok: int
    total_latency_ms: float
    pressure_trace: List[Dict[str, Any]]
    stage_outputs: Dict[str, Any]
    fused_signals: Dict[str, Any]
    genesis_seed: Dict[str, Any]


# ---------------------------------------------------------------------------
# Pipeline logic
# ---------------------------------------------------------------------------

def load_plan(path: Path) -> Dict[str, Any]:
    if not path.exists():
        raise FileNotFoundError(f"plan not found: {path}")
    return json.loads(path.read_text(encoding="utf-8"))


def resolve_order(stages: List[Stage]) -> List[Stage]:
    index = {s.id: s for s in stages}
    visited: Set[str] = set()
    order: List[Stage] = []

    def visit(sid: str, chain: Set[str]) -> None:
        if sid in chain:
            raise ValueError(f"circular dependency at stage '{sid}'")
        if sid in visited:
            return
        chain.add(sid)
        for dep in index[sid].depends_on:
            if dep not in index:
                raise ValueError(f"stage '{sid}' depends on unknown '{dep}'")
            visit(dep, chain)
        chain.discard(sid)
        visited.add(sid)
        order.append(index[sid])

    for s in stages:
        visit(s.id, set())
    order.sort(key=lambda s: -s.score)
    return order


def run_stage(stage: Stage, dry_run: bool) -> None:
    cmd = [stage.bin] + stage.args
    if dry_run:
        stage.status = "ok"
        stage.latency_ms = 1.0
        stage.output = {
            "algorithm": stage.algorithm,
            "dry_run": True,
            "cmd": cmd,
            # Synthetic signal so fuse_signals and genesis_seed have data to work with
            "ranked_tasks": [{"score": 7.5, "reasons": ["dry_run_signal"]},
                             {"score": 5.0, "reasons": ["dry_run_signal"]}],
            "decisions":    [{"recommended_rps": 10.0}, {"recommended_rps": 8.5}],
            "clusters":     [{"anomaly_score": 3.2}, {"anomaly_score": 1.1}],
        }
        return
    t0 = time.monotonic()
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        stage.latency_ms = (time.monotonic() - t0) * 1000.0
        if result.returncode != 0:
            stage.status = "error"
            stage.error = result.stderr.strip()[:512]
        else:
            stage.status = "ok"
            try:
                stage.output = json.loads(result.stdout)
            except json.JSONDecodeError:
                stage.output = {"raw": result.stdout[:2048]}
    except subprocess.TimeoutExpired:
        stage.latency_ms = (time.monotonic() - t0) * 1000.0
        stage.status = "timeout"
        stage.error = "timed out after 120s"
    except FileNotFoundError:
        stage.latency_ms = (time.monotonic() - t0) * 1000.0
        stage.status = "missing_binary"
        stage.error = f"binary not found: {stage.bin}"


def fuse_signals(stages: List[Stage]) -> Dict[str, Any]:
    """
    Extract common semantic fields from all stage outputs and merge them into
    a unified signal vector. This is the data MutationForge blends into a
    fused scoring genome.
    """
    all_scores: List[float] = []
    all_reasons: List[str] = []
    anomaly_scores: List[float] = []
    rps_signals: List[float] = []
    impact_nodes: List[str] = []
    rec_items: List[str] = []

    for stage in stages:
        if not stage.output:
            continue
        out = stage.output
        for key in ("ranked_tasks", "recommendations", "clusters", "ranked", "impacted"):
            for item in out.get(key, [])[:5]:
                if not isinstance(item, dict):
                    continue
                for sk in ("score", "anomaly_score", "risk"):
                    if sk in item:
                        try:
                            all_scores.append(float(item[sk]))
                        except (TypeError, ValueError):
                            pass
                for rk in ("reasons", "top_terms"):
                    all_reasons.extend(str(r) for r in item.get(rk, [])[:3])
                if "module" in item:
                    impact_nodes.append(str(item["module"]))
                if "item" in item:
                    rec_items.append(str(item["item"]))
        for d in out.get("decisions", []):
            if isinstance(d, dict):
                for rk in ("recommended_rps", "allowed_rps"):
                    if rk in d:
                        try:
                            rps_signals.append(float(d[rk]))
                        except (TypeError, ValueError):
                            pass
        for c in out.get("clusters", []):
            if isinstance(c, dict):
                try:
                    anomaly_scores.append(float(c.get("anomaly_score", 0)))
                except (TypeError, ValueError):
                    pass

    def mean(lst: List[float]) -> float:
        return round(sum(lst) / len(lst), 4) if lst else 0.0

    reason_freq = Counter(all_reasons)
    return {
        "mean_score": mean(all_scores),
        "max_score": round(max(all_scores), 4) if all_scores else 0.0,
        "score_count": len(all_scores),
        "mean_rps": mean(rps_signals),
        "max_anomaly": round(max(anomaly_scores), 4) if anomaly_scores else 0.0,
        "top_reasons": [r for r, _ in reason_freq.most_common(10)],
        "impact_nodes": list(dict.fromkeys(impact_nodes))[:10],
        "recommendation_items": list(dict.fromkeys(rec_items))[:10],
        "signal_richness": len(all_scores) + len(rps_signals) + len(anomaly_scores),
    }


def build_genesis_seed(stages: List[Stage], fused: Dict[str, Any]) -> Dict[str, Any]:
    """
    Build the behavioral genome that GenesisMind uses to synthesize new
    algorithm source code. Encodes observed scoring patterns and a mutation
    vector derived from cross-algorithm variance.
    """
    algo_names = [s.algorithm for s in stages if s.status == "ok"]
    latencies = [s.latency_ms for s in stages if s.status == "ok"]
    scores_by_algo: Dict[str, Any] = {}

    for stage in stages:
        if not stage.output or stage.status != "ok":
            continue
        extracted: List[float] = []
        for key in ("ranked_tasks", "recommendations", "clusters", "ranked", "impacted", "decisions"):
            for item in stage.output.get(key, [])[:3]:
                if isinstance(item, dict):
                    for sk in ("score", "anomaly_score", "risk", "recommended_rps"):
                        if sk in item:
                            try:
                                extracted.append(float(item[sk]))
                            except (TypeError, ValueError):
                                pass
        if extracted:
            scores_by_algo[stage.algorithm] = {
                "mean": round(sum(extracted) / len(extracted), 4),
                "max": round(max(extracted), 4),
                "count": len(extracted),
            }

    means = [v["mean"] for v in scores_by_algo.values()]
    variance = 0.0
    if len(means) > 1:
        avg = sum(means) / len(means)
        variance = round(sum((m - avg) ** 2 for m in means) / len(means), 6)

    return {
        "algorithms_observed": algo_names,
        "scores_by_algorithm": scores_by_algo,
        "cross_algo_variance": variance,
        "mean_latency_ms": round(sum(latencies) / len(latencies), 2) if latencies else 0.0,
        "signal_richness": fused.get("signal_richness", 0),
        "top_reasons": fused.get("top_reasons", []),
        "mutation_pressure": round(min(1.0, variance / max(fused.get("mean_score", 1.0), 0.001)), 4),
        "ready_for_genesis": fused.get("signal_richness", 0) >= 5,
    }


def main(argv: List[str]) -> int:
    parser = argparse.ArgumentParser(description="AlgorithmWeaver — cross-algorithm orchestration pipeline.")
    parser.add_argument("--plan", required=True, type=Path)
    parser.add_argument("--output", type=Path, default=None)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--format", choices=("json", "summary"), default="json")
    args = parser.parse_args(argv)

    plan = load_plan(args.plan)
    raw_stages = plan.get("stages", [])
    if not raw_stages:
        raise ValueError("plan must contain at least one stage")

    throttle = EmbeddedBackpressure(
        float(plan.get("base_rps", 4.0)),
        1.0,
        float(plan.get("max_rps", 12.0)),
        float(plan.get("target_latency_ms", 800.0)),
    )
    pressure_trace: List[Dict[str, Any]] = []
    created_at = time.time()

    stages = [
        Stage(
            id=s["id"],
            algorithm=s.get("algorithm", s["id"]),
            bin=s["bin"],
            args=s.get("args", []),
            urgency=float(s.get("urgency", 5.0)),
            impact=float(s.get("impact", 5.0)),
            effort=float(s.get("effort", 1.0)),
            depends_on=s.get("depends_on", []),
        )
        for s in raw_stages
    ]

    for stage in stages:
        stage.score = compass_score(
            stage.urgency, stage.impact, stage.effort,
            throttle.ewma_error, time.time() - created_at,
        )

    ordered = resolve_order(stages)

    for stage in ordered:
        throttle.wait()
        run_stage(stage, args.dry_run)
        bp = throttle.observe(stage.status == "ok", stage.latency_ms)
        bp["stage_id"] = stage.id
        bp["stage_status"] = stage.status
        pressure_trace.append(bp)

    fused = fuse_signals(ordered)
    seed = build_genesis_seed(ordered, fused)

    envelope = Envelope(
        pipeline_id=f"weaver_{int(time.time())}",
        generated_at=datetime.datetime.utcnow().isoformat(timespec="seconds") + "Z",
        stages_run=len(ordered),
        stages_ok=sum(1 for s in ordered if s.status == "ok"),
        total_latency_ms=round(sum(s.latency_ms for s in ordered), 2),
        pressure_trace=pressure_trace,
        stage_outputs={s.id: s.output for s in ordered},
        fused_signals=fused,
        genesis_seed=seed,
    )

    payload = asdict(envelope)

    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(payload, indent=2), encoding="utf-8")

    if args.format == "summary":
        print(
            f"AlgorithmWeaver: {envelope.stages_ok}/{envelope.stages_run} ok  "
            f"latency={envelope.total_latency_ms:.0f}ms  "
            f"richness={fused['signal_richness']}  "
            f"genesis_ready={seed['ready_for_genesis']}"
        )
    else:
        print(json.dumps(payload, indent=2))

    return 0 if envelope.stages_ok == envelope.stages_run else 1


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except Exception as exc:
        print(f"AlgorithmWeaver error: {exc}", file=sys.stderr)
        raise SystemExit(1)

# End of file. © 2026 Devin B. Royal. All rights reserved.
