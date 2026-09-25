#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
export SENTINELFORGE_ROOT="$ROOT"
source "$ROOT/lib/core.sh"

# SentinelForge daemon mode guard: external hunterd owns continuous looping.
if [[ "${SENTINELFORGE_DAEMON_MODE:-0}" == "1" ]]; then
  export RECURSIVE="NO"
  export ENABLE_RECURSIVE="NO"
  export MAX_RECURSIVE_CYCLES="0"
fi

validate_config
QUEUE_FILE="$ROOT/config/dynamic_queue.txt"
STATE_DB="$ROOT/config/persistence/state.sqlite"
mkdir -p "$ROOT/config/persistence" "$ROOT/raw_data" "$ROOT/reports/final" "$ROOT/logs"
: > "$QUEUE_FILE"
log_info "SentinelForge starting against $TARGET_URL"
[[ -f "$ROOT/lib/state.py" ]] && python3 "$ROOT/lib/state.py" init "$STATE_DB" || true
modules=(deps secrets web auth isolation abuse sentinel report vault)
cycle=0
max_cycles="${MAX_RECURSIVE_CYCLES:-1}"
while (( cycle < max_cycles )); do
  cycle=$((cycle+1))
  log_info "Audit cycle $cycle/$max_cycles"
  : > "$QUEUE_FILE"
  for module in "${modules[@]}"; do
    script="$ROOT/modules/$module.sh"
    if [[ -x "$script" ]]; then
      log_info "Executing module: $module"
      if ! "$script"; then
        log_warn "Module $module returned non-zero; continuing safely."
        write_finding "$module" medium "Module warning" "Module exited non-zero; inspect logs." "$script"
      fi
    else
      log_warn "Skipping missing module: $module"
    fi
  done
  [[ -f "$ROOT/lib/bridge.py" ]] && python3 "$ROOT/lib/bridge.py" --root "$ROOT" --state "$STATE_DB" || true
  pending=$(grep -v '^[[:space:]]*$' "$QUEUE_FILE" 2>/dev/null | sort -u | wc -l | tr -d ' ')
  if [[ "$pending" -le 0 ]]; then
    break
  fi
  if [[ "$cycle" -ge "$max_cycles" ]]; then
    log_warn "Recursive queue has $pending item(s), but max cycle limit reached; stopping to prevent loop."
    break
  fi
  sort -u "$QUEUE_FILE" -o "$QUEUE_FILE"
  if [[ "$pending" -gt "${MAX_QUEUE_SIZE:-50}" ]]; then
    log_warn "Queue limit reached ($pending); stopping recursion."
    break
  fi
done
log_info "Audit complete. Report: $ROOT/reports/final/report.html"
# Copyright © 2026, Devin B. Royal. All rights reserved.

# SentinelForge Phase II escalation hook.
if [[ -x "$HOME/sentinelforge/modules/phase2_escalation.sh" ]]; then
  bash "$HOME/sentinelforge/modules/phase2_escalation.sh" || true
fi
