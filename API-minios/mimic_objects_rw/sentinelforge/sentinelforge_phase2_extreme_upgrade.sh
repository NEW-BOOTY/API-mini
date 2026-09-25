#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'

readonly SF_ROOT="${SENTINELFORGE_ROOT:-$HOME/sentinelforge}"
readonly PATCH_VERSION="phase2-extreme-upgrade-2026.05.06"

timestamp() { date +"%Y-%m-%dT%H:%M:%S%z"; }
log_info() { printf '[%s] [INFO] %s\n' "$(timestamp)" "$*"; }
log_warn() { printf '[%s] [WARN] %s\n' "$(timestamp)" "$*" >&2; }
log_err()  { printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2; }
fail() { log_err "$*"; exit 1; }

backup_file() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  cp "$file" "${file}.bak.$(date +%Y%m%d_%H%M%S)"
}

ensure_root() {
  [[ -d "$SF_ROOT" ]] || fail "SentinelForge root not found at $SF_ROOT"
  [[ -f "$SF_ROOT/main.sh" ]] || fail "main.sh not found in $SF_ROOT"
  mkdir -p "$SF_ROOT/lib" "$SF_ROOT/modules" "$SF_ROOT/config" "$SF_ROOT/runtime" \
    "$SF_ROOT/raw_data/findings" "$SF_ROOT/raw_data/ai" "$SF_ROOT/raw_data/auth" \
    "$SF_ROOT/raw_data/visual" "$SF_ROOT/reports/final" "$SF_ROOT/baselines/visual"
}

write_core() {
  backup_file "$SF_ROOT/lib/core.sh"
  cat > "$SF_ROOT/lib/core.sh" <<'EOF_CORE'
#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'

export SF_ROOT="${SENTINELFORGE_ROOT:-$HOME/sentinelforge}"
export SF_CONFIG_DIR="$SF_ROOT/config"
export SF_RUNTIME_DIR="$SF_ROOT/runtime"
export SF_RAW_DIR="$SF_ROOT/raw_data"
export SF_REPORT_DIR="$SF_ROOT/reports"
export SF_FINDINGS_DIR="$SF_RAW_DIR/findings"

timestamp() { date +"%Y-%m-%dT%H:%M:%S%z"; }
log_info() { printf '[%s] [INFO] %s\n' "$(timestamp)" "$*"; }
log_warn() { printf '[%s] [WARN] %s\n' "$(timestamp)" "$*" >&2; }
log_err()  { printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2; }

log() {
  local msg="${*:-}"
  [[ -n "$msg" ]] || return 0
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

sf_has() { command -v "$1" >/dev/null 2>&1; }

sf_json_escape() {
  python3 - "$1" <<'PY'
import json
import sys
print(json.dumps(sys.argv[1]))
PY
}

sf_require_authorized_target() {
  local target="${TARGET_URL:-}"
  if [[ -z "$target" ]]; then
    log_err "TARGET_URL is required in $SF_ROOT/.env"
    return 1
  fi
  if [[ "$target" == *"example.com"* || "$target" == *"api.example.com"* ]]; then
    log_err "Refusing placeholder target: $target"
    return 1
  fi
  case "$target" in
    http://*|https://*) ;;
    *) log_err "TARGET_URL must start with http:// or https://"; return 1 ;;
  esac
  return 0
}

sf_mkdirs() {
  mkdir -p "$SF_RUNTIME_DIR" "$SF_RAW_DIR" "$SF_REPORT_DIR" "$SF_FINDINGS_DIR"
}

sf_finding() {
  local module="$1"
  local severity="$2"
  local title="$3"
  local detail="${4:-}"
  sf_mkdirs
  local out="$SF_FINDINGS_DIR/${module}.jsonl"
  printf '{"time":%s,"module":%s,"severity":%s,"title":%s,"detail":%s}\n' \
    "$(sf_json_escape "$(timestamp)")" \
    "$(sf_json_escape "$module")" \
    "$(sf_json_escape "$severity")" \
    "$(sf_json_escape "$title")" \
    "$(sf_json_escape "$detail")" >> "$out"
}

sf_hash() {
  if sf_has shasum; then shasum -a 256 "$1" | awk '{print $1}'; else sha256sum "$1" | awk '{print $1}'; fi
}

sf_url_host() {
  python3 - "$1" <<'PY'
from urllib.parse import urlparse
import sys
print(urlparse(sys.argv[1]).netloc)
PY
}

sf_count_recent_drift() {
  local drift_file="$SF_RAW_DIR/drift_burst_count.txt"
  if [[ -f "$drift_file" ]]; then
    awk 'NF {print int($1); exit}' "$drift_file"
    return 0
  fi
  if [[ -f "$SF_REPORT_DIR/drift_report.log" ]]; then
    grep -Ec 'DRIFT|LOGIC DRIFT|VISUAL DRIFT|SEMANTIC DRIFT' "$SF_REPORT_DIR/drift_report.log" || true
    return 0
  fi
  echo 0
}

sf_tool_status_json() {
  local output="$SF_RAW_DIR/tool_status.json"
  python3 - "$output" <<'PY'
import json
import shutil
import sys
tools = ["bash", "python3", "curl", "jq", "node", "npm", "ollama", "nuclei", "docker"]
data = {tool: bool(shutil.which(tool)) for tool in tools}
with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
PY
}

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
EOF_CORE
  chmod 0755 "$SF_ROOT/lib/core.sh"
}

