#!/bin/bash
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
# Title: Universal Hardware-Tethered Identity Generator
# Architect: Devin B. Royal

echo "[*] Extracting Hardware Fingerprint..."

OS_TYPE=$(uname -s)
HW_ID=""

if [ "$OS_TYPE" == "Darwin" ]; then
    # macOS: Extracting Hardware UUID via ioreg
    HW_ID=$(ioreg -d2 -c IOPlatformExpertDevice | awk -F\" '/IOPlatformUUID/ {print $(NF-1)}')
elif [ "$OS_TYPE" == "Linux" ]; then
    # Linux: Extracting Machine ID or Product UUID
    if [ -f /etc/machine-id ]; then
        HW_ID=$(cat /etc/machine-id)
    else
        HW_ID=$(cat /sys/class/dmi/id/product_uuid)
    fi
else
    # Fallback: MAC Address of primary interface
    HW_ID=$(ifconfig | grep -oE '([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}' | head -n 1)
fi

if [ -z "$HW_ID" ]; then
    echo "[-] Error: Unable to extract hardware identity."
    exit 1
fi

# Generate the Tethered Node Identity Key (NIK)
NODE_NIK=$(echo -n "$HW_ID" | shasum -a 256 | awk '{print $1}')

echo "[+] Hardware Identity Verified."
echo "[+] Node Identity Key (NIK): $NODE_NIK"

# Inject into the Sovereign-Link environment
mkdir -p ./config
echo "export SOVEREIGN_NODE_ID=$NODE_NIK" > ./config/node_env.sh
chmod 600 ./config/node_env.sh

echo "[*] NIK persistent in ./config/node_env.sh"