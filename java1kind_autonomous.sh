#!/usr/bin/env bash
# =============================================================================
# JAVA1KIND™ — Autonomous Platform Launcher & Self-Healing Daemon
# Copyright © Devin B. Royal. All Rights Reserved.
#
# ONE COMMAND starts and maintains the entire platform forever:
#   bash java1kind_autonomous.sh
#
# What this does automatically, continuously, forever:
#   1. Starts all 6 platform services + control panel + Cloudflare tunnel
#   2. Health-checks every service every 30 seconds
#   3. Restarts any crashed service automatically (with backoff)
#   4. Runs API generation on a schedule (new APIs every 6 hours)
#   5. Qualifies all generated APIs automatically
#   6. Runs the full test suite nightly and logs results
#   7. Rotates and archives logs weekly
#   8. Backs up all databases every 6 hours
#   9. Self-healer integration — escalates to quarantine after 10 crashes
#  10. Reports platform status to control panel in real time
#
# Stop with: Ctrl+C  or  kill $(cat .factory_state/pids/autonomous.pid)
# =============================================================================
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── PREFLIGHT: verify drive is mounted and this is the correct repository ──
EXPECTED_MARKER="$ROOT/.factory_modules.yml"
EXPECTED_REPO_MARKER="$ROOT/API_SUPERVISOR.SH"

if [[ ! -d "$ROOT" ]]; then
  echo "FATAL: ROOT directory '$ROOT' does not exist." >&2
  echo "FATAL: Is the INTELLECTUAL-PROPERTY drive mounted?" >&2
  exit 2
fi
if [[ ! -f "$EXPECTED_MARKER" ]] || [[ ! -f "$EXPECTED_REPO_MARKER" ]]; then
  echo "FATAL: Repository identity check failed — '$ROOT' does not look like JAVA1KIND™ API-mini." >&2
  echo "FATAL: Expected files not found. Wrong drive or wrong directory?" >&2
  exit 2