write_parallel_manager() {
  backup_file "$SF_ROOT/lib/parallel_manager.sh"
  cat > "$SF_ROOT/lib/parallel_manager.sh" <<'EOF_PAR'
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
EOF_PAR
  chmod 0755 "$SF_ROOT/lib/parallel_manager.sh"
}

write_hunter_daemon() {
  backup_file "$SF_ROOT/sentinelforge_hunterd.sh"
  cat > "$SF_ROOT/sentinelforge_hunterd.sh" <<'EOF_HUNTER'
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
EOF_HUNTER
  chmod 0755 "$SF_ROOT/sentinelforge_hunterd.sh"
}

write_huntctl() {
  backup_file "$SF_ROOT/huntctl.sh"
  cat > "$SF_ROOT/huntctl.sh" <<'EOF_CTL'
#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
mkdir -p "$HOME/sentinelforge/runtime"

case "${1:-status}" in
  start)
    rm -f "$HOME/sentinelforge/runtime/STOP_HUNTING"
    if [[ -f "$HOME/sentinelforge/runtime/hunter.pid" ]] && kill -0 "$(cat "$HOME/sentinelforge/runtime/hunter.pid")" 2>/dev/null; then
      log_warn "Hunter already running with PID $(cat "$HOME/sentinelforge/runtime/hunter.pid")"
      exit 0
    fi
    nohup bash "$HOME/sentinelforge/sentinelforge_hunterd.sh" >> "$HOME/sentinelforge/runtime/hunterd.out" 2>&1 &
    echo "$!" > "$HOME/sentinelforge/runtime/hunter.pid"
    log_info "Hunter started with PID $!"
    ;;
  stop)
    touch "$HOME/sentinelforge/runtime/STOP_HUNTING"
    if [[ -f "$HOME/sentinelforge/runtime/hunter.pid" ]] && kill -0 "$(cat "$HOME/sentinelforge/runtime/hunter.pid")" 2>/dev/null; then
      kill "$(cat "$HOME/sentinelforge/runtime/hunter.pid")" 2>/dev/null || true
    fi
    rm -f "$HOME/sentinelforge/runtime/hunter.lock"
    log_info "Hunter stop requested."
    ;;
  restart)
    "$0" stop || true
    sleep 2
    rm -f "$HOME/sentinelforge/runtime/STOP_HUNTING" "$HOME/sentinelforge/runtime/hunter.lock"
    "$0" start
    ;;
  status)
    if [[ -f "$HOME/sentinelforge/runtime/hunter.pid" ]] && kill -0 "$(cat "$HOME/sentinelforge/runtime/hunter.pid")" 2>/dev/null; then
      log_info "Hunter running with PID $(cat "$HOME/sentinelforge/runtime/hunter.pid")"
    else
      log_warn "Hunter not running."
    fi
    [[ -f "$HOME/sentinelforge/runtime/hunter_state.json" ]] && cat "$HOME/sentinelforge/runtime/hunter_state.json" || true
    ;;
  logs)
    touch "$HOME/sentinelforge/runtime/hunterd.log"
    tail -f "$HOME/sentinelforge/runtime/hunterd.log"
    ;;
  *)
    echo "Usage: $0 {start|stop|restart|status|logs}"
    exit 2
    ;;
