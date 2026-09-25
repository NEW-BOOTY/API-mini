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

# Continuous-mode stability:
# If this module builds file inventories, it must exclude paths listed in
# config/drift_exclusions.txt before comparing drift or injecting queue items.
