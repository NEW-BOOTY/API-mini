#!/bin/bash

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -e

INSTALL_DIR="$HOME/sentinelforge"
echo "[*] Initializing SentinelForge Validation & Control Suite..."
cd "$INSTALL_DIR"

# --- HELPER: FILE GENERATOR ---
generate_file() {
    local FILE_PATH=$1
    local CM=$2
    local CONTENT=$3
    mkdir -p "$(dirname "$FILE_PATH")"
    
    cat <<EOF > "$FILE_PATH"
$CM /*
$CM * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
$CM */

$CONTENT

$CM /*
$CM * End Copyright © Devin B. Royal. All Rights Reserved.
$CM */
EOF
    chmod +x "$FILE_PATH"
}

# ====================================================================
# SELF-TEST SCRIPTS
# ====================================================================

phase3_test=$(cat <<'EOF'
#!/bin/bash
DB_FILE="$HOME/sentinelforge/state/sentinelforge.db"
echo "[*] Testing Phase III: SQLite Core..."
if [ ! -f "$DB_FILE" ]; then echo "[!] FAIL: DB missing."; exit 1; fi
TABLES=$(sqlite3 "$DB_FILE" ".tables")
if [[ "$TABLES" != *"queue_items"* ]]; then echo "[!] FAIL: Schema incomplete."; exit 1; fi
echo "[+] PASS: SQLite Core is operational."
EOF
)
generate_file "phase3_selftest.sh" "#" "$phase3_test"

phase4_test=$(cat <<'EOF'
#!/bin/bash
echo "[*] Testing Phase IV: Attack Surface Intelligence..."
python3 "$HOME/sentinelforge/modules/url_normalizer.py" "https://selftest.local" > /dev/null
RESULT=$(sqlite3 "$HOME/sentinelforge/state/sentinelforge.db" "SELECT url FROM targets WHERE url='https://selftest.local';")
if [ "$RESULT" == "https://selftest.local" ]; then
    echo "[+] PASS: URL Normalization and DB Insertion operational."
    sqlite3 "$HOME/sentinelforge/state/sentinelforge.db" "DELETE FROM targets WHERE url='https://selftest.local';"
else
    echo "[!] FAIL: Attack surface data not persisting."
    exit 1
fi
EOF
)
generate_file "phase4_selftest.sh" "#" "$phase4_test"

phase5_test=$(cat <<'EOF'
#!/bin/bash
echo "[*] Testing Phase V: Cognitive Hunt Engine..."
if python3 "$HOME/sentinelforge/modules/ai_orchestrator.py" | grep -q "Cognitive Cycle Complete"; then
    echo "[+] PASS: Cognitive Engine executed successfully."
else
    echo "[!] FAIL: Cognitive Engine execution error."
    exit 1
fi
EOF
)
generate_file "phase5_selftest.sh" "#" "$phase5_test"

phase6_test=$(cat <<'EOF'
#!/bin/bash
echo "[*] Testing Phase VI: Distributed Hunter Mesh..."
if python3 "$HOME/sentinelforge/mesh/task_lease.py" | grep -q "Mesh idle\|Task"; then
    echo "[+] PASS: Task leasing engine operational."
else
    echo "[!] FAIL: Task leasing engine failed."
    exit 1
fi
EOF
)
generate_file "phase6_selftest.sh" "#" "$phase6_test"

phase7_test=$(cat <<'EOF'
#!/bin/bash
echo "[*] Testing Phase VII: Adversarial Simulation Layer..."
if python3 "$HOME/sentinelforge/modules/replay_engine.py" | grep -q "Adversarial validation complete"; then
    echo "[+] PASS: Replay engine operational."
else
    echo "[!] FAIL: Replay engine failed."
    exit 1
fi
EOF
)
generate_file "phase7_selftest.sh" "#" "$phase7_test"

