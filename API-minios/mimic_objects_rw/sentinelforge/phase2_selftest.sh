#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
sf_load_env "$HOME/sentinelforge/.env"
sf_mkdirs
sf_tool_status_json
failures=0
for file in "$HOME/sentinelforge/lib/core.sh" "$HOME/sentinelforge/lib/parallel_manager.sh" "$HOME/sentinelforge/modules/ai_redline.sh" "$HOME/sentinelforge/modules/auth_forge.sh" "$HOME/sentinelforge/modules/visual_drift.sh" "$HOME/sentinelforge/modules/phase2_escalation.sh" "$HOME/sentinelforge/sentinelforge_hunterd.sh" "$HOME/sentinelforge/huntctl.sh"; do
  if [[ ! -x "$file" ]]; then
    log_err "Missing executable: $file"
    failures=$((failures + 1))
  fi
done
if ! sf_require_authorized_target; then failures=$((failures + 1)); fi
if [[ "$failures" -gt 0 ]]; then
  log_err "Phase II selftest failed with $failures issue(s)."
  exit 1
fi
log_info "Phase II selftest passed."
cat "$HOME/sentinelforge/raw_data/tool_status.json"

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
