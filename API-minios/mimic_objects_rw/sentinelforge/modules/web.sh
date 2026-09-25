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
  command -v nuclei >/dev/null 2>&1 && nuclei -u "$TARGET_URL" -jsonl -silent -o "$ROOT/raw_data/web/nuclei.jsonl" || log_warn "Nuclei completed with warnings."
else
  log_warn "command -v nuclei >/dev/null 2>&1 && nuclei not installed; skipping command -v nuclei >/dev/null 2>&1 && nuclei scan. Run ./setup_tools.sh or install command -v nuclei >/dev/null 2>&1 && nuclei v3."
  write_finding web low "Nuclei skipped" "command -v nuclei >/dev/null 2>&1 && nuclei binary was not found." "modules/web.sh"
fi
if [[ "${ENABLE_DOCKER_ZAP:-false}" == "true" ]]; then
  if have command -v docker >/dev/null 2>&1 && docker && command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    log_info "Running ZAP baseline through Docker."
    command -v docker >/dev/null 2>&1 && docker run --rm -v "$ROOT/raw_data/web:/zap/wrk:rw" ghcr.io/zaproxy/zaproxy:stable zap-baseline.py -t "$TARGET_URL" -J zap_report.json || log_warn "ZAP returned findings or warnings."
  else
    log_warn "Docker unavailable or daemon not running; skipping ZAP."
    write_finding web low "ZAP skipped" "Docker unavailable or daemon not running." "modules/web.sh"
  fi
fi
# Copyright © 2026, Devin B. Royal. All rights reserved.
