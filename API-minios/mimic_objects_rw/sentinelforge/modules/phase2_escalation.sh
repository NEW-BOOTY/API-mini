#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
source "$HOME/sentinelforge/lib/parallel_manager.sh"
sf_load_env "$HOME/sentinelforge/.env"
sf_mkdirs
DRIFT_BURST_THRESHOLD="${DRIFT_BURST_THRESHOLD:-50}"
drift_count="$(sf_count_recent_drift)"
if [[ "$drift_count" -ge "$DRIFT_BURST_THRESHOLD" ]]; then
  log_warn "Phase II escalation triggered. drift_count=$drift_count"
  sf_run_parallel "ai_redline" bash "$HOME/sentinelforge/modules/ai_redline.sh"
  sf_run_parallel "auth_forge" bash "$HOME/sentinelforge/modules/auth_forge.sh"
  sf_run_parallel "visual_drift" bash "$HOME/sentinelforge/modules/visual_drift.sh"
  sf_wait_parallel || true
else
  log_info "Phase II single-path enrichment. drift_count=$drift_count"
  bash "$HOME/sentinelforge/modules/ai_redline.sh" || true
  bash "$HOME/sentinelforge/modules/visual_drift.sh" || true
fi

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