esac

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
EOF_CTL
  chmod 0755 "$SF_ROOT/huntctl.sh"
}

write_ai_redline() {
  backup_file "$SF_ROOT/modules/ai_redline.sh"
  cat > "$SF_ROOT/modules/ai_redline.sh" <<'EOF_AI'
#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
sf_load_env "$HOME/sentinelforge/.env"
sf_mkdirs

AI_MODEL="${OLLAMA_MODEL:-llama3.1:8b}"
AI_OUT="$HOME/sentinelforge/raw_data/ai/hypotheses.json"
AI_QUEUE="$HOME/sentinelforge/config/dynamic_queue.txt"
AI_INPUT="$HOME/sentinelforge/raw_data/ai/redline_input.json"

python3 - "$AI_INPUT" <<'PY'
import glob, json, os, sys
root = os.path.expanduser("~/sentinelforge")
records = []
for path in glob.glob(os.path.join(root, "raw_data", "findings", "*.jsonl")):
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                records.append(json.loads(line))
            except json.JSONDecodeError:
                records.append({"raw": line, "source": path})
records = records[-200:]
with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump({"findings": records}, f, indent=2, sort_keys=True)
PY

if ! command -v ollama >/dev/null 2>&1; then
  log_warn "Ollama not installed; generating deterministic non-LLM hypotheses."
  python3 - "$AI_INPUT" "$AI_OUT" "$AI_QUEUE" <<'PY'
import json, re, sys
inp, outp, queue = sys.argv[1:]
with open(inp, "r", encoding="utf-8") as f:
    data = json.load(f)
hypotheses, seen = [], set()
for item in data.get("findings", []):
    blob = json.dumps(item)
    for path in sorted(set(re.findall(r"/[A-Za-z0-9_./{}:-]+", blob))):
        candidates = []
        if "/user" in path and "/admin" not in path:
            candidates.append(path.replace("/user", "/admin/user"))
        if "/v1/" in path:
            candidates.append(path.replace("/v1/", "/v2/"))
        for c in candidates:
            if c not in seen:
                seen.add(c)
                hypotheses.append({"type": "endpoint_mutation", "candidate": c, "confidence": 0.55, "source": "deterministic_redline"})
with open(queue, "a", encoding="utf-8") as q:
    for h in hypotheses:
        q.write("AI_HYPOTHESIS " + json.dumps(h, sort_keys=True) + "\n")
with open(outp, "w", encoding="utf-8") as f:
    json.dump({"hypotheses": hypotheses}, f, indent=2, sort_keys=True)
PY
  sf_finding "ai_redline" "low" "deterministic hypotheses generated" "$AI_OUT"
  exit 0
fi

PROMPT_FILE="$HOME/sentinelforge/raw_data/ai/redline_prompt.txt"
cat > "$PROMPT_FILE" <<'PROMPT'
You are SentinelForge AI-Redline operating only on authorized security telemetry.
Read the JSON findings and generate safe, testable hypotheses as JSON only.
Each hypothesis must have: type, candidate, reason, and confidence from 0 to 1.
Do not generate destructive payloads. Do not generate credential theft actions. Focus on authorized endpoint mutation, access-control verification, exposed debug route checks, and regression checks.
PROMPT

set +e
ollama run "$AI_MODEL" "$(cat "$PROMPT_FILE"; printf '\n\nFINDINGS:\n'; cat "$AI_INPUT")" > "$HOME/sentinelforge/raw_data/ai/ollama_raw.txt" 2>"$HOME/sentinelforge/raw_data/ai/ollama_err.log"
code=$?
set -e
if [[ "$code" -ne 0 ]]; then
  log_warn "Ollama returned code $code; see raw_data/ai/ollama_err.log"
  sf_finding "ai_redline" "medium" "ollama hypothesis generation failed" "exit=$code"
  exit 0
fi

python3 - "$HOME/sentinelforge/raw_data/ai/ollama_raw.txt" "$AI_OUT" "$AI_QUEUE" <<'PY'
import json, re, sys
raw_path, out_path, queue_path = sys.argv[1:]
raw = open(raw_path, "r", encoding="utf-8", errors="replace").read()
match = re.search(r"(\{.*\}|\[.*\])", raw, re.S)
hypotheses = []
if match:
    try:
        parsed = json.loads(match.group(1))
        hypotheses = parsed.get("hypotheses", []) if isinstance(parsed, dict) else parsed
    except Exception:
        hypotheses = []
clean = []
for h in hypotheses:
    if isinstance(h, dict) and str(h.get("candidate", "")).strip():
        clean.append({"type": str(h.get("type", "ai_hypothesis")), "candidate": str(h.get("candidate"))[:500], "reason": str(h.get("reason", ""))[:1000], "confidence": float(h.get("confidence", 0.5) or 0.5)})
with open(out_path, "w", encoding="utf-8") as f:
    json.dump({"hypotheses": clean}, f, indent=2, sort_keys=True)
with open(queue_path, "a", encoding="utf-8") as q:
    for h in clean:
        q.write("AI_HYPOTHESIS " + json.dumps(h, sort_keys=True) + "\n")
PY
sf_finding "ai_redline" "low" "ai hypotheses generated" "$AI_OUT"

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
EOF_AI
  chmod 0755 "$SF_ROOT/modules/ai_redline.sh"
}

