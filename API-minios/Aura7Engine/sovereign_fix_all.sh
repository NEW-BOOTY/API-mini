#!/bin/bash
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
# Title: Sovereign-Link Absolute Alignment & Repair
# Architect: Devin B. Royal

set -e

PROJECT_ROOT="SovereignLink_Production"
echo "[*] Initiating Absolute Alignment for $PROJECT_ROOT..."

# 1. Structural Consolidation
# Merging Core and Omni into a single verified Production directory
mkdir -p $PROJECT_ROOT/{java_core/src/com/royal/crypto,python_agent,js_interface,config,logs}

# 2. Synchronize the Node Identity Key (NIK)
# Ensuring the hardware tether is the single source of truth 
if [ -f "./config/node_env.sh" ]; then
    cp "./config/node_env.sh" "$PROJECT_ROOT/config/node_env.sh"
    echo "[+] NIK Synchronized to Production."
else
    echo "[!] Root NIK missing. Re-generating..."
    # Universal Hardware Extraction logic
    OS_TYPE=$(uname -s)
    if [ "$OS_TYPE" == "Darwin" ]; then
        HW_ID=$(ioreg -d2 -c IOPlatformExpertDevice | awk -F\" '/IOPlatformUUID/ {print $(NF-1)}')
    else
        HW_ID=$(cat /etc/machine-id 2>/dev/null || cat /sys/class/dmi/id/product_uuid 2>/dev/null || hostname)
    fi
    NIK=$(echo -n "$HW_ID" | shasum -a 256 | awk '{print $1}')
    echo "export SOVEREIGN_NIK=$NIK" > "$PROJECT_ROOT/config/node_env.sh"
fi

# 3. Source Code Realignment
# Moving verified Aura-7 Logic into the production path 
cp SovereignLink_Omni/java_core/src/com/royal/crypto/Aura7Engine.java $PROJECT_ROOT/java_core/src/com/royal/crypto/
cp SovereignLink_Omni/python_agent/telemetry_server.py $PROJECT_ROOT/python_agent/
cp SovereignLink_Omni/js_interface/index.html $PROJECT_ROOT/js_interface/

# 4. Java Classpath Rectification
# Compiling directly within the package-aware structure
echo "[*] Compiling Aura-7 Java Core..."
cd $PROJECT_ROOT/java_core/src
javac com/royal/crypto/Aura7Engine.java
cd ../../../

# 5. Dependency Verification (Self-Healing)
# Checking for WebSocket and visualization libraries for the Python Agent 
python3 -m pip install --quiet websockets numpy matplotlib

# 6. Final Cleanup
# Optional: Uncomment the next line to remove old fragmented directories
# rm -rf SovereignLink_Core SovereignLink_Omni

echo "-------------------------------------------------------------------"
echo "[+] REPAIR COMPLETE. System is Aligned."
echo "[>] Unified Production Path: ./$PROJECT_ROOT"
echo "[>] Action: Run the Telemetry Server from $PROJECT_ROOT/python_agent/"
echo "-------------------------------------------------------------------"