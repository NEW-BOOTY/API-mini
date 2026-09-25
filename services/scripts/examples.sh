#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export LICENSE_KEY="${LICENSE_KEY:-JAVA1KIND-MARKETPLACE-DEMO-KEY}"

echo '{"values":[10,11,9,10,12,55],"target":55}' | python3 "$ROOT/algorithms/aegis_anomaly_python/aegis_anomaly.py"
echo '{"tasks":[{"id":"fix-prod","urgency":9,"impact":9,"effort":3,"risk":8,"revenue":7,"deadline_hours":4}]}' | "$ROOT/build/vector_priority" || true
echo '{"records":["A-100 paid","a-100 paid","B-200 open"]}' | "$ROOT/build/stream_dedup" || true
echo '{"user":{"interests":["java","security"],"seen":[]},"items":[{"id":"x","tags":["java"],"quality":9,"margin":4}]}' | node "$ROOT/algorithms/signal_recommender_node/server.js" || true
echo '{"daily":14,"weekly":8,"monthly":12,"legal_hold_days":365}' | java -cp "$ROOT/build" RetentionPlannerApi || true
echo '{"changed":["auth","db"],"dependencies":[["api","auth"],["web","api"],["jobs","db"]]}' | "$ROOT/build/impact_estimator" || true
echo '{"capacity":100,"tenants":[{"tenant":"alpha","demand":80},{"tenant":"beta","demand":40}]}' | "$ROOT/apis/fairness_controller_api.sh"
python3 "$ROOT/meta_algorithm/meta_generator.py" royal-seed

# End of file. © 2026 Devin B. Royal. All rights reserved.
