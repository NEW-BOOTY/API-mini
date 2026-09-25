#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "== SentinelLogLens =="
"$ROOT/bin/sentinel-loglens" -i "$ROOT/samples/loglens/ops.log" --top 5

echo "== BackpressureOracle =="
if command -v python3 >/dev/null 2>&1; then
  python3 "$ROOT/algorithms/02_backpressure_oracle/python/backpressure_oracle.py" -i "$ROOT/samples/backpressure/api_events.csv" --format table
else
  echo "python3 missing; skipping BackpressureOracle"
fi

echo "== PriorityCompass =="
if [ -x "$ROOT/bin/priority-compass" ]; then
  "$ROOT/bin/priority-compass" --input "$ROOT/samples/priority/tasks.json" --format table --now 2026-05-02
elif command -v go >/dev/null 2>&1; then
  (cd "$ROOT/algorithms/03_priority_compass/go" && go run ./cmd/priority_compass --input "$ROOT/samples/priority/tasks.json" --format table --now 2026-05-02)
else
  echo "go missing; skipping PriorityCompass"
fi

echo "== RecoWeaver =="
if [ -x "$ROOT/bin/reco-weaver" ]; then
  "$ROOT/bin/reco-weaver" --input "$ROOT/samples/reco/interactions.csv" --user devin --limit 3
elif command -v cargo >/dev/null 2>&1 || command -v rustc >/dev/null 2>&1; then
  "$ROOT/algorithms/04_reco_weaver/rust/run.sh" --input "$ROOT/samples/reco/interactions.csv" --user devin --limit 3
else
  echo "rust/cargo missing; skipping RecoWeaver"
fi

echo "== StreamGuardian =="
if command -v node >/dev/null 2>&1; then
  node "$ROOT/algorithms/05_stream_guardian/typescript/dist/stream_guardian.mjs" --input "$ROOT/samples/stream/events.ndjson" --key entity --merge safe
else
  echo "node missing; skipping StreamGuardian"
fi

echo "== BackupHorizon =="
if [ -x "$ROOT/bin/backup-horizon" ]; then
  "$ROOT/bin/backup-horizon" --input "$ROOT/samples/backup/backups.csv" --daily 3 --weekly 3 --monthly 3 --yearly 1 --budget 4GB
elif command -v javac >/dev/null 2>&1 && command -v java >/dev/null 2>&1; then
  "$ROOT/algorithms/06_backup_horizon/java/run.sh" --input "$ROOT/samples/backup/backups.csv" --daily 3 --weekly 3 --monthly 3 --yearly 1 --budget 4GB
else
  echo "java/javac missing; skipping BackupHorizon"
fi

echo "== ImpactRadar =="
if [ -x "$ROOT/bin/impact-radar" ]; then
  "$ROOT/bin/impact-radar" --graph "$ROOT/samples/impact/graph.txt" --changed "$ROOT/samples/impact/changed.txt"
elif command -v g++ >/dev/null 2>&1; then
  "$ROOT/algorithms/07_impact_radar/cpp/run.sh" --graph "$ROOT/samples/impact/graph.txt" --changed "$ROOT/samples/impact/changed.txt"
else
  echo "g++ missing; skipping ImpactRadar"
fi

# End of file. © 2026 Devin B. Royal. All rights reserved.
