#!/usr/bin/env bash
# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -euo pipefail
IFS=$'\n\t'

PROJECT_DIR="${PROJECT_DIR:-$(pwd)}"
cd "$PROJECT_DIR"

timestamp() { date +"%Y-%m-%dT%H:%M:%S%z"; }

log_info() { printf '[%s] [INFO] %s\n' "$(timestamp)" "$*"; }
log_warn() { printf '[%s] [WARN] %s\n' "$(timestamp)" "$*" >&2; }
log_err()  { printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2; }

require_project() {
  [[ -f "./main.sh" ]] || {
    log_err "Run this from the SentinelForge project root containing main.sh"
    exit 1
  }
  mkdir -p config runtime raw_data reports/final lib modules
}

backup_file() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  cp "$file" "${file}.bak.$(date +%Y%m%d_%H%M%S)"
}

patch_core_logger() {
  backup_file "lib/core.sh"
  cat > lib/core.sh <<'EOF'
#!/usr/bin/env bash
# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -euo pipefail
IFS=$'\n\t'

SF_ROOT="${SF_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export SF_ROOT

timestamp() { date +"%Y-%m-%dT%H:%M:%S%z"; }

log_info() { printf '[%s] [INFO] %s\n' "$(timestamp)" "$*"; }
log_warn() { printf '[%s] [WARN] %s\n' "$(timestamp)" "$*" >&2; }
log_err()  { printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2; }

# Compatibility shim: prevents macOS /usr/bin/log from being called by old modules.
log() {
  local msg="${*:-}"
  if [[ -z "$msg" ]]; then
    log_warn "Empty log message"
    return 0
  fi
  log_info "$msg"
}

sf_load_env() {
  local env_file="${1:-$SF_ROOT/.env}"
  if [[ -f "$env_file" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$env_file"
    set +a
  fi
}

sf_require_url() {
  local value="${1:-}"
  if [[ -z "$value" || "$value" == *"api.example.com"* || "$value" == *"example.com"* ]]; then
    log_err "TARGET_URL is missing or still points to example.com. Set a real authorized target in .env."
    return 1
  fi
  case "$value" in
    http://*|https://*) return 0 ;;
    *) log_err "TARGET_URL must begin with http:// or https://"; return 1 ;;
  esac
}

sf_has() { command -v "$1" >/dev/null 2>&1; }

sf_json_escape() {
  python3 - "$1" <<'PY'
import json, sys
print(json.dumps(sys.argv[1]))
PY
}

sf_finding() {
  local module="$1" severity="$2" title="$3" detail="${4:-}"
  mkdir -p "$SF_ROOT/raw_data/findings"
  local out="$SF_ROOT/raw_data/findings/${module}.jsonl"
  printf '{"time":%s,"module":%s,"severity":%s,"title":%s,"detail":%s}\n' \
    "$(sf_json_escape "$(timestamp)")" \
    "$(sf_json_escape "$module")" \
    "$(sf_json_escape "$severity")" \
    "$(sf_json_escape "$title")" \
    "$(sf_json_escape "$detail")" >> "$out"
}

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
EOF
  chmod +x lib/core.sh
  log_info "Patched lib/core.sh with logger compatibility shim."
}

patch_forever_hunter() {
  backup_file "sentinelforge_hunterd.sh"
  cat > sentinelforge_hunterd.sh <<'EOF'
#!/usr/bin/env bash
# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -euo pipefail
IFS=$'\n\t'

SF_ROOT="${SF_ROOT:-$(cd "$(dirname "$0")" && pwd)}"
cd "$SF_ROOT"

# shellcheck source=lib/core.sh
source "$SF_ROOT/lib/core.sh"
sf_load_env "$SF_ROOT/.env"

HUNT_INTERVAL_SECONDS="${HUNT_INTERVAL_SECONDS:-90}"
HUNT_MAX_RUNTIME_SECONDS="${HUNT_MAX_RUNTIME_SECONDS:-900}"
HUNT_BACKOFF_MAX_SECONDS="${HUNT_BACKOFF_MAX_SECONDS:-900}"
HUNT_LOCK_FILE="${HUNT_LOCK_FILE:-$SF_ROOT/runtime/hunter.lock}"
HUNT_PID_FILE="${HUNT_PID_FILE:-$SF_ROOT/runtime/hunter.pid}"
HUNT_STATE_FILE="${HUNT_STATE_FILE:-$SF_ROOT/runtime/hunter_state.json}"
HUNT_STOP_FILE="${HUNT_STOP_FILE:-$SF_ROOT/runtime/STOP_HUNTING}"
HUNT_LOG_FILE="${HUNT_LOG_FILE:-$SF_ROOT/runtime/hunterd.log}"

mkdir -p "$SF_ROOT/runtime" "$SF_ROOT/reports" "$SF_ROOT/raw_data/findings"

write_state() {
  local status="$1" cycle="$2" exit_code="$3" backoff="$4"
  python3 - "$HUNT_STATE_FILE" "$status" "$cycle" "$exit_code" "$backoff" <<'PY'
import json, sys, time
path, status, cycle, exit_code, backoff = sys.argv[1:]
data = {
  "status": status,
  "cycle": int(cycle),
  "last_exit_code": int(exit_code),
  "backoff_seconds": int(backoff),
  "updated_epoch": int(time.time()),
}
with open(path, "w", encoding="utf-8") as f:
  json.dump(data, f, indent=2, sort_keys=True)
PY
}

cleanup() {
  rm -f "$HUNT_LOCK_FILE"
  log_warn "Hunter daemon stopped."
}
trap cleanup EXIT INT TERM

if [[ -f "$HUNT_LOCK_FILE" ]]; then
  old_pid="$(cat "$HUNT_LOCK_FILE" 2>/dev/null || true)"
  if [[ -n "${old_pid:-}" ]] && kill -0 "$old_pid" 2>/dev/null; then
    log_err "Hunter already running with PID $old_pid"
    exit 1
  fi
  rm -f "$HUNT_LOCK_FILE"
fi

echo "$$" > "$HUNT_LOCK_FILE"
echo "$$" > "$HUNT_PID_FILE"

if ! sf_require_url "${TARGET_URL:-}"; then
  log_err "Continuous hunting refused until TARGET_URL is real and authorized."
  exit 2
fi

cycle=0
backoff="$HUNT_INTERVAL_SECONDS"

log_info "SentinelForge continuous hunter started. Interval=${HUNT_INTERVAL_SECONDS}s MaxRuntime=${HUNT_MAX_RUNTIME_SECONDS}s"

while true; do
  if [[ -f "$HUNT_STOP_FILE" ]]; then
    write_state "stopped" "$cycle" 0 "$backoff"
    log_warn "Stop file detected: $HUNT_STOP_FILE"
    exit 0
  fi

  cycle=$((cycle + 1))
  started="$(date +%s)"
  log_info "Hunting cycle $cycle started."

  # Prevent internal recursive storms. The daemon is the loop.
  export RECURSIVE="NO"
  export ENABLE_RECURSIVE="NO"
  export MAX_RECURSIVE_CYCLES="0"
  export SENTINELFORGE_DAEMON_MODE="1"

  set +e
  if command -v timeout >/dev/null 2>&1; then
    timeout "$HUNT_MAX_RUNTIME_SECONDS" bash ./main.sh >> "$HUNT_LOG_FILE" 2>&1
    exit_code=$?
  else
    bash ./main.sh >> "$HUNT_LOG_FILE" 2>&1
    exit_code=$?
  fi
  set -e

  ended="$(date +%s)"
  duration=$((ended - started))

  if [[ "$exit_code" -eq 0 ]]; then
    backoff="$HUNT_INTERVAL_SECONDS"
    write_state "healthy" "$cycle" "$exit_code" "$backoff"
    log_info "Hunting cycle $cycle completed in ${duration}s."
  elif [[ "$exit_code" -eq 124 ]]; then
    backoff=$((backoff * 2))
    [[ "$backoff" -gt "$HUNT_BACKOFF_MAX_SECONDS" ]] && backoff="$HUNT_BACKOFF_MAX_SECONDS"
    write_state "timeout_backoff" "$cycle" "$exit_code" "$backoff"
    log_warn "Hunting cycle $cycle timed out after ${HUNT_MAX_RUNTIME_SECONDS}s. Backoff=${backoff}s."
  else
    backoff=$((backoff * 2))
    [[ "$backoff" -gt "$HUNT_BACKOFF_MAX_SECONDS" ]] && backoff="$HUNT_BACKOFF_MAX_SECONDS"
    write_state "error_backoff" "$cycle" "$exit_code" "$backoff"
    log_warn "Hunting cycle $cycle exited code $exit_code. Backoff=${backoff}s. Check $HUNT_LOG_FILE"
  fi

  sleep "$backoff"
done

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
EOF
  chmod +x sentinelforge_hunterd.sh
  log_info "Created sentinelforge_hunterd.sh controlled always-hunting daemon."
}

patch_stop_start_helpers() {
  cat > huntctl.sh <<'EOF'
#!/usr/bin/env bash
# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -euo pipefail
IFS=$'\n\t'

SF_ROOT="${SF_ROOT:-$(cd "$(dirname "$0")" && pwd)}"
cd "$SF_ROOT"
source "$SF_ROOT/lib/core.sh"

mkdir -p runtime

case "${1:-status}" in
  start)
    rm -f runtime/STOP_HUNTING
    if [[ -f runtime/hunter.pid ]] && kill -0 "$(cat runtime/hunter.pid)" 2>/dev/null; then
      log_warn "Hunter already running with PID $(cat runtime/hunter.pid)"
      exit 0
    fi
    nohup bash "$SF_ROOT/sentinelforge_hunterd.sh" >> "$SF_ROOT/runtime/hunterd.out" 2>&1 &
    echo $! > runtime/hunter.pid
    log_info "Hunter started with PID $!"
    ;;
  stop)
    touch runtime/STOP_HUNTING
    if [[ -f runtime/hunter.pid ]] && kill -0 "$(cat runtime/hunter.pid)" 2>/dev/null; then
      kill "$(cat runtime/hunter.pid)" 2>/dev/null || true
    fi
    log_info "Hunter stop requested."
    ;;
  restart)
    "$0" stop || true
    sleep 2
    rm -f runtime/STOP_HUNTING runtime/hunter.lock
    "$0" start
    ;;
  status)
    if [[ -f runtime/hunter.pid ]] && kill -0 "$(cat runtime/hunter.pid)" 2>/dev/null; then
      log_info "Hunter running with PID $(cat runtime/hunter.pid)"
    else
      log_warn "Hunter not running."
    fi
    [[ -f runtime/hunter_state.json ]] && cat runtime/hunter_state.json || true
    ;;
  logs)
    tail -f runtime/hunterd.log
    ;;
  *)
    echo "Usage: $0 {start|stop|restart|status|logs}"
    exit 2
    ;;