phase8_test=$(cat <<'EOF'
#!/bin/bash
echo "[*] Testing Phase VIII: Platform API Syntax..."
if python3 -m py_compile "$HOME/sentinelforge/platform/api/app.py"; then
    echo "[+] PASS: FastAPI Application syntax valid."
else
    echo "[!] FAIL: API syntax error."
    exit 1
fi
EOF
)
generate_file "phase8_selftest.sh" "#" "$phase8_test"

# ====================================================================
# HUNTER CONTROL DAEMON (huntctl.sh)
# ====================================================================

huntctl_sh=$(cat <<'EOF'
#!/bin/bash
INSTALL_DIR="$HOME/sentinelforge"
PID_FILE="$INSTALL_DIR/state/hunter.pid"
API_PID_FILE="$INSTALL_DIR/state/api.pid"

start() {
    echo "[*] Starting SentinelForge Hunter Mesh..."
    if [ -f "$PID_FILE" ] && kill -0 $(cat "$PID_FILE") 2>/dev/null; then
        echo "[!] Hunter is already running."
    else
        nohup "$INSTALL_DIR/mesh/controller.sh" > "$INSTALL_DIR/reports/hunter.log" 2>&1 &
        echo $! > "$PID_FILE"
        echo "[+] Hunter Mesh started (PID: $(cat "$PID_FILE"))."
    fi

    echo "[*] Starting Platform API..."
    if [ -f "$API_PID_FILE" ] && kill -0 $(cat "$API_PID_FILE") 2>/dev/null; then
        echo "[!] API is already running."
    else
        nohup "$INSTALL_DIR/platform/run_platform.sh" > "$INSTALL_DIR/reports/api.log" 2>&1 &
        echo $! > "$API_PID_FILE"
        echo "[+] Platform API started (PID: $(cat "$API_PID_FILE"))."
    fi
}

stop() {
    echo "[*] Stopping SentinelForge..."
    if [ -f "$PID_FILE" ]; then
        kill $(cat "$PID_FILE") 2>/dev/null || true
        rm "$PID_FILE"
        echo "[+] Hunter Mesh stopped."
    fi
    if [ -f "$API_PID_FILE" ]; then
        kill $(cat "$API_PID_FILE") 2>/dev/null || true
        # Also kill uvicorn directly if nohup wrapper leaves it orphaned
        pkill -f "uvicorn app:app" 2>/dev/null || true
        rm "$API_PID_FILE"
        echo "[+] Platform API stopped."
    fi
}

status() {
    if [ -f "$PID_FILE" ] && kill -0 $(cat "$PID_FILE") 2>/dev/null; then
        echo "[+] Hunter Mesh: RUNNING"
    else
        echo "[-] Hunter Mesh: OFFLINE"
    fi
    if [ -f "$API_PID_FILE" ] && kill -0 $(cat "$API_PID_FILE") 2>/dev/null; then
        echo "[+] Platform API: RUNNING"
    else
        echo "[-] Platform API: OFFLINE"
    fi
}

case "$1" in
    start) start ;;
    stop) stop ;;
    restart) stop; sleep 2; start ;;
    status) status ;;
    *) echo "Usage: ./huntctl.sh {start|stop|restart|status}" ;;
esac
EOF
)
generate_file "huntctl.sh" "#" "$huntctl_sh"

echo "[==================================================]"
echo "[+] VALIDATION & CONTROL SUITE DEPLOYED"
echo "[==================================================]"
echo "To execute the full system self-test, run:"
echo "  ./phase3_selftest.sh"
echo "  ./phase4_selftest.sh"
echo "  ./phase5_selftest.sh"
echo "  ./phase6_selftest.sh"
echo "  ./phase7_selftest.sh"
echo "  ./phase8_selftest.sh"
echo ""
echo "To manage the background operation of the Intelligence Platform:"
echo "  ./huntctl.sh start"
echo "  ./huntctl.sh status"
echo "  ./huntctl.sh stop"

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */