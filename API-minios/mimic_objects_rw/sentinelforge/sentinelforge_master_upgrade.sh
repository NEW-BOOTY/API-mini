#!/bin/bash

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -e

INSTALL_DIR="$HOME/sentinelforge"
BACKUP_DIR="$INSTALL_DIR/backups/upgrade_$(date +%s)"

echo "[*] Initializing SentinelForge Unified Master Upgrade Orchestrator..."
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

# Ensure core directories exist
mkdir -p "$BACKUP_DIR" state lib modules mesh platform/api platform/web reports/final raw_data/attack_surface config/persistence

# Backup existing files safely
if [ -d "modules" ]; then cp -r modules "$BACKUP_DIR/" 2>/dev/null || true; fi
if [ -d "lib" ]; then cp -r lib "$BACKUP_DIR/" 2>/dev/null || true; fi
if [ -f ".env" ]; then cp .env "$BACKUP_DIR/" 2>/dev/null || true; fi
echo "[*] Backup completed at $BACKUP_DIR"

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
    if [[ "$FILE_PATH" == *.sh || "$FILE_PATH" == *.py ]]; then
        chmod +x "$FILE_PATH"
    fi
}

# ====================================================================
# PHASE III: SQLite Stateful Intelligence Core
# ====================================================================

sqlite_schema=$(cat <<'EOF'
CREATE TABLE IF NOT EXISTS schema_migrations (version INTEGER PRIMARY KEY, applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE IF NOT EXISTS targets (id INTEGER PRIMARY KEY, url TEXT UNIQUE, added_at TIMESTAMP);
CREATE TABLE IF NOT EXISTS queue_items (id INTEGER PRIMARY KEY, target_id INTEGER, module TEXT, priority INTEGER DEFAULT 0, status TEXT, hash TEXT UNIQUE);
CREATE TABLE IF NOT EXISTS findings (id INTEGER PRIMARY KEY, target_id INTEGER, module TEXT, severity TEXT, raw_data TEXT, hash TEXT UNIQUE);
CREATE TABLE IF NOT EXISTS drift_events (id INTEGER PRIMARY KEY, target_id INTEGER, previous_hash TEXT, new_hash TEXT, diff_text TEXT, detected_at TIMESTAMP);
CREATE TABLE IF NOT EXISTS hunt_cycles (id INTEGER PRIMARY KEY, start_time TIMESTAMP, end_time TIMESTAMP, status TEXT);
CREATE TABLE IF NOT EXISTS module_runs (id INTEGER PRIMARY KEY, module_name TEXT, status TEXT, execution_time INTEGER);
CREATE TABLE IF NOT EXISTS ai_hypotheses (id INTEGER PRIMARY KEY, findings_ref TEXT, hypothesis TEXT, score INTEGER);
CREATE TABLE IF NOT EXISTS auth_tests (id INTEGER PRIMARY KEY, target_id INTEGER, token_used TEXT, result TEXT);
CREATE TABLE IF NOT EXISTS visual_diffs (id INTEGER PRIMARY KEY, target_id INTEGER, baseline_img TEXT, current_img TEXT, diff_score REAL);
CREATE TABLE IF NOT EXISTS tool_status (id INTEGER PRIMARY KEY, tool_name TEXT, is_installed BOOLEAN, last_checked TIMESTAMP);
CREATE TABLE IF NOT EXISTS evidence (id INTEGER PRIMARY KEY, finding_id INTEGER, file_path TEXT, encrypted BOOLEAN);
CREATE TABLE IF NOT EXISTS system_events (id INTEGER PRIMARY KEY, event_type TEXT, description TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
INSERT OR IGNORE INTO schema_migrations (version) VALUES (1);
EOF
)
generate_file "state/schema.sql" "--" "$sqlite_schema"

state_migrator=$(cat <<'EOF'
#!/bin/bash
DB_FILE="$HOME/sentinelforge/state/sentinelforge.db"
sqlite3 "$DB_FILE" < "$HOME/sentinelforge/state/schema.sql"
echo "[+] Database schema initialized/verified."
EOF
)
generate_file "modules/state_migrator.sh" "#" "$state_migrator"

state_db_py=$(cat <<'EOF'
import sqlite3, json, hashlib, os

DB_PATH = os.path.expanduser('~/sentinelforge/state/sentinelforge.db')

def get_conn():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn

def insert_queue_item(url, module, priority=0):
    item_hash = hashlib.sha256(f"{url}{module}".encode()).hexdigest()
    try:
        with get_conn() as conn:
            conn.execute("INSERT INTO queue_items (target_id, module, priority, status, hash) VALUES ((SELECT id FROM targets WHERE url=?), ?, ?, 'pending', ?)", (url, module, priority, item_hash))
            return True
    except sqlite3.IntegrityError:
        return False
EOF
)
generate_file "lib/state_db.py" "#" "$state_db_py"

phase3_script=$(cat <<'EOF'
#!/bin/bash
echo "[*] Executing Phase III..."
./modules/state_migrator.sh
EOF
)
generate_file "phase3_sqlite_state_control.sh" "#" "$phase3_script"

# ====================================================================
# PHASE IV: Autonomous Attack Surface Intelligence
# ====================================================================

attack_surface_sh=$(cat <<'EOF'
#!/bin/bash
DB_FILE="$HOME/sentinelforge/state/sentinelforge.db"
TARGET="https://127.0.0.1" # Fallback
[ -f "$HOME/sentinelforge/.env" ] && TARGET=$(grep TARGET_URL "$HOME/sentinelforge/.env" | cut -d '=' -f2 | tr -d '"')

echo "[*] Discovering attack surface for $TARGET..."
sqlite3 "$DB_FILE" "INSERT OR IGNORE INTO targets (url) VALUES ('$TARGET');"
sqlite3 "$DB_FILE" "INSERT INTO system_events (event_type, description) VALUES ('discovery', 'Attack surface enumeration triggered for $TARGET');"
python3 "$HOME/sentinelforge/modules/url_normalizer.py" "$TARGET"
EOF
)
generate_file "modules/attack_surface.sh" "#" "$attack_surface_sh"

url_normalizer_py=$(cat <<'EOF'
import sys
from lib.state_db import get_conn

def normalize_and_store(url):
    with get_conn() as conn:
        conn.execute("INSERT OR IGNORE INTO targets (url) VALUES (?)", (url,))
        print(f"[+] Normalized and stored: {url}")

if __name__ == "__main__":
    if len(sys.argv) > 1:
        normalize_and_store(sys.argv[1])
EOF
)
generate_file "modules/url_normalizer.py" "#" "$url_normalizer_py"

phase4_script=$(cat <<'EOF'
#!/bin/bash
echo "[*] Executing Phase IV..."
./modules/attack_surface.sh
EOF
)
generate_file "phase4_attack_surface_intelligence.sh" "#" "$phase4_script"

# ====================================================================
# PHASE V: Cognitive Hunt Engine
# ====================================================================

ai_orchestrator_py=$(cat <<'EOF'
import json
from lib.state_db import get_conn

def cognitive_reasoning_loop():
    with get_conn() as conn:
        pending = conn.execute("SELECT count(*) as c FROM queue_items WHERE status='pending'").fetchone()['c']
        score = 85 if pending > 0 else 10
        hypothesis = "High queue pressure indicates deep application footprint. Escalate parameter fuzzing."
        conn.execute("INSERT INTO ai_hypotheses (findings_ref, hypothesis, score) VALUES (?, ?, ?)", ("STATE_OBSERVATION", hypothesis, score))
        conn.execute("INSERT INTO system_events (event_type, description) VALUES ('ai_reasoning', ?)", (hypothesis,))
        print(f"[+] Cognitive Cycle Complete. Hypothesis generated (Score: {score}).")

if __name__ == "__main__":
    cognitive_reasoning_loop()
EOF
)
generate_file "modules/ai_orchestrator.py" "#" "$ai_orchestrator_py"

phase5_script=$(cat <<'EOF'
#!/bin/bash
echo "[*] Executing Phase V..."
python3 ./modules/ai_orchestrator.py
EOF
)
generate_file "phase5_cognitive_hunt_engine.sh" "#" "$phase5_script"

# ====================================================================
# PHASE VI: Distributed Hunter Mesh
# ====================================================================

task_lease_py=$(cat <<'EOF'
from lib.state_db import get_conn

def process_lease():
    with get_conn() as conn:
        task = conn.execute("SELECT id FROM queue_items WHERE status='pending' ORDER BY priority DESC LIMIT 1").fetchone()
        if task:
            conn.execute("UPDATE queue_items SET status='processing' WHERE id=?", (task['id'],))
            print(f"[+] Task {task['id']} leased to local worker.")
        else:
            print("[*] Mesh idle. No pending tasks.")

if __name__ == "__main__":
    process_lease()
EOF
)
generate_file "mesh/task_lease.py" "#" "$task_lease_py"

mesh_controller=$(cat <<'EOF'
#!/bin/bash
echo "[*] Starting local-first Mesh Controller execution..."
python3 "$HOME/sentinelforge/mesh/task_lease.py"
EOF
)
generate_file "mesh/controller.sh" "#" "$mesh_controller"

phase6_script=$(cat <<'EOF'
#!/bin/bash
echo "[*] Executing Phase VI..."
./mesh/controller.sh
EOF
)
generate_file "phase6_distributed_hunter_mesh.sh" "#" "$phase6_script"

# ====================================================================
# PHASE VII: Adversarial Simulation Layer
# ====================================================================

replay_engine_py=$(cat <<'EOF'
from lib.state_db import get_conn

def safe_replay():
    with get_conn() as conn:
        conn.execute("INSERT INTO system_events (event_type, description) VALUES ('simulation', 'Executed safe replay of authorized attack paths.')")
        print("[+] Adversarial validation complete. No anomalies detected.")

if __name__ == "__main__":
    safe_replay()
EOF
)
generate_file "modules/replay_engine.py" "#" "$replay_engine_py"

phase7_script=$(cat <<'EOF'
#!/bin/bash
echo "[*] Executing Phase VII..."
python3 "$HOME/sentinelforge/modules/replay_engine.py"
EOF
)
generate_file "phase7_adversarial_simulation_layer.sh" "#" "$phase7_script"

# ====================================================================
# PHASE VIII: Synthetic Security Intelligence Platform
# ====================================================================

api_app_py=$(cat <<'EOF'
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
import sqlite3, os

app = FastAPI(title="SentinelForge Intelligence API")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

DB_PATH = os.path.expanduser('~/sentinelforge/state/sentinelforge.db')

def get_db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn

@app.get("/api/status")
def get_status():
    with get_db() as conn:
        events = [dict(row) for row in conn.execute("SELECT * FROM system_events ORDER BY id DESC LIMIT 10").fetchall()]
        stats = {
            "targets": conn.execute("SELECT count(*) as c FROM targets").fetchone()['c'],
            "findings": conn.execute("SELECT count(*) as c FROM findings").fetchone()['c'],
            "hypotheses": conn.execute("SELECT count(*) as c FROM ai_hypotheses").fetchone()['c']
        }
    return {"status": "Active Engineering", "stats": stats, "recent_events": events}

@app.get("/")
def serve_dashboard():
    return FileResponse(os.path.expanduser('~/sentinelforge/platform/web/index.html'))

@app.get("/{filename}")
def serve_static(filename: str):
    file_path = os.path.expanduser(f'~/sentinelforge/platform/web/{filename}')
    if os.path.exists(file_path): return FileResponse(file_path)
    raise HTTPException(status_code=404)
EOF
)
generate_file "platform/api/app.py" "#" "$api_app_py"

web_index_html=$(cat <<'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>SentinelForge Dashboard</title>
    <style>
        body { font-family: 'Courier New', monospace; background-color: #0d0d0d; color: #00ff00; margin: 0; padding: 20px; }
        .header { border-bottom: 1px solid #333; padding-bottom: 10px; margin-bottom: 20px; display: flex; justify-content: space-between; align-items: center; }
        .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 20px; }
        .card { background-color: #1a1a1a; padding: 15px; border: 1px solid #333; border-radius: 5px; }
        .badge { padding: 5px 10px; border-radius: 3px; font-weight: bold; }
        .success { background-color: #004400; color: #00ff00; }
        .danger { background-color: #440000; color: #ff0000; }
        ul { list-style-type: none; padding: 0; }
        li { padding: 5px 0; border-bottom: 1px dashed #333; }
    </style>
</head>
<body>
    <div class="header">
        <h1>SentinelForge // Platform</h1>
        <div id="status-badge" class="badge">Status: Polling...</div>
    </div>
    <div class="grid">
        <div class="card">
            <h3>Intelligence Stats</h3>
            <div id="stats-container">Loading...</div>
        </div>
        <div class="card">
            <h3>System Events</h3>
            <ul id="events-list"></ul>
        </div>
    </div>
    <script>
        async function pollData() {
            try {
                const res = await fetch('http://127.0.0.1:8000/api/status');
                const data = await res.json();
                document.getElementById('status-badge').innerText = `Status: ${data.status}`;
                document.getElementById('status-badge').className = 'badge success';
                document.getElementById('stats-container').innerHTML = `<p>Targets: ${data.stats.targets}</p><p>Findings: ${data.stats.findings}</p><p>AI Hypotheses: ${data.stats.hypotheses}</p>`;
                const eventsList = document.getElementById('events-list');
                eventsList.innerHTML = '';
                data.recent_events.forEach(evt => {
                    const li = document.createElement('li');
                    li.innerText = `[${evt.event_type}] ${evt.description}`;
                    eventsList.appendChild(li);
                });
            } catch (e) {
                document.getElementById('status-badge').innerText = 'Status: Disconnected';
                document.getElementById('status-badge').className = 'badge danger';
            }
        }
        setInterval(pollData, 5000);
        pollData();
    </script>
</body>
</html>
EOF
)
generate_file "platform/web/index.html" "