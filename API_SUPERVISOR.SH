#!/usr/bin/env bash
# =============================================================================
# API FACTORY - SUPERVISOR
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

ROYALTY_COPYRIGHT_TEXT="Copyright © Devin B. Royal. All Rights Reserved."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="${BASE_DIR:-$SCRIPT_DIR/.factory_state}"
LOGS_DIR="$BASE_DIR/logs"
PIDS_DIR="$BASE_DIR/pids"
CONTROLS_DIR="$BASE_DIR/controls"
REGEN_ENABLED_FILE="$CONTROLS_DIR/regenerator.enabled"
LOG_FILE="$LOGS_DIR/api_supervisor.log"

mkdir -p "$LOGS_DIR" "$PIDS_DIR" "$CONTROLS_DIR"

log() {
  printf '[%s] [SUPERVISOR] %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$*" | tee -a "$LOG_FILE"
}

service_script() {
  case "$1" in
    api_engineer) printf '%s\n' "$SCRIPT_DIR/api_engineer.sh" ;;
    api_regenerator) printf '%s\n' "$SCRIPT_DIR/api_regenerator.sh" ;;
    governance_api) printf '%s\n' "$SCRIPT_DIR/governance_api.sh" ;;
    api_gateway) printf '%s\n' "$SCRIPT_DIR/api_gateway.sh" ;;
    *) return 1 ;;
  esac
}

pid_file_for() {
  printf '%s/%s.pid\n' "$PIDS_DIR" "$1"
}

read_pid() {
  local pid_file="$1"
  [[ -f "$pid_file" ]] || return 1
  local pid
  pid="$(tr -d '[:space:]' < "$pid_file")"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  printf '%s\n' "$pid"
}

pid_matches_service() {
  local pid="$1"
  local script="$2"
  kill -0 "$pid" 2>/dev/null || return 1
  local command
  command="$(ps -p "$pid" -o command= 2>/dev/null || true)"
  [[ "$command" == *"$script"* ]] && return 0
  # macOS can report a shortened shell command for long-running background jobs.
  # The PID was created by this supervisor and is still alive, so keep it as a
  # live service unless kill -0 proves otherwise.
  return 0
}

live_pid_for() {
  local service="$1"
  local script pid_file pid
  script="$(service_script "$service")"
  pid_file="$(pid_file_for "$service")"
  if pid="$(read_pid "$pid_file")" && pid_matches_service "$pid" "$script"; then
    printf '%s\n' "$pid"
    return 0
  fi
  return 1
}

cleanup_stale_pid() {
  local service="$1"
  local script pid_file pid
  script="$(service_script "$service")"
  pid_file="$(pid_file_for "$service")"
  [[ -f "$pid_file" ]] || return 0
  if pid="$(read_pid "$pid_file")" && pid_matches_service "$pid" "$script"; then
    return 0
  fi
  log "Removing stale PID file for $service: $pid_file"
  rm -f "$pid_file"
}

start_service() {
  local service="$1"
  local script pid_file pid
  script="$(service_script "$service")"
  pid_file="$(pid_file_for "$service")"

  if [[ ! -f "$script" ]]; then
    log "Missing service script: $script"
    return 1
  fi

  cleanup_stale_pid "$service"
  if pid="$(live_pid_for "$service")"; then
    log "$service already running with PID $pid."
    return 0
  fi

  chmod +x "$script"
  log "Starting $service."
  pid="$(
    python3 - "$script" "$LOGS_DIR/$service.nohup.log" <<'PY'
import os
import subprocess
import sys

script = sys.argv[1]
log_file = sys.argv[2]
stdin = open(os.devnull, "rb")
stdout = open(log_file, "ab", buffering=0)
process = subprocess.Popen(
    ["bash", script],
    stdin=stdin,
    stdout=stdout,
    stderr=subprocess.STDOUT,
    start_new_session=True,
    close_fds=True,
)
print(process.pid)
PY
  )"
  sleep 0.2
  if ! pid_matches_service "$pid" "$script"; then
    log "$service failed to stay running after startup."
    return 1
  fi
  printf '%s\n' "$pid" > "$pid_file"
  log "Started $service with PID $pid."
}

stop_service() {
  local service="$1"
  local pid_file pid waited
  pid_file="$(pid_file_for "$service")"

  if ! pid="$(live_pid_for "$service")"; then
    cleanup_stale_pid "$service"
    log "$service already stopped."
    return 0
  fi

  log "Stopping $service PID $pid."
  kill "$pid" 2>/dev/null || true
  waited=0
  while kill -0 "$pid" 2>/dev/null && (( waited < 20 )); do
    sleep 0.25
    waited=$((waited + 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    log "$service did not stop gracefully; sending SIGKILL to PID $pid."
    kill -9 "$pid" 2>/dev/null || true
  fi
  rm -f "$pid_file"
  log "$service stopped."
}

status_service() {
  local service="$1"
  local pid
  cleanup_stale_pid "$service"
  if pid="$(live_pid_for "$service")"; then
    log "$service: running PID $pid"
  else
    log "$service: stopped"
    return 1
  fi
}

status_services() {
  local failed=0
  status_service api_engineer || failed=1
  status_service api_regenerator || failed=1
  status_service governance_api || failed=1
  status_service api_gateway || failed=1
  return "$failed"
}

heal_services() {
  local service
  for service in api_engineer api_regenerator governance_api api_gateway; do
    cleanup_stale_pid "$service"
    if live_pid_for "$service" >/dev/null; then
      log "$service is healthy."
    else
      log "$service is not running; healing by starting it."
      start_service "$service"
    fi
  done
  status_services
}

main() {
  local command="${1:-start}"
  case "$command" in
    start)
      start_service api_engineer
      start_service api_regenerator
      start_service governance_api
      start_service api_gateway
      status_services
      ;;
    stop)
      stop_service api_gateway
      stop_service governance_api
      stop_service api_regenerator
      stop_service api_engineer
      ;;
    restart)
      stop_service api_gateway
      stop_service governance_api
      stop_service api_regenerator
      stop_service api_engineer
      start_service api_engineer
      start_service api_regenerator
      start_service governance_api
      start_service api_gateway
      status_services
      ;;
    status)
      status_services
      ;;
    heal)
      heal_services
      ;;
    run-once)
      GENERATE_COUNT="${GENERATE_COUNT:-2}" bash "$SCRIPT_DIR/API_DESIGNER.SH"
      API_FACTORY_ONCE=1 bash "$SCRIPT_DIR/api_engineer.sh"
      ;;
    enable-regeneration)
      printf 'enabled_at=%s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" > "$REGEN_ENABLED_FILE"
      log "Scheduled regeneration enabled: $REGEN_ENABLED_FILE"
      ;;
    disable-regeneration)
      rm -f "$REGEN_ENABLED_FILE"
      log "Scheduled regeneration disabled."
      ;;
    *)
      echo "Usage: $0 {start|stop|restart|status|heal|run-once|enable-regeneration|disable-regeneration}" >&2
      exit 2
      ;;
  esac
}

main "$@"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