write_auth_forge() {
  backup_file "$SF_ROOT/modules/auth_forge.sh"
  cat > "$SF_ROOT/modules/auth_forge.sh" <<'EOF_AUTH'
#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
sf_load_env "$HOME/sentinelforge/.env"
sf_mkdirs
sf_require_authorized_target

AUTH_OUT="$HOME/sentinelforge/raw_data/auth/auth_forge_results.json"
TOKEN_INPUT="$HOME/sentinelforge/config/tokens.txt"
ENDPOINT_INPUT="$HOME/sentinelforge/config/auth_endpoints.txt"
touch "$TOKEN_INPUT" "$ENDPOINT_INPUT"

python3 - "$TOKEN_INPUT" "$ENDPOINT_INPUT" "$AUTH_OUT" <<'PY'
import base64, hashlib, hmac, json, os, sys, time, urllib.error, urllib.request
from urllib.parse import urljoin

token_file, endpoint_file, out_file = sys.argv[1:]
target_url = os.environ.get("TARGET_URL", "").rstrip("/")
timeout = int(os.environ.get("AUTH_FORGE_TIMEOUT", "8"))
max_tests = int(os.environ.get("AUTH_FORGE_MAX_TESTS", "50"))

def b64u_decode(value):
    return base64.urlsafe_b64decode((value + ("=" * (-len(value) % 4))).encode())

def b64u_encode(raw):
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")

def decode_jwt(token):
    parts = token.split(".")
    if len(parts) != 3:
        raise ValueError("not a compact JWT")
    return json.loads(b64u_decode(parts[0])), json.loads(b64u_decode(parts[1])), parts

def unsigned_none_variant(header, payload):
    h = dict(header); h["alg"] = "none"
    return b64u_encode(json.dumps(h, separators=(",", ":")).encode()) + "." + b64u_encode(json.dumps(payload, separators=(",", ":")).encode()) + "."

def kid_variants(header, payload):
    out = []
    for kid in ["../../../../dev/null", "../../../../etc/passwd", "/dev/null", "file:///dev/null"]:
        h = dict(header); h["kid"] = kid; h.setdefault("alg", header.get("alg", "HS256"))
        out.append((kid, b64u_encode(json.dumps(h, separators=(",", ":")).encode()) + "." + b64u_encode(json.dumps(payload, separators=(",", ":")).encode()) + "."))
    return out

def hs256_confusion_variant(header, payload):
    material = os.environ.get("AUTH_FORGE_PUBLIC_KEY_MATERIAL", "")
    if not material:
        return None
    h = dict(header); h["alg"] = "HS256"
    signing_input = b64u_encode(json.dumps(h, separators=(",", ":")).encode()) + "." + b64u_encode(json.dumps(payload, separators=(",", ":")).encode())
    return signing_input + "." + b64u_encode(hmac.new(material.encode(), signing_input.encode(), hashlib.sha256).digest())

def probe(endpoint, token):
    url = endpoint if endpoint.startswith("http") else urljoin(target_url + "/", endpoint.lstrip("/"))
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}", "User-Agent": "SentinelForge-Authorized-Audit"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            body = resp.read(512).decode("utf-8", errors="replace")
            return {"url": url, "status": resp.status, "length": len(body), "body_sample": body[:200]}
    except urllib.error.HTTPError as exc:
        body = exc.read(512).decode("utf-8", errors="replace")
        return {"url": url, "status": exc.code, "length": len(body), "body_sample": body[:200]}
    except Exception as exc:
        return {"url": url, "error": type(exc).__name__, "detail": str(exc)[:300]}

