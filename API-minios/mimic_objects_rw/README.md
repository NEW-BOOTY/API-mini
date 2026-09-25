# MIMIC & REPLICATE + PENTEST BREAK-REBUILD LAB

**Advanced ethical red‑team tooling – mimic real-world targets or stress‑test system resilience.**

Copyright © 2026 Devin B. Royal / Devin (paidmecash). All Rights Reserved.

---

## 📦 Project Overview

This repository contains two powerful Bash‑based toolkits for security research, penetration testing, and system resilience analysis. Both tools are designed for **legal, ethical use only** on systems you own or have explicit permission to test.

| Tool | Purpose |
|------|---------|
| `AIM_MIMIC.sh` | Generate & execute polyglot object‑oriented mimes that read and (optionally) write to real targets: URLs, directories, JAR files, network devices, and shell commands. |
| `pentest-break-rebuild.sh` | Intentionally degrade a system’s security, stability, and performance, then attempt a partial rebuild – a controlled “break‑fix” lab. |

---

## 🔧 Tools

### 1. AIM_MIMIC.sh v5.0 – Ultimate Real‑World Mimic
- **Polyglot output:** Java or Python
- **Read operations:** HTTP headers, directory walks, JAR introspection, socket reachability, command execution
- **Optional write operations:** POST/PUT/DELETE, file upload, directory creation/deletion, JAR extraction, socket data send
- **Safety mechanisms:** Write and run modes are off by default; explicit opt‑in required
- **Dry‑run mode:** Preview generated code without touching the system
- **Interactive or CLI‑driven** (e.g., `--lang python --write`)

### 2. pentest-break-rebuild.sh v2.0 – Aggressive Destruction & Rebuild Lab
- **Four intensity levels:** Light (1) → Maximum (4)
- **Destruction modules:**
  - Kernel security degradation (ASLR, ptrace, etc.)
  - File permission weakening, config corruption & deletion
  - Service shutdown, firewall disabling, vulnerable package installation
  - Log wiping, bootloader corruption, MBR zeroing
  - Fake backdoor simulation (netcat listener + cron)
  - Root password reset, replacing critical binaries with dummies
- **Pre‑destruction backup:** Archives `/etc`, `/boot`, essential binaries
- **Rebuild phase:** Restore backup, reinstall packages, fix permissions, restart services
- **Dry‑run (`--simulate`)** and **recovery‑only (`--recover`)** modes

---

## 🚀 Installation

Clone the repository and make the scripts executable:

```bash
git clone https://github.com/your-org/ethical-redteam-tools.git
cd ethical-redteam-tools
chmod +x AIM_MIMIC.sh pentest-break-rebuild.sh
Dependencies (auto‑detected but recommend pre‑installed):

curl, nmap, nc, javac, python3 (for polyglot mimic)
tar, systemctl, iptables, apt-get (for break‑rebuild)
📜 Usage

AIM_MIMIC.sh

bash
./AIM_MIMIC.sh                     # Interactive mode
./AIM_MIMIC.sh --lang python --write  # Generate Python objects with write enabled
./AIM_MIMIC.sh --run               # Auto‑compile and execute generated code (DANGER!)
pentest-break-rebuild.sh

bash
./pentest-break-rebuild.sh                     # Interactive (choose level after confirmation)
./pentest-break-rebuild.sh --level 4            # Maximum destruction, non‑interactive
./pentest-break-rebuild.sh --simulate --level 2 # Preview a medium run
./pentest-break-rebuild.sh --recover            # Skip destruction, run rebuild only
⚠️ Warnings & Disclaimers

These tools are designed to cause real damage!

AIM_MIMIC.sh in write mode can upload data, delete files, open sockets, and execute commands.
pentest-break-rebuild.sh can render your OS unbootable, corrupt data, and require a full reinstall.
Only run on dedicated test machines that you are willing to wipe completely.
Never use these tools on production systems, systems you do not own, or without explicit written authorization.
The rebuild attempts are best‑effort and not guaranteed; do not rely on them to restore a production state.
⚖️ Legal & Ethical Use

These scripts are provided for:

Authorized penetration testing
Security research and education
Resilience testing of your own infrastructure
You are solely responsible for ensuring you have permission to use them. The authors and contributors assume no liability for any misuse, damage, or legal consequences.