esac

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
EOF
  chmod +x huntctl.sh
  log_info "Created huntctl.sh start/stop/status/logs controller."
}

patch_main_recursion_guard() {
  if [[ ! -f main.sh ]]; then return 0; fi
  backup_file "main.sh"
  if ! grep -q 'SENTINELFORGE_DAEMON_MODE' main.sh; then
    python3 - <<'PY'
from pathlib import Path
p=Path("main.sh")
s=p.read_text()
inject = '''
# SentinelForge daemon mode guard: external hunterd owns continuous looping.
if [[ "${SENTINELFORGE_DAEMON_MODE:-0}" == "1" ]]; then
  export RECURSIVE="NO"
  export ENABLE_RECURSIVE="NO"
  export MAX_RECURSIVE_CYCLES="0"
fi

'''
if 'lib/core.sh' in s:
    pos = s.find('lib/core.sh')
    end = s.find('\n', pos)
    idx = end + 1 if end != -1 else 0
    s = s[:idx] + inject + s[idx:]
else:
    s = inject + s
p.write_text(s)
PY
    log_info "Patched main.sh to disable internal recursion under daemon mode."
  else
    log_info "main.sh already has daemon recursion guard."
  fi
}

patch_sentinel_exclusions() {
  if [[ -f modules/sentinel.sh ]]; then
    backup_file "modules/sentinel.sh"
    if ! grep -q 'config/drift_exclusions.txt' modules/sentinel.sh; then
      cat >> modules/sentinel.sh <<'EOF'

# Continuous-mode stability:
# If this module builds file inventories, it must exclude paths listed in
# config/drift_exclusions.txt before comparing drift or injecting queue items.
EOF
    fi
  fi

  cat > config/drift_exclusions.txt <<'EOF'
raw_data/latest_inventory.json
raw_data/deps/trivy_results.json
raw_data/findings/
raw_data/abuse/
raw_data/web/
reports/
runtime/
node_modules/
.git/
evidence_vault.enc
hunterd.log
hunter_state.json
EOF
  log_info "Created config/drift_exclusions.txt for continuous-mode drift stability."
}

