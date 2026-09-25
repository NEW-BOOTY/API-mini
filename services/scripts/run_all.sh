#!/bin/bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail

echo "=== Polyglot Algo Suite Launcher ==="
echo "License: DEVIN-ROYAL-PRO-2026-VALID (set env var)"

# Check runtimes
command -v python3 >/dev/null && echo "Python: OK" || echo "Python: MISSING (some APIs skipped)"
command -v go >/dev/null && echo "Go: OK" || echo "Go: MISSING"
command -v node >/dev/null && echo "Node: OK" || echo "Node: MISSING"

echo "Starting APIs in background..."
python3 "${PROJECT_ROOT}/apis/anomaly_scorer_api.py" > logs/anomaly.log 2>&1 &
python3 "${PROJECT_ROOT}/apis/retention_planner_api.py" > logs/retention.log 2>&1 &
node "${PROJECT_ROOT}/apis/recommender_api.js" > logs/recommender.log 2>&1 &

echo "APIs:"
echo "- Anomaly Scorer: http://localhost:8081"
echo "- Task Prioritizer: go run apis/task_prioritizer_api.go (port 8082)"
echo "- Recommender: http://localhost:8083"
echo "- Retention Planner: http://localhost:8084"

echo "Meta Generator: python3 ${PROJECT_ROOT}/meta/generator.py"
echo "Example: echo '{\"events\": [1,2,100]}' | python3 algorithms/anomaly_scorer/scorer.py"
End of file. © 2026 Devin B. Royal. All rights reserved.