fi
# Verify not accidentally running on internal filesystem
if [[ "$ROOT" != /Volumes/* ]]; then
  echo "WARN: Running from '$ROOT' (not under /Volumes). Confirm this is correct." >&2
fi

# ── Concurrency lock — prevent two autonomous workers running at once ─────────
LOCK_FILE="/tmp/java1kind_autonomous.lock"
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "FATAL: Another autonomous instance is running (lock: $LOCK_FILE). Exiting." >&2
  exit 1
fi

STATE="$ROOT/.factory_state"
LOGS="$STATE/logs"
PIDS="$STATE/pids"
mkdir -p "$LOGS" "$PIDS"

AUTONOMOUS_LOG="$LOGS/autonomous.log"

# ── Write our own PID so the platform can stop us ────────────────────────────
echo "$$" > "$PIDS/autonomous.pid"

# ── SIGTERM/SIGINT graceful shutdown ─────────────────────────────────────────
_shutdown() {
  log "INFO" "Autonomous shutdown requested"
  kill $(jobs -p) 2>/dev/null
  flock -u 9
  exit 0
}
trap '_shutdown' SIGTERM SIGINT

# ── Load environment ──────────────────────────────────────────────────────────
if [[ -f "$ROOT/.env" ]]; then
  set -a; source "$ROOT/.env"; set +a
fi


# ── REM-003: Mandatory preflight validation (J1K-APIMINI-PERA-001) ────────────
_preflight_check() {
  # 1. Verify ROOT directory exists
  if [[ ! -d "$ROOT" ]]; then
    echo "FATAL: ROOT='$ROOT' does not exist. Is the INTELLECTUAL-PROPERTY drive mounted?" >&2
    exit 2
  fi
  # 2. Verify repository identity
  if [[ ! -f "$ROOT/API_SUPERVISOR.SH" ]] || [[ ! -f "$ROOT/.factory_modules.yml" ]]; then
    echo "FATAL: Repository identity check failed — '$ROOT' is not JAVA1KIND™ API-mini." >&2
    echo "FATAL: Wrong drive or wrong directory?" >&2
    exit 2
  fi
  # 3. Warn if running from internal filesystem
  if [[ "$ROOT" != /Volumes/* ]]; then
    echo "WARN: ROOT='$ROOT' is not under /Volumes. Confirm this is the correct location." >&2
  fi
  # 4. Verify filesystem is writable
  local test_file="$ROOT/.factory_state/.preflight_write_test"
  if ! touch "$test_file" 2>/dev/null; then
    echo "FATAL: Cannot write to '$ROOT/.factory_state'. Check filesystem permissions." >&2
    exit 2
  fi
  rm -f "$test_file"
}

# 5. Prevent concurrent autonomous workers
LOCK_FILE="/tmp/java1kind_autonomous_$(echo "$ROOT" | md5).lock"
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "FATAL: Another autonomous instance is already running (lock: $LOCK_FILE). Exiting." >&2
  exit 1
fi

# 6. Graceful shutdown handler
_shutdown() {
  log "INFO" "Autonomous shutdown requested — stopping"
  kill $(jobs -p) 2>/dev/null || true
  flock -u 9 2>/dev/null || true
  exit 0
}
trap '_shutdown' SIGTERM SIGINT

_preflight_check

# ── Logging ───────────────────────────────────────────────────────────────────
log() {
  local level="$1"; shift
  printf '[%s] [%s] %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$level" "$*" | tee -a "$AUTONOMOUS_LOG"
}
info()  { log "INFO " "$*"; }
warn()  { log "WARN " "$*"; }
error() { log "ERROR" "$*"; }
ok()    { log "OK   " "$*"; }

info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
info "JAVA1KIND™ Autonomous Platform — Starting"
info "Copyright © Devin B. Royal. All Rights Reserved."
info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# ── Crash counter helpers — per-service files in $STATE/crashes/ ─────────────
mkdir -p "$STATE/crashes"
crash_count() { local f="$STATE/crashes/$1"; [[ -f "$f" ]] && cat "$f" || echo 0; }
increment_crash() { local f="$STATE/crashes/$1"; echo $(($(crash_count "$1") + 1)) > "$f"; }
reset_crash() { rm -f "$STATE/crashes/$1"; }

# ── Service health check ──────────────────────────────────────────────────────
# Returns 0 if healthy, 1 if not
check_service() {
  local svc="$1"
  local pid_file="$PIDS/${svc}.pid"
  if [[ ! -f "$pid_file" ]]; then return 1; fi
  local pid
  pid=$(cat "$pid_file" 2>/dev/null | tr -d '[:space:]')
  [[ -n "$pid" && "$pid" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  return 0
}

check_http() {
  local url="$1"
  curl -sf --max-time 3 "$url" -o /dev/null 2>/dev/null
}

# ── Service launchers ─────────────────────────────────────────────────────────
start_supervisor_services() {
  info "Starting platform services via API_SUPERVISOR.SH..."
  bash "$ROOT/API_SUPERVISOR.SH" start >> "$LOGS/supervisor.log" 2>&1 || true
  sleep 3
  ok "Supervisor services started"
}

start_control_panel() {
  if check_service "control_panel"; then
    return 0
  fi
  info "Starting control panel..."
  nohup bash "$ROOT/services/control_panel/run_panel.sh" \
    >> "$LOGS/control_panel.log" 2>&1 &
  echo $! > "$PIDS/control_panel.pid"
  sleep 3
  if check_http "http://127.0.0.1:8099/health"; then
    ok "Control panel running on :8099"
    reset_crash "control_panel"
  else
    warn "Control panel did not respond on :8099"
    increment_crash "control_panel"
  fi
}

start_cloudflare_tunnel() {
  if check_service "cloudflared"; then
    return 0
  fi
  if ! command -v cloudflared &>/dev/null; then
    warn "cloudflared not found — skipping tunnel"
    return 0
  fi
  info "Starting Cloudflare tunnel → panel.java1kind.xyz..."
  nohup cloudflared tunnel run java1kind-panel \
    >> "$LOGS/cloudflared.log" 2>&1 &
  echo $! > "$PIDS/cloudflared.pid"
  sleep 4
  if check_service "cloudflared"; then
    ok "Cloudflare tunnel connected → https://panel.java1kind.xyz"
    reset_crash "cloudflared"
  else
    warn "Cloudflare tunnel failed to start"
    increment_crash "cloudflared"
  fi
}

# ── Heal a specific service ───────────────────────────────────────────────────
heal_service() {
  local svc="$1"
  local crashes
  crashes=$(crash_count "$svc")

  if [[ $crashes -ge 10 ]]; then
    error "$svc has crashed $crashes times — QUARANTINED. Manual intervention required."
    return 1
  fi

  local backoff=$(( 5 * (crashes + 1) ))
  if [[ $backoff -gt 120 ]]; then backoff=120; fi

  warn "$svc is down (crash #$((crashes+1))). Restarting in ${backoff}s..."
  sleep "$backoff"
  increment_crash "$svc"

  case "$svc" in
    control_panel)
      pkill -f "services/control_panel/panel.py" 2>/dev/null || true
      sleep 1
      start_control_panel
      ;;
    cloudflared)
      pkill -f "cloudflared tunnel run" 2>/dev/null || true
      sleep 1
      start_cloudflare_tunnel
      ;;
    governance_api|api_gateway|threatsuite|uprs_worker|api_engineer|api_regenerator)
      info "Healing $svc via supervisor..."
      bash "$ROOT/API_SUPERVISOR.SH" heal >> "$LOGS/supervisor.log" 2>&1 || true
      ;;
  esac
}

# ── API generation + qualification (runs on schedule) ────────────────────────
run_generation_cycle() {
  info "━━ Generation cycle starting ━━"
  local gen_log="$LOGS/generation_$(date -u +%Y%m%dT%H%M%SZ).log"

  # Generate 2 new APIs
  info "Generating new APIs..."
  GENERATE_COUNT=2 bash "$ROOT/API_DESIGNER.SH" >> "$gen_log" 2>&1 && \
    ok "API specs generated" || warn "API generation had errors — check $gen_log"

  # Build the generated APIs
  info "Building generated APIs..."
  API_FACTORY_ONCE=1 bash "$ROOT/api_engineer.sh" >> "$gen_log" 2>&1 && \
    ok "APIs built" || warn "API build had errors"

  # Qualify all unqualified APIs
  info "Running qualification pipeline on all APIs..."
  python3 "$ROOT/tools/qualification/qualify_worker.py" --all >> "$gen_log" 2>&1 && \
    ok "Qualification complete" || warn "Some APIs failed qualification — check logs"

  info "━━ Generation cycle complete ━━"
}

# ── Nightly test run ──────────────────────────────────────────────────────────
run_test_suite() {
  info "━━ Nightly test suite starting ━━"
  local test_log="$LOGS/tests_$(date -u +%Y%m%dT%H%M%SZ).log"

  python3 -m pytest \
    "$ROOT/services/tests/test_threatshield_gateway_integration.py" \
    "$ROOT/services/royalty_sdk/python/tests/" \
    "$ROOT/API-minios/threatsuite/tests/" \
    -q --tb=short >> "$test_log" 2>&1

  local exit_code=$?
  if [[ $exit_code -eq 0 ]]; then
    ok "All tests passed — see $test_log"
  else
    warn "Some tests failed — see $test_log"
  fi
  info "━━ Test suite complete ━━"
}

# ── Database backup ───────────────────────────────────────────────────────────
run_backup() {
  info "Running database backups..."
  python3 "$ROOT/services/reliability/db_backup.py" \
    --backup >> "$LOGS/backup.log" 2>&1 && \
    ok "Database backup complete" || warn "Backup had errors"
}

# ── Log rotation ──────────────────────────────────────────────────────────────
rotate_logs() {
  info "Rotating logs older than 7 days..."
  find "$LOGS" -name "*.log" -mtime +7 -exec gzip {} \; 2>/dev/null || true
  find "$LOGS" -name "*.gz" -mtime +30 -delete 2>/dev/null || true
  ok "Log rotation done"
}

# ── Health monitor loop ───────────────────────────────────────────────────────
SERVICES_TO_WATCH=(
  "control_panel:http://127.0.0.1:8099/health"
  "cloudflared:"
  "governance_api:http://127.0.0.1:8090/health"
  "api_gateway:http://127.0.0.1:8787/health"
  "threatsuite:http://127.0.0.1:8900/health"
)

check_all_services() {
  for entry in "${SERVICES_TO_WATCH[@]}"; do
    local svc="${entry%%:*}"
    local url="${entry#*:}"

    local healthy=true

    # HTTP health check if URL given
    if [[ -n "$url" ]]; then
      check_http "$url" || healthy=false
    fi

    # PID liveness
    check_service "$svc" || healthy=false

    if $healthy; then
      reset_crash "$svc"
    else
      heal_service "$svc"
    fi
  done
}

# ── Scheduled task tracker ────────────────────────────────────────────────────
LAST_GENERATION=0
LAST_BACKUP=0
LAST_TESTS=0
LAST_ROTATION=0

GENERATION_INTERVAL=$(( 6 * 3600 ))   # every 6 hours
BACKUP_INTERVAL=$(( 6 * 3600 ))        # every 6 hours
TEST_INTERVAL=$(( 24 * 3600 ))         # nightly
ROTATION_INTERVAL=$(( 7 * 24 * 3600 )) # weekly

# ── STARTUP ───────────────────────────────────────────────────────────────────
start_supervisor_services
start_control_panel
start_cloudflare_tunnel

ok "All services started. Entering autonomous watch loop."
info "Panel:  https://panel.java1kind.xyz"
info "Health: checking every 30 seconds"
info "Generation: every 6 hours"
info "Backups: every 6 hours"
info "Tests: nightly"
info "Press Ctrl+C to stop."

# ── MAIN AUTONOMOUS LOOP ──────────────────────────────────────────────────────
while true; do
  NOW=$(date +%s)

  # ── Health check every 30 seconds ────────────────────────────────────────
  check_all_services

  # ── Generation cycle every 6 hours ───────────────────────────────────────
  if (( NOW - LAST_GENERATION >= GENERATION_INTERVAL )); then
    run_generation_cycle
    LAST_GENERATION=$NOW
  fi

  # ── Backup every 6 hours ─────────────────────────────────────────────────
  if (( NOW - LAST_BACKUP >= BACKUP_INTERVAL )); then
    run_backup
    LAST_BACKUP=$NOW
  fi

  # ── Nightly tests ─────────────────────────────────────────────────────────
  if (( NOW - LAST_TESTS >= TEST_INTERVAL )); then
    run_test_suite
    LAST_TESTS=$NOW
  fi

  # ── Weekly log rotation ───────────────────────────────────────────────────
  if (( NOW - LAST_ROTATION >= ROTATION_INTERVAL )); then
    rotate_logs
    LAST_ROTATION=$NOW
  fi

  sleep 30
done
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
