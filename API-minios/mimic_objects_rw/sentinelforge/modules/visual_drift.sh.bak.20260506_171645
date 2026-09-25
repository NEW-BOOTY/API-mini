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
