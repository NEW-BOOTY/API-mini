#!/bin/bash
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
# Title: Sovereign-Link Absolute Zero Purge
# Architect: Devin B. Royal

set -e

FINAL_DIR="Sovereign-Link"
echo "[*] Initiating Total Defragmentation into ./$FINAL_DIR..."

# 1. Create the Unified Clean Structure
mkdir -p "$FINAL_DIR"/{java,python,ui,config,logs}

# 2. Extract the Master Config (NIK)
if [ -f "./SovereignLink_Production/config/node_env.sh" ]; then
    cp "./SovereignLink_Production/config/node_env.sh" "$FINAL_DIR/config/node_env.sh"
elif [ -f "./config/node_env.sh" ]; then
    cp "./config/node_env.sh" "$FINAL_DIR/config/node_env.sh"
fi

# 3. Consolidate the Best-in-Class Source Files
# Java Engine
cp ./SovereignLink_Production/java_core/src/com/royal/crypto/Aura7Engine.java "$FINAL_DIR/java/Aura7Engine.java"
# Python Telemetry & Visualization
cp ./SovereignLink_Omni/python_agent/telemetry_server.py "$FINAL_DIR/python/telemetry.py"
cp ./SovereignLink_Omni/python_agent/entropy_visualizer.py "$FINAL_DIR/python/visualizer.py"
# JavaScript Interface (The Nexus Dashboard)
cp ./SovereignLink_Production/js_interface/index.html "$FINAL_DIR/ui/index.html"

# 4. Compile the Unified Java Core
echo "[*] Compiling Unified Java Core..."
javac -d "$FINAL_DIR/java" "$FINAL_DIR/java/Aura7Engine.java"

# 5. THE PURGE: Remove all redundant "stuff"
echo "[!] DELETING REDUNDANT DIRECTORIES..."
rm -rf SovereignLink_Core SovereignLink_Omni SovereignLink_Production config js_interface

echo "-------------------------------------------------------------------"
echo "[+] SUCCESS: SYSTEM DEFRAGMENTED."
echo "[>] Your entire project is now in: ./$FINAL_DIR"
echo "[>] Run Telemetry: cd $FINAL_DIR/python && python3 telemetry.py"
echo "-------------------------------------------------------------------"