tokens = [l.strip() for l in open(token_file, encoding="utf-8", errors="replace") if l.strip() and not l.startswith("#")]
endpoints = [l.strip() for l in open(endpoint_file, encoding="utf-8", errors="replace") if l.strip() and not l.startswith("#")] or ["/"]
results, count = [], 0
for token in tokens:
    try:
        header, payload, _ = decode_jwt(token)
    except Exception as exc:
        results.append({"type": "parse_error", "detail": str(exc)})
        continue
    variants = [{"attack_class": "jwt_none_alg_acceptance_check", "token": unsigned_none_variant(header, payload)}]
    for kid, vt in kid_variants(header, payload):
        variants.append({"attack_class": "jwt_kid_path_handling_check", "kid": kid, "token": vt})
    hs = hs256_confusion_variant(header, payload)
    if hs:
        variants.append({"attack_class": "jwt_rs256_hs256_confusion_check", "token": hs})
    for endpoint in endpoints:
        for variant in variants:
            if count >= max_tests:
                break
            p = probe(endpoint, variant["token"])
            redacted = dict(variant)
            redacted["token_sha256"] = hashlib.sha256(variant["token"].encode()).hexdigest()
            redacted.pop("token", None)
            results.append({"time": int(time.time()), "endpoint": endpoint, "variant": redacted, "probe": p})
            count += 1
with open(out_file, "w", encoding="utf-8") as f:
    json.dump({"results": results, "count": len(results)}, f, indent=2, sort_keys=True)
PY

risk_count="$(python3 - "$AUTH_OUT" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
print(sum(1 for item in data.get("results", []) if isinstance(item.get("probe", {}).get("status"), int) and item["probe"]["status"] < 400))
PY
)"
if [[ "$risk_count" -gt 0 ]]; then
  sf_finding "auth_forge" "high" "possible JWT/OAuth protocol weakness" "$risk_count altered-token probes returned non-error responses"
