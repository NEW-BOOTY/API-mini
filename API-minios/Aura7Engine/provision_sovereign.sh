#!/bin/bash
# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
# Title: Sovereign-Link Smart Provisioner
# Architect: Devin B. Royal

echo "[*] Initiating Sovereign-Link Dependency Audit..."

# Function to check if a command exists
check_cmd() {
    command -v "$1" >/dev/null 2>&1
}

# 1. Homebrew (The Foundation)
if ! check_cmd brew; then
    echo "[!] Homebrew not detected. Initiating fresh installation..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
    echo "[+] Homebrew detected. Skipping installation."
fi

# 2. Java JDK (For Aura-7 Java Core)
if ! check_cmd javac; then
    echo "[!] Java JDK missing. Provisioning OpenJDK 21 via Homebrew..."
    brew install openjdk@21
    sudo ln -sfn $(brew --prefix)/opt/openjdk@21/libexec/openjdk.jdk /Library/Java/JavaVirtualMachines/openjdk-21.jdk
else
    echo "[+] Java JDK detected: $(java -version 2>&1 | head -n 1)"
fi

# 3. Python 3 & Data Science Stack (For Entropy Visualizer)
if ! check_cmd python3; then
    echo "[!] Python 3 missing. Provisioning Python 3.11+..."
    brew install python@3.11
else
    echo "[+] Python 3 detected."
fi

# Conditional Python Library Check
echo "[*] Auditing Python site-packages (numpy, matplotlib)..."
python3 -c "import numpy; import matplotlib" >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "[!] Missing visualization dependencies. Downloading numpy & matplotlib..."
    pip3 install --quiet numpy matplotlib
else
    echo "[+] Python visualization stack is healthy."
fi

# 4. Node.js (For Sovereign-Link JS Interface)
if ! check_cmd node; then
    echo "[!] Node.js missing. Provisioning LTS version..."
    brew install node
else
    echo "[+] Node.js detected: $(node -v)"
fi

# 5. Podman (For HSM Sidecar and Orchestration)
if ! check_cmd podman; then
    echo "[!] Podman missing. Provisioning container engine..."
    brew install podman
    podman machine init
    podman machine start
else
    echo "[+] Podman detected."
fi

echo "---"
echo "[*] Audit Complete. Sovereign-Link environment is synchronized and ready for Active Engineering."