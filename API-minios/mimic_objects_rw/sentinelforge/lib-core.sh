#!/bin/bash

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -e
INSTALL_DIR="$HOME/sentinelforge"
cd "$INSTALL_DIR"

# 1. Solidify the Core Library (Direct Definitions)
cat << 'EOF' > lib/core.sh
#!/bin/bash
# SentinelForge Absolute Core Utilities

# Royal Color Palette
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'
BOLD='\033[1m'

log_info() { printf "${GREEN}[$(date +%T)] [INFO]${NC} %s\n" "$1"; }
log_warn() { printf "${YELLOW}[$(date +%T)] [WARN]${NC} %s\n" "$1"; }
log_err()  { printf "${RED}[$(date +%T)] [ERROR]${NC} %s\n" "$1"; }
EOF

# 2. Re-Architect sentinel.sh for Absolute Execution
cat << 'EOF' > modules/sentinel.sh
#!/bin/bash

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

# DIRECT SOURCE INJECTION
CORE_UTILS="$HOME/sentinelforge/lib/core.sh"
if [ -f "$CORE_UTILS" ]; then
    source "$CORE_UTILS"
else
    echo "CRITICAL ERROR: Core utilities missing at $CORE_UTILS"
    exit 1
fi

# Load Environment
[ -f "$HOME/sentinelforge/.env" ] && source "$HOME/sentinelforge/.env"

DB_DIR="$HOME/sentinelforge/config/persistence"
SNAPSHOT_FILE="$DB_DIR/app_dna.json"
CURRENT_SCAN="$HOME/sentinelforge/raw_data/latest_inventory.json"
mkdir -p "$DB_DIR"

log_info "Initiating Absolute Drift Detection Engine..."

# Precise Python-based Semantic Inventory
python3 -c "
import json, os, glob, hashlib

def get_file_hash(path):
    hasher = hashlib.sha256()
    try:
        with open(path, 'rb') as f:
            for chunk in iter(lambda: f.read(4096), b''):
                hasher.update(chunk)
        return hasher.hexdigest()
    except: return None

inventory = {}
base_dir = os.path.expanduser('~/sentinelforge/raw_data')
for file_path in glob.glob(os.path.join(base_dir, '**/*.json'), recursive=True):
    h = get_file_hash(file_path)
    if h:
        inventory[file_path] = {
            'hash': h,
            'size': os.path.getsize(file_path)
        }

with open('$CURRENT_SCAN', 'w') as f:
    json.dump(inventory, f, indent=4)
"

if [ ! -f "$SNAPSHOT_FILE" ]; then
    log_warn "No baseline found. Establishing Initial DNA Snapshot..."
    cp "$CURRENT_SCAN" "$SNAPSHOT_FILE"
    exit 0
fi

log_info "Comparing Current State against Baseline..."

# Differential Logic with Real-time Escalation
python3 -c "
import json, os

snap = '$SNAPSHOT_FILE'
curr = '$CURRENT_SCAN'
queue = os.path.expanduser('~/sentinelforge/config/dynamic_queue.txt')

with open(snap, 'r') as f: baseline = json.load(f)
with open(curr, 'r') as f: current = json.load(f)

drift_detected = False
with open(queue, 'a') as q:
    for path, meta in current.items():
        if path not in baseline:
            print(f'[!] NEW ATTACK SURFACE: {path}')
            q.write(f'{path}\\n')
            drift_detected = True
        elif meta['hash'] != baseline[path]['hash']:
            print(f'[!] LOGIC DRIFT: {path}')
            q.write(f'{path}\\n')
            drift_detected = True

if not drift_detected:
    print('[+] State Integrity Verified. No Drift.')
" > "$HOME/sentinelforge/reports/drift_report.log"

# Output current findings to terminal
cat "$HOME/sentinelforge/reports/drift_report.log"

if grep -q "!" "$HOME/sentinelforge/reports/drift_report.log"; then
    log_warn "Drift confirmed. Targets injected into Recursive Queue."
    cp "$CURRENT_SCAN" "$SNAPSHOT_FILE"
fi

log_info "Drift Analysis Cycle Complete."
EOF

chmod +x lib/core.sh modules/sentinel.sh
echo "[+] Absolute Repair Applied."
./modules/sentinel.sh