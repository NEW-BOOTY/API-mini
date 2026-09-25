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