else
  sf_finding "auth_forge" "low" "auth protocol stress completed" "$AUTH_OUT"
fi

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
EOF_AUTH
  chmod 0755 "$SF_ROOT/modules/auth_forge.sh"
}

write_visual_drift() {
  backup_file "$SF_ROOT/modules/visual_drift.sh"
  cat > "$SF_ROOT/modules/visual_drift.sh" <<'EOF_VIS'
#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="$HOME/sentinelforge"
source "$HOME/sentinelforge/lib/core.sh"
sf_load_env "$HOME/sentinelforge/.env"
sf_mkdirs
sf_require_authorized_target

VISUAL_DIR="$HOME/sentinelforge/raw_data/visual"
BASELINE_DIR="$HOME/sentinelforge/baselines/visual"
mkdir -p "$VISUAL_DIR" "$BASELINE_DIR"
TARGET_HOST="$(sf_url_host "$TARGET_URL" | tr '/:' '__')"
BASELINE="$BASELINE_DIR/${TARGET_HOST}_baseline.png"
CURRENT="$VISUAL_DIR/${TARGET_HOST}_current_$(date +%Y%m%d_%H%M%S).png"
DIFF_JSON="$VISUAL_DIR/${TARGET_HOST}_visual_diff.json"

if ! command -v node >/dev/null 2>&1; then
  log_warn "Node not installed; visual drift skipped."
  sf_finding "visual_drift" "low" "visual drift skipped" "node missing"
  exit 0
fi

if [[ ! -d "$HOME/sentinelforge/node_modules/playwright" ]]; then
  log_warn "Playwright package missing. Installing local dependency set under SentinelForge."
  cd "$HOME/sentinelforge"
  if [[ ! -f "$HOME/sentinelforge/package.json" ]]; then
    cat > "$HOME/sentinelforge/package.json" <<'JSON'
{"name":"sentinelforge-runtime","private":true,"version":"2.0.0","dependencies":{"playwright":"^1.51.0","pngjs":"^7.0.0","pixelmatch":"^5.3.0"}}
JSON
  fi
  npm install --silent || {
    log_warn "npm install failed; visual drift skipped."
    sf_finding "visual_drift" "medium" "visual dependencies install failed" "npm install failed"
    exit 0
  }
fi

cat > "$HOME/sentinelforge/runtime/visual_drift_runner.js" <<'NODE'
/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
const fs = require("fs");
const { chromium } = require("playwright");
const { PNG } = require("pngjs");
const pixelmatch = require("pixelmatch");
const target = process.env.TARGET_URL;
const baseline = process.env.SF_VISUAL_BASELINE;
const current = process.env.SF_VISUAL_CURRENT;
const diffJson = process.env.SF_VISUAL_DIFF_JSON;
async function screenshot() {
  const browser = await chromium.launch({ headless: true });
  try {
    const page = await browser.newPage({ viewport: { width: 1440, height: 1100 }, userAgent: "SentinelForge-Authorized-Visual-Drift" });
    await page.goto(target, { waitUntil: "networkidle", timeout: 45000 });
    await page.screenshot({ path: current, fullPage: true });
  } finally {
    await browser.close();
  }
}
function compare() {
  if (!fs.existsSync(baseline)) {
    fs.copyFileSync(current, baseline);
    fs.writeFileSync(diffJson, JSON.stringify({ status: "baseline_created", changedPixels: 0, ratio: 0 }, null, 2));
    return;
  }
  const img1 = PNG.sync.read(fs.readFileSync(baseline));
  const img2 = PNG.sync.read(fs.readFileSync(current));
  const width = Math.min(img1.width, img2.width);
  const height = Math.min(img1.height, img2.height);
  function crop(img) {
    const out = new PNG({ width, height });
    PNG.bitblt(img, out, 0, 0, width, height, 0, 0);
    return out;
  }
  const a = crop(img1);
  const b = crop(img2);
  const diff = new PNG({ width, height });
  const changed = pixelmatch(a.data, b.data, diff.data, width, height, { threshold: 0.12 });
  const ratio = changed / (width * height);
  const diffPath = current.replace(".png", "_diff.png");
  fs.writeFileSync(diffPath, PNG.sync.write(diff));
  fs.writeFileSync(diffJson, JSON.stringify({ status: ratio > 0.03 ? "visual_drift" : "stable", changedPixels: changed, ratio, baseline, current, diff: diffPath }, null, 2));
}
screenshot().then(compare).catch((err) => {
  fs.writeFileSync(diffJson, JSON.stringify({ status: "error", error: err.name, detail: String(err.message || err) }, null, 2));
  process.exitCode = 1;
});
/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
NODE

export SF_VISUAL_BASELINE="$BASELINE"
export SF_VISUAL_CURRENT="$CURRENT"
export SF_VISUAL_DIFF_JSON="$DIFF_JSON"
set +e
node "$HOME/sentinelforge/runtime/visual_drift_runner.js"
code=$?
set -e
if [[ "$code" -ne 0 ]]; then
  sf_finding "visual_drift" "medium" "visual drift runner failed" "$DIFF_JSON"
  exit 0
fi
status="$(python3 - "$DIFF_JSON" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8")).get("status", "unknown"))
PY
)"
if [[ "$status" == "visual_drift" ]]; then
  sf_finding "visual_drift" "high" "visual drift detected" "$DIFF_JSON"