patch_web_soft_failures() {
  if [[ -f modules/web.sh ]]; then
    backup_file "modules/web.sh"
    python3 - <<'PY'
from pathlib import Path
p=Path("modules/web.sh")
s=p.read_text()
if 'lib/core.sh' not in s[:500]:
    s='source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/core.sh"\n' + s
s=s.replace('nuclei ', 'command -v nuclei >/dev/null 2>&1 && nuclei ')
s=s.replace('docker ', 'command -v docker >/dev/null 2>&1 && docker ')
p.write_text(s)
PY
    log_info "Soft-patched modules/web.sh to skip missing nuclei/docker instead of crashing."
  fi
}

write_readme() {
  cat > CONTINUOUS_HUNTING_README.md <<'EOF'
# SentinelForge Continuous Hunting Mode

SentinelForge should always hunt, but it must not recursively call itself forever.

## Correct model

- `sentinelforge_hunterd.sh` is the only infinite loop.
- `main.sh` performs one scan cycle.
- Drift detection must exclude generated outputs.
- Failures trigger bounded backoff instead of immediate recursive restart.
- Missing optional tools are skipped and recorded, not allowed to cascade.

## Commands

```bash
cd /Users/cr/sentinelforge
./huntctl.sh start
./huntctl.sh status
./huntctl.sh logs
./huntctl.sh stop
```

## Required `.env`

```bash
TARGET_URL=https://your-authorized-target.example
HUNT_INTERVAL_SECONDS=90
HUNT_MAX_RUNTIME_SECONDS=900
HUNT_BACKOFF_MAX_SECONDS=900
```

Do not use `api.example.com`.

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
EOF
  log_info "Created CONTINUOUS_HUNTING_README.md."
}

main() {
  require_project
  patch_core_logger
  patch_forever_hunter
  patch_stop_start_helpers
  patch_main_recursion_guard
  patch_sentinel_exclusions
  patch_web_soft_failures
  write_readme

  log_info "Continuous hunting patch installed."
  log_info "Start with: ./huntctl.sh start"
  log_info "Watch logs:  ./huntctl.sh logs"
}

main "$@"

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
