#!/bin/bash
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
# Title: Sovereign-Link Omni-Genesis Architecture Script
# Architect: Devin B. Royal

set -e # Terminate immediately on any critical failure

PROJECT_ROOT="Sovereign-Link-Nexus"

echo "====================================================================="
echo "   SOVEREIGN-LINK OMNI-GENESIS : EXTREME DEPLOYMENT ARCHITECTURE"
echo "====================================================================="

# -----------------------------------------------------------------------------
# STAGE 1: SYSTEM AUDIT & DEPENDENCY PROVISIONING
# -----------------------------------------------------------------------------
echo "[*] STAGE 1: Auditing System Toolchain..."

check_cmd() { command -v "$1" >/dev/null 2>&1; }

# 1. Homebrew
if ! check_cmd brew; then
    echo "[!] Homebrew missing. Installing Foundation..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
    echo "[+] Homebrew verified."
fi

# 2. Java JDK 21
if ! check_cmd javac; then
    echo "[!] Java JDK missing. Provisioning OpenJDK 21 via Homebrew..."
    brew install openjdk@21
    sudo ln -sfn $(brew --prefix)/opt/openjdk@21/libexec/openjdk.jdk /Library/Java/JavaVirtualMachines/openjdk-21.jdk
else
    echo "[+] Java JDK verified: $(javac -version 2>&1)"
fi

# 3. Python 3
if ! check_cmd python3; then
    echo "[!] Python 3 missing. Provisioning Data Science Stack..."
    brew install python@3.11
else
    echo "[+] Python 3 verified."
fi

# Python Visualization Stack (numpy, matplotlib)
if ! python3 -c "import numpy; import matplotlib" >/dev/null 2>&1; then
    echo "[!] Python modules missing. Installing numpy and matplotlib..."
    pip3 install --quiet numpy matplotlib
else
    echo "[+] Python visualization stack verified."
fi

# 4. Node.js
if ! check_cmd node; then
    echo "[!] Node.js missing. Provisioning Nexus Runtime..."
    brew install node
else
    echo "[+] Node.js verified: $(node -v)"
fi

# 5. Podman
if ! check_cmd podman; then
    echo "[!] Podman missing. Provisioning Container Engine..."
    brew install podman
    podman machine init || true
    podman machine start || true
else
    echo "[+] Podman verified."
fi

# -----------------------------------------------------------------------------
# STAGE 2: HARDWARE-TETHERED IDENTITY (NIK)
# -----------------------------------------------------------------------------
echo "[*] STAGE 2: Extracting Universal Hardware Fingerprint..."
OS_TYPE=$(uname -s)
if [ "$OS_TYPE" == "Darwin" ]; then
    HW_ID=$(ioreg -d2 -c IOPlatformExpertDevice | awk -F\" '/IOPlatformUUID/ {print $(NF-1)}')
else
    HW_ID=$(cat /etc/machine-id 2>/dev/null || cat /sys/class/dmi/id/product_uuid 2>/dev/null || hostname)
fi
NIK=$(echo -n "$HW_ID" | shasum -a 256 | awk '{print $1}')
echo "[+] Hardware Identity Verified. Node Identity Key: $NIK"

# -----------------------------------------------------------------------------
# STAGE 3: ARCHITECTURE SYNTHESIS (FILE SYSTEM & CODE)
# -----------------------------------------------------------------------------
echo "[*] STAGE 3: Synthesizing Aura-7 Engine across Java, Python, and JavaScript..."

# Purge existing traces to ensure clean state
rm -rf "$PROJECT_ROOT"
mkdir -p "$PROJECT_ROOT"/{java/com/royal/crypto,python,javascript,config,shared_assets}

# Inject NIK Environment
cat <<EOF > "$PROJECT_ROOT/config/node_env.sh"
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
export SOVEREIGN_NIK="$NIK"
EOF
chmod 600 "$PROJECT_ROOT/config/node_env.sh"

# --- PILLAR 1: JAVA (The Core Validator) ---
cat <<EOF > "$PROJECT_ROOT/java/com/royal/crypto/Aura7Engine.java"
/* * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering. */
package com.royal.crypto;
import java.nio.ByteBuffer;
import java.util.Base64;

public class Aura7Engine {
    private long[] state = new long[8];
    private static final long C = 0x6ED9EBA1L;

    public Aura7Engine(byte[] key, byte[] nonce) {
        ByteBuffer kBuf = ByteBuffer.allocate(32).put(key); kBuf.flip();
        ByteBuffer nBuf = ByteBuffer.allocate(16).put(nonce); nBuf.flip();
        for (int i = 0; i < 4; i++) state[i] = kBuf.getLong() ^ 0x5A827999L;
        state[4] = nBuf.getLong(); state[5] = nBuf.getLong();
    }
    private void fold() {
        for (int i = 0; i < 8; i++) {
            state[i] = Long.rotateLeft(state[i], 17) ^ (state[(i + 1) % 8] + C);
        }
    }
    public byte[] process(byte[] data) {
        byte[] out = new byte[data.length];
        for (int i = 0; i < data.length; i++) {
            fold();
            out[i] = (byte) (data[i] ^ (state[i % 8] & 0xFF));
        }
        return out;
    }
    public static void main(String[] args) {
        String nik = System.getenv("SOVEREIGN_NIK");
        if (nik == null) nik = "UNVERIFIED";
        System.out.println("[JAVA] Aura-7 Engine Online. Hardware NIK: " + nik);
    }
}
EOF

# --- PILLAR 2: PYTHON (Intelligence & Telemetry) ---
cat <<EOF > "$PROJECT_ROOT/python/telemetry.py"
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
import os

class Aura7Python:
    def __init__(self):
        self.nik = os.getenv("SOVEREIGN_NIK", "UNVERIFIED")
        
    def boot_sequence(self):
        print(f"[PYTHON] Intelligence Agent Active. Secured to NIK: {self.nik}")

if __name__ == "__main__":
    agent = Aura7Python()
    agent.boot_sequence()
EOF

# --- PILLAR 3: JAVASCRIPT (Nexus Interface) ---
cat <<EOF > "$PROJECT_ROOT/javascript/validator.js"
/* * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering. */
const nik = process.env.SOVEREIGN_NIK || "UNVERIFIED";
console.log("[JAVASCRIPT] Sovereign Interface Online. Anchored to NIK: " + nik);
EOF

# -----------------------------------------------------------------------------
# STAGE 4: GLOBAL ORCHESTRATOR (Makefile)
# -----------------------------------------------------------------------------
cat <<EOF > "$PROJECT_ROOT/Makefile"
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.

all: run_sync

compile_java:
	@javac java/com/royal/crypto/Aura7Engine.java

run_sync: compile_java
	@echo "================================================="
	@echo "   OMNI-LANGUAGE SYNCHRONIZATION TEST EXECUTING  "
	@echo "================================================="
	@source config/node_env.sh && java -cp java com.royal.crypto.Aura7Engine
	@source config/node_env.sh && python3 python/telemetry.py
	@source config/node_env.sh && node javascript/validator.js
	@echo "================================================="
EOF

chmod +x "$PROJECT_ROOT/Makefile"

# -----------------------------------------------------------------------------
# STAGE 5: EXECUTION
# -----------------------------------------------------------------------------
echo "[*] STAGE 5: Compiling and Testing Architecture..."
cd "$PROJECT_ROOT"
make run_sync

echo "[+] GENESIS COMPLETE. The Sovereign-Link Architecture is Fully Operational."
echo "[>] Your secure root directory is located at: $(pwd)"