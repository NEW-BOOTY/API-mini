#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$ROOT/build"

command -v go >/dev/null 2>&1 && (cd "$ROOT/algorithms/vector_priority_go" && go build -o "$ROOT/build/vector_priority" main.go) || echo "WARN: go missing; VectorPriority skipped."
command -v rustc >/dev/null 2>&1 && rustc "$ROOT/algorithms/stream_dedup_rust/main.rs" -o "$ROOT/build/stream_dedup" || echo "WARN: rustc missing; StreamDedup skipped."
command -v javac >/dev/null 2>&1 && javac -d "$ROOT/build" "$ROOT/algorithms/retention_planner_java/RetentionPlannerApi.java" || echo "WARN: javac missing; RetentionPlanner skipped."
command -v g++ >/dev/null 2>&1 && g++ -std=c++17 -O2 "$ROOT/algorithms/impact_estimator_cpp/impact_estimator.cpp" -o "$ROOT/build/impact_estimator" || echo "WARN: g++ missing; ImpactEstimator skipped."

# End of file. © 2026 Devin B. Royal. All rights reserved.