else
  sf_finding "visual_drift" "low" "visual drift stable" "$DIFF_JSON"
fi

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
EOF_VIS
  chmod 0755 "$SF_ROOT/modules/visual_drift.sh"
}

write_phase2_escalation() {
  backup_file "$SF_ROOT/modules/phase2_escalation.sh"
  cat > "$SF_ROOT/modules/phase2_escalation.sh" <<'EOF_ESC'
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
EOF_ESC
  chmod 0755 "$SF_ROOT/modules/phase2_escalation.sh"
}

patch_main() {
  backup_file "$SF_ROOT/main.sh"
  if ! grep -q 'SENTINELFORGE_DAEMON_MODE' "$SF_ROOT/main.sh"; then
    python3 - "$SF_ROOT/main.sh" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8", errors="replace")
guard = """
# SentinelForge Phase II daemon guard.
# The external hunter daemon owns infinite hunting. main.sh executes one bounded cycle in daemon mode.
if [[ "${SENTINELFORGE_DAEMON_MODE:-0}" == "1" ]]; then
  export RECURSIVE="NO"
  export ENABLE_RECURSIVE="NO"
  export MAX_RECURSIVE_CYCLES="0"
fi

"""
if "lib/core.sh" in s:
    pos = s.find("lib/core.sh")
    end = s.find("\n", pos)
    idx = end + 1 if end >= 0 else 0
    s = s[:idx] + guard + s[idx:]
else:
    s = guard + s
p.write_text(s, encoding="utf-8")
PY
  fi
  if ! grep -q 'phase2_escalation.sh' "$SF_ROOT/main.sh"; then
    cat >> "$SF_ROOT/main.sh" <<'EOF_MAIN'

# SentinelForge Phase II escalation hook.
if [[ -x "$HOME/sentinelforge/modules/phase2_escalation.sh" ]]; then
  bash "$HOME/sentinelforge/modules/phase2_escalation.sh" || true
fi
EOF_MAIN
    chmod +x "$SF_ROOT/main.sh"
  fi
}

