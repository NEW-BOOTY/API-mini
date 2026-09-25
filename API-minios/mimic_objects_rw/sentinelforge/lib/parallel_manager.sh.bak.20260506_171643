#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'

source "$HOME/sentinelforge/lib/core.sh"

SF_PARALLEL_MAX="${SF_PARALLEL_MAX:-4}"
SF_PARALLEL_LOG_DIR="${SF_PARALLEL_LOG_DIR:-$HOME/sentinelforge/runtime/parallel}"
mkdir -p "$SF_PARALLEL_LOG_DIR"

sf_wait_for_slot() {
  local max_jobs="${1:-$SF_PARALLEL_MAX}"
  while true; do
    local active
    active="$(jobs -rp | wc -l | tr -d ' ')"
    [[ "$active" -lt "$max_jobs" ]] && return 0
    sleep 0.2
  done
}

sf_run_parallel() {
  local name="$1"
  shift
  local logfile="$SF_PARALLEL_LOG_DIR/${name}_$(date +%Y%m%d_%H%M%S)_$$.log"
  sf_wait_for_slot "$SF_PARALLEL_MAX"
  (
    set +e
    log_info "Parallel task started: $name"
    "$@" >"$logfile" 2>&1
    local code=$?
    if [[ "$code" -eq 0 ]]; then
      log_info "Parallel task completed: $name"
    else
      log_warn "Parallel task failed: $name exit=$code log=$logfile"
      sf_finding "parallel_manager" "medium" "parallel task failed" "$name exit=$code log=$logfile"
    fi
    exit "$code"
  ) &
}

sf_wait_parallel() {
  local code=0
  for job in $(jobs -rp); do
    wait "$job" || code=1
  done
  return "$code"
}

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
