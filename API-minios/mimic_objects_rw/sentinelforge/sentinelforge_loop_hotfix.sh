#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$ROOT"

backup_dir="$ROOT/.hotfix_backup_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$backup_dir"
for f in lib/core.sh main.sh modules/sentinel.sh modules/web.sh modules/vault.sh modules/abuse.sh modules/isolation.sh; do
  [[ -f "$f" ]] && mkdir -p "$backup_dir/$(dirname "$f")" && cp "$f" "$backup_dir/$f"
done

mkdir -p lib modules config/persistence raw_data/findings reports/final logs raw_data/web raw_data/abuse raw_data/isolation raw_data/deps

cat > lib/core.sh <<'CORE'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'
export SENTINELFORGE_ROOT="${SENTINELFORGE_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)}"
export SF_LOG_DIR="${SF_LOG_DIR:-$SENTINELFORGE_ROOT/logs}"
mkdir -p "$SF_LOG_DIR" "$SENTINELFORGE_ROOT/raw_data/findings" "$SENTINELFORGE_ROOT/reports/final"
RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'; NC=$'\033[0m'
_log_plain(){ local lvl="$1"; shift || true; printf '[%s] [%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$lvl" "$*" >> "$SF_LOG_DIR/sentinelforge.log"; }
log_info(){ printf "%s[%s] [INFO]%s %s\n" "$GREEN" "$(date +%T)" "$NC" "$*"; _log_plain INFO "$*"; }
log_warn(){ printf "%s[%s] [WARN]%s %s\n" "$YELLOW" "$(date +%T)" "$NC" "$*" >&2; _log_plain WARN "$*"; }
log_err(){ printf "%s[%s] [ERROR]%s %s\n" "$RED" "$(date +%T)" "$NC" "$*" >&2; _log_plain ERROR "$*"; }
# Critical macOS fix: force project scripts to use our logger, not /usr/bin/log.
log(){ log_info "$@"; }
warn(){ log_warn "$@"; }
fatal(){ log_err "$@"; exit 1; }
load_env(){
  local default_env="$SENTINELFORGE_ROOT/config/default.env" local_env="$SENTINELFORGE_ROOT/.env"
  [[ -f "$default_env" ]] && set -a && source "$default_env" && set +a
  [[ -f "$local_env" ]] && set -a && source "$local_env" && set +a
  export PATH="$PATH:$HOME/go/bin:/usr/local/go/bin:/opt/homebrew/bin:/usr/local/bin"
}
valid_url(){ [[ "${1:-}" == http://* || "${1:-}" == https://* ]]; }
validate_config(){
  load_env
  : "${TARGET_URL:=}"
  [[ -n "$TARGET_URL" ]] || fatal "TARGET_URL is missing. Set it in .env or export TARGET_URL=https://authorized-target.example"
  valid_url "$TARGET_URL" || fatal "TARGET_URL must start with http:// or https://: $TARGET_URL"
  if [[ "$TARGET_URL" == *api.example.com* || "$TARGET_URL" == *example.com* ]]; then
    fatal "TARGET_URL is still a placeholder ($TARGET_URL). Replace it with an authorized real target before scanning."
  fi
  : "${MAX_RECURSIVE_CYCLES:=1}"; : "${MAX_QUEUE_SIZE:=50}"; : "${ENABLE_DOCKER_ZAP:=false}"; : "${ENABLE_STEALTH_FUZZ:=false}"
}
have(){ command -v "$1" >/dev/null 2>&1; }
write_finding(){
  local module="$1" severity="$2" title="$3" details="$4" evidence="${5:-}"
  local dir="$SENTINELFORGE_ROOT/raw_data/findings" file; mkdir -p "$dir"; file="$dir/${module}_$(date -u +%Y%m%dT%H%M%SZ)_$RANDOM.json"
  python3 - "$file" "$module" "$severity" "$title" "$details" "$evidence" <<'PY'
import json,sys,datetime,uuid
file,module,severity,title,details,evidence=sys.argv[1:]
obj={"schema":"sentinelforge.finding.v1","id":str(uuid.uuid4()),"ts":datetime.datetime.utcnow().isoformat()+"Z","module":module,"severity":severity,"title":title,"details":details,"evidence":evidence}
open(file,"w",encoding="utf-8").write(json.dumps(obj,indent=2))
PY
}
# Copyright © 2026, Devin B. Royal. All rights reserved.
CORE

cat > main.sh <<'MAIN'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
export SENTINELFORGE_ROOT="$ROOT"
source "$ROOT/lib/core.sh"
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
MAIN

cat > modules/sentinel.sh <<'SENTINEL'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
export SENTINELFORGE_ROOT="$ROOT"
source "$ROOT/lib/core.sh"
validate_config
mkdir -p "$ROOT/config/persistence" "$ROOT/raw_data" "$ROOT/reports"
SNAPSHOT="$ROOT/config/persistence/app_dna.json"
CURRENT="$ROOT/raw_data/latest_inventory.json"
REPORT="$ROOT/reports/drift_report.log"
log_info "Initiating stable drift detection."
python3 - "$ROOT" "$CURRENT" <<'PY'
import hashlib,json,sys
from pathlib import Path
root=Path(sys.argv[1]); out=Path(sys.argv[2]); inv={}
volatile=("raw_data/latest_inventory.json","raw_data/deps/trivy_results.json","reports/drift_report.log","reports/final/evidence_vault.enc","reports/final/report.html")
for base in [root/"modules", root/"lib", root/"config"]:
    if not base.exists():
        continue
    for p in base.rglob("*"):
        if p.is_file():
            rel=str(p.relative_to(root))
            if rel in volatile or "/__pycache__/" in rel or rel.endswith((".pyc",".log",".enc")):
                continue
            data=p.read_bytes()
            inv[rel]={"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data)}
out.write_text(json.dumps(inv,indent=2),encoding="utf-8")
PY
if [[ ! -s "$SNAPSHOT" ]]; then
  cp "$CURRENT" "$SNAPSHOT"
  echo "NO_DRIFT" > "$REPORT"
  log_warn "Baseline created; no recursive queue injection."
  exit 0
fi
python3 - "$SNAPSHOT" "$CURRENT" "$REPORT" <<'PY'
import json,sys
base=json.load(open(sys.argv[1])); cur=json.load(open(sys.argv[2])); lines=[]
for k in sorted(cur):
    if k not in base: lines.append(f"NEW {k}")
    elif base[k]!=cur[k]: lines.append(f"CHANGED {k}")
for k in sorted(base):
    if k not in cur: lines.append(f"MISSING {k}")
open(sys.argv[3],"w",encoding="utf-8").write("\n".join(lines) if lines else "NO_DRIFT\n")
PY
if grep -qv '^NO_DRIFT' "$REPORT"; then
  log_warn "Stable code/config drift detected. Review $REPORT. Queue injection disabled by hotfix."
else
  log_info "No stable drift detected."
fi
cp "$CURRENT" "$SNAPSHOT"
# Copyright © 2026, Devin B. Royal. All rights reserved.
SENTINEL

python3 - <<'PY'
from pathlib import Path
for path in Path('modules').glob('*.sh'):
    text=path.read_text(errors='ignore')
    if 'source "$ROOT/lib/core.sh"' not in text and "source \"$(dirname" not in text:
        text=text.replace('set -euo pipefail', 'set -Eeuo pipefail\nROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"\nexport SENTINELFORGE_ROOT="$ROOT"\nsource "$ROOT/lib/core.sh"', 1)
    # Replace naked macOS log calls only when followed by a quote.
    text=text.replace('\nlog "', '\nlog_info "')
    text=text.replace('\n    log "', '\n    log_info "')
    path.write_text(text)
PY

# Harden web module if old brittle version is present.
cat > modules/web.sh <<'WEB'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
export SENTINELFORGE_ROOT="$ROOT"
source "$ROOT/lib/core.sh"
validate_config
mkdir -p "$ROOT/raw_data/web"
if have nuclei; then
  log_info "Running Nuclei."
  nuclei -u "$TARGET_URL" -jsonl -silent -o "$ROOT/raw_data/web/nuclei.jsonl" || log_warn "Nuclei completed with warnings."
else
  log_warn "nuclei not installed; skipping nuclei scan. Run ./setup_tools.sh or install nuclei v3."
  write_finding web low "Nuclei skipped" "nuclei binary was not found." "modules/web.sh"
fi
if [[ "${ENABLE_DOCKER_ZAP:-false}" == "true" ]]; then
  if have docker && docker info >/dev/null 2>&1; then
    log_info "Running ZAP baseline through Docker."
    docker run --rm -v "$ROOT/raw_data/web:/zap/wrk:rw" ghcr.io/zaproxy/zaproxy:stable zap-baseline.py -t "$TARGET_URL" -J zap_report.json || log_warn "ZAP returned findings or warnings."
  else
    log_warn "Docker unavailable or daemon not running; skipping ZAP."
    write_finding web low "ZAP skipped" "Docker unavailable or daemon not running." "modules/web.sh"
  fi
fi
# Copyright © 2026, Devin B. Royal. All rights reserved.
WEB

# Disable stealth fuzz unless dependencies are present.
if [[ -f modules/vault.sh ]]; then
  python3 - <<'PY'
from pathlib import Path
p=Path('modules/vault.sh')
s=p.read_text(errors='ignore')
s=s.replace('node "$ROOT/lib/stealth_fuzz.js"', 'if [[ "${ENABLE_STEALTH_FUZZ:-false}" == "true" ]] && node -e "require(\047playwright-extra\047)" >/dev/null 2>&1; then node "$ROOT/lib/stealth_fuzz.js"; else log_warn "Stealth fuzz skipped; set ENABLE_STEALTH_FUZZ=true and install Node dependencies to enable."; fi')
s=s.replace('openssl enc -aes-256-cbc -salt', 'openssl enc -aes-256-cbc -salt -pbkdf2 -iter 210000')
s=s.replace('\nlog "','\nlog_info "')
p.write_text(s)
PY
fi

# Safe defaults.
if [[ -f .env ]]; then
  perl -0777 -i -pe 's/^MAX_RECURSIVE_CYCLES=.*/MAX_RECURSIVE_CYCLES=1/m; s/^ENABLE_DOCKER_ZAP=.*/ENABLE_DOCKER_ZAP=false/m; s/^ENABLE_STEALTH_FUZZ=.*/ENABLE_STEALTH_FUZZ=false/m' .env
fi
chmod +x main.sh modules/*.sh lib/*.sh 2>/dev/null || true
: > config/dynamic_queue.txt
rm -f raw_data/latest_inventory.json reports/drift_report.log
printf 'Hotfix applied. Backup: %s\n' "$backup_dir"
printf 'Run now with: MAX_RECURSIVE_CYCLES=1 ./main.sh\n'
# Copyright © 2026, Devin B. Royal. All rights reserved.