write_config() {
  [[ -f "$SF_ROOT/config/dynamic_queue.txt" ]] || : > "$SF_ROOT/config/dynamic_queue.txt"
  [[ -f "$SF_ROOT/config/tokens.txt" ]] || cat > "$SF_ROOT/config/tokens.txt" <<'EOF_TOKENS'
# Authorized JWT/OAuth tokens for protocol stress verification.
# Add one token per line. Never commit real production secrets.
EOF_TOKENS
  [[ -f "$SF_ROOT/config/auth_endpoints.txt" ]] || cat > "$SF_ROOT/config/auth_endpoints.txt" <<'EOF_ENDPOINTS'
/
EOF_ENDPOINTS
  cat > "$SF_ROOT/config/drift_exclusions.txt" <<'EOF_EXCL'
$HOME/sentinelforge/raw_data/latest_inventory.json
$HOME/sentinelforge/raw_data/deps/trivy_results.json
$HOME/sentinelforge/raw_data/findings/
$HOME/sentinelforge/raw_data/ai/
$HOME/sentinelforge/raw_data/auth/
$HOME/sentinelforge/raw_data/visual/
$HOME/sentinelforge/reports/
$HOME/sentinelforge/runtime/
$HOME/sentinelforge/node_modules/
$HOME/sentinelforge/.git/
evidence_vault.enc
hunterd.log
hunter_state.json
EOF_EXCL
}

write_selftest() {
  backup_file "$SF_ROOT/phase2_selftest.sh"
  cat > "$SF_ROOT/phase2_selftest.sh" <<'EOF_TEST'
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
EOF_TEST
  chmod 0755 "$SF_ROOT/phase2_selftest.sh"
}

write_readme() {
  backup_file "$SF_ROOT/PHASE_II_EXTREME_UPGRADE_README.md"
  cat > "$SF_ROOT/PHASE_II_EXTREME_UPGRADE_README.md" <<'EOF_README'
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

# SentinelForge Phase II Extreme Upgrade

SentinelForge now runs as an always-hunting autonomous daemon with bounded cycles, drift-burst escalation, semaphore-controlled parallel execution, AI hypothesis generation, JWT/OAuth protocol stress verification, and visual drift detection.

## Commands

```bash
cd $HOME/sentinelforge
./phase2_selftest.sh
./huntctl.sh start
./huntctl.sh status
./huntctl.sh logs
./huntctl.sh stop
```

## Required `.env`

```bash
TARGET_URL=https://your-authorized-target
HUNT_INTERVAL_SECONDS=120
HUNT_MAX_RUNTIME_SECONDS=1200
HUNT_BACKOFF_MAX_SECONDS=900
DRIFT_BURST_THRESHOLD=50
SF_PARALLEL_MAX=4
OLLAMA_MODEL=llama3.1:8b
AUTH_FORGE_TIMEOUT=8
AUTH_FORGE_MAX_TESTS=50
```

## Auth Forge inputs

- `$HOME/sentinelforge/config/tokens.txt`
- `$HOME/sentinelforge/config/auth_endpoints.txt`

Only place tokens and endpoints for systems you own or are explicitly authorized to test.

## Operational model

Correct loop:

```text
hunter daemon -> one bounded main.sh cycle -> Phase II enrichment/escalation -> cooldown/backoff -> next cycle
```

Incorrect loop:

```text
main.sh -> sentinel -> vault -> main.sh -> sentinel -> vault -> recursion storm
```

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
EOF_README
}

main() {
  ensure_root
  write_core
  write_parallel_manager
  write_hunter_daemon
  write_huntctl
  write_ai_redline
  write_auth_forge
  write_visual_drift
  write_phase2_escalation
  patch_main
  write_config
  write_selftest
  write_readme
  log_info "SentinelForge Phase II Extreme Upgrade installed at $SF_ROOT"
  log_info "Run: cd $SF_ROOT && ./phase2_selftest.sh"
  log_info "Start hunting: cd $SF_ROOT && ./huntctl.sh start"
}

main "$@"

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
