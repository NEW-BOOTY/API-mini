#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'

export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
source "$HOME/sentinelforge/lib/parallel_manager.sh"

sf_load_env "$HOME/sentinelforge/.env"
sf_mkdirs
sf_require_authorized_target

readonly LOCK_FILE="$HOME/sentinelforge/runtime/hunter.lock"
readonly PID_FILE="$HOME/sentinelforge/runtime/hunter.pid"
readonly STOP_FILE="$HOME/sentinelforge/runtime/STOP_HUNTING"
readonly STATE_FILE="$HOME/sentinelforge/runtime/hunter_state.json"
readonly DAEMON_LOG="$HOME/sentinelforge/runtime/hunterd.log"

HUNT_INTERVAL_SECONDS="${HUNT_INTERVAL_SECONDS:-120}"
HUNT_MAX_RUNTIME_SECONDS="${HUNT_MAX_RUNTIME_SECONDS:-1200}"
HUNT_BACKOFF_MAX_SECONDS="${HUNT_BACKOFF_MAX_SECONDS:-900}"
DRIFT_BURST_THRESHOLD="${DRIFT_BURST_THRESHOLD:-50}"

cleanup() {
  rm -f "$LOCK_FILE"
  log_warn "SentinelForge hunter daemon stopped."
}
trap cleanup EXIT INT TERM

if [[ -f "$LOCK_FILE" ]]; then
  old_pid="$(cat "$LOCK_FILE" 2>/dev/null || true)"
  if [[ -n "${old_pid:-}" ]] && kill -0 "$old_pid" 2>/dev/null; then
    log_err "Hunter already running with PID $old_pid"
    exit 1
  fi
  rm -f "$LOCK_FILE"
fi

echo "$$" > "$LOCK_FILE"
echo "$$" > "$PID_FILE"

write_state() {
  local status="$1" cycle="$2" exit_code="$3" backoff="$4" drift="$5"
  python3 - "$STATE_FILE" "$status" "$cycle" "$exit_code" "$backoff" "$drift" <<'PY'
import json
import sys
import time
path, status, cycle, exit_code, backoff, drift = sys.argv[1:]
data = {"status": status, "cycle": int(cycle), "last_exit_code": int(exit_code), "backoff_seconds": int(backoff), "drift_count": int(drift), "updated_epoch": int(time.time())}
with open(path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
PY
}

run_one_cycle() {
  export SENTINELFORGE_DAEMON_MODE="1"
  export ENABLE_RECURSIVE="NO"
  export RECURSIVE="NO"
  export MAX_RECURSIVE_CYCLES="0"
  if command -v timeout >/dev/null 2>&1; then
    timeout "$HUNT_MAX_RUNTIME_SECONDS" bash "$HOME/sentinelforge/main.sh"
  else
    bash "$HOME/sentinelforge/main.sh"
  fi
}

run_drift_burst_modules() {
  local drift_count="$1"
  [[ "$drift_count" -ge "$DRIFT_BURST_THRESHOLD" ]] || return 0
  log_warn "Drift burst detected: $drift_count changes. Launching parallel escalation."
  sf_finding "orchestrator" "high" "drift burst escalation" "$drift_count drift events"
  [[ -x "$HOME/sentinelforge/modules/ai_redline.sh" ]] && sf_run_parallel "ai_redline" bash "$HOME/sentinelforge/modules/ai_redline.sh"
  [[ -x "$HOME/sentinelforge/modules/auth_forge.sh" ]] && sf_run_parallel "auth_forge" bash "$HOME/sentinelforge/modules/auth_forge.sh"
  [[ -x "$HOME/sentinelforge/modules/visual_drift.sh" ]] && sf_run_parallel "visual_drift" bash "$HOME/sentinelforge/modules/visual_drift.sh"
  sf_wait_parallel || true
}

cycle=0
backoff="$HUNT_INTERVAL_SECONDS"
log_info "SentinelForge Autonomous Hunter online. interval=${HUNT_INTERVAL_SECONDS}s threshold=${DRIFT_BURST_THRESHOLD}"

while true; do
  [[ -f "$STOP_FILE" ]] && { write_state "stopped" "$cycle" 0 "$backoff" 0; exit 0; }
  cycle=$((cycle + 1))
  log_info "Hunting cycle $cycle started."
  set +e
  run_one_cycle >> "$DAEMON_LOG" 2>&1
  exit_code=$?
  set -e
  drift_count="$(sf_count_recent_drift)"
  run_drift_burst_modules "$drift_count"
  if [[ "$exit_code" -eq 0 ]]; then
    backoff="$HUNT_INTERVAL_SECONDS"
    write_state "healthy" "$cycle" "$exit_code" "$backoff" "$drift_count"
    log_info "Hunting cycle $cycle completed. drift_count=$drift_count"
  else
    backoff=$((backoff * 2))
    [[ "$backoff" -gt "$HUNT_BACKOFF_MAX_SECONDS" ]] && backoff="$HUNT_BACKOFF_MAX_SECONDS"
    write_state "backoff" "$cycle" "$exit_code" "$backoff" "$drift_count"
    log_warn "Hunting cycle $cycle exited with code $exit_code. backoff=${backoff}s drift_count=$drift_count"
  fi
  sleep "$backoff"
done

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
