#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
set -euo pipefail
source config/license.env
export LICENSE_KEY

echo "Starting Polyglot Algo API Suite..."

if command -v python3 >/dev/null; then
  python3 apis/meta/app.py &
  python3 apis/algo1/app.py &
  echo "Meta API: http://localhost:8000/meta/generate"
  echo "Algo1 Anomaly API: http://localhost:8001/anomaly/score"
else echo "[SKIP] Python APIs"; fi

if command -v go >/dev/null; then
  (cd apis/algo2 && go run server.go) &
  echo "Algo2 Priority API: http://localhost:8002/prioritize"
else echo "[SKIP] Go API"; fi

if command -v node >/dev/null; then
  (cd apis/algo3 && node server.js) &
  echo "Algo3 Recommender API: http://localhost:8003/recommend"
else echo "[SKIP] Node API"; fi

echo "Algo4 Dedup: apis/algo4/cli_wrapper.sh <LICENSE_KEY> < input.jsonl"
echo "Algo5 Retention: compile algorithms/algo5_retention_planner/src/RetentionPlanner.java"
echo "Algo6 DepImpact: dotnet run --project algorithms/algo6_dep_impact"
echo "Algo7 Throttle: gcc algorithms/algo7_fair_throttle/throttle.c -o throttle &&./throttle tenant1"

wait
# End of file. © 2026 Devin B. Royal. All rights reserved.
