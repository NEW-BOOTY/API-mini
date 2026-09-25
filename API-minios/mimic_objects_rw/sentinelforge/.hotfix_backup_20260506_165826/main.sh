#!/bin/bash
source .env

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

STATE_FILE="$HOME/.sentinelforge_state"
QUEUE_FILE="config/dynamic_queue.txt"
touch "$STATE_FILE"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[$(date +%T)]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }

# The Recursive Hunting Loop
FIRST_RUN=true
while [ -s "$QUEUE_FILE" ] || [ "$FIRST_RUN" = true ]; do
    log "Initializing Hunting Cycle (Recursive: $(! $FIRST_RUN && echo "YES" || echo "NO"))..."
    FIRST_RUN=false
    
    modules=("deps" "secrets" "web" "auth" "isolation" "abuse" "sentinel" "report" "vault")
    
    for module in "${modules[@]}"; do
        if [ -f "modules/$module.sh" ]; then
            log "Executing: $module"
            ./modules/"$module".sh
        fi
    done
    
    # Run the Bridge to see if new targets were found to re-trigger the loop
    python3 lib/bridge.py
    
    # Safety break to prevent infinite loops during testing
    if [ $(wc -l < "$QUEUE_FILE") -gt 100 ]; then
        warn "Queue limit reached. Breaking for safety."
        break
    fi
done

log "Audit Complete. Evidence Vaulted."
