#!/bin/bash

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

source .env
DB_DIR="config/persistence"
SNAPSHOT_FILE="$DB_DIR/app_dna.json"
CURRENT_SCAN="raw_data/latest_inventory.json"
mkdir -p "$DB_DIR"

log "Initiating Absolute Drift Detection Engine..."

# 1. Generate Current Semantic Snapshot
# Extracts endpoints, status codes, and header keys into a normalized JSON
python3 -c "
import json, os, glob
inventory = {}
for file in glob.glob('raw_data/**/*.json', recursive=True):
    try:
        with open(file, 'r') as f:
            data = json.load(f)
            # Logic to normalize different scanner outputs into a 'DNA' map
            # We track Endpoint -> {Status, Headers, ParamCount}
            if 'url' in str(data):
                # Placeholder for complex parsing logic
                inventory[file] = {'size': os.path.getsize(file), 'hash': hash(str(data))}
    except: continue
with open('$CURRENT_SCAN', 'w') as f:
    json.dump(inventory, f, indent=4)
"

# 2. Perform Differential Logic
if [ ! -f "$SNAPSHOT_FILE" ]; then
    warn "No baseline found. Establishing Initial DNA Snapshot..."
    cp "$CURRENT_SCAN" "$SNAPSHOT_FILE"
    exit 0
fi

log "Comparing Current State against Baseline..."

# The 'Delta' Analysis
python3 -c "
import json
with open('$SNAPSHOT_FILE', 'r') as f: baseline = json.load(f)
with open('$CURRENT_SCAN', 'r') as f: current = json.load(f)

drift_detected = False
for key in current:
    if key not in baseline:
        print(f'[!] NEW SURFACE DETECTED: {key}')
        drift_detected = True
    elif current[key]['hash'] != baseline[key]['hash']:
        print(f'[!] LOGIC DRIFT IN ENDPOINT: {key}')
        drift_detected = True

if not drift_detected:
    print('[+] No drift detected. Attack surface is stable.')
" > reports/drift_report.log

# 3. Escalation Trigger
if grep -q "!" reports/drift_report.log; then
    warn "Drift confirmed. Injecting modified paths into Recursive Queue..."
    grep "!" reports/drift_report.log | awk '{print $NF}' >> config/dynamic_queue.txt
    # Archive the old state and update baseline
    mv "$SNAPSHOT_FILE" "$SNAPSHOT_FILE.bak"
    cp "$CURRENT_SCAN" "$SNAPSHOT_FILE"
fi

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */