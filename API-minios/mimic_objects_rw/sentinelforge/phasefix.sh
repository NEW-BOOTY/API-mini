#!/bin/bash
# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

set -euo pipefail

# Colors
info()    { echo -e "\033[0;34m[*]\033[0m $1"; }
success() { echo -e "\033[0;32m[+]\033[0m $1"; }
error()   { echo -e "\033[0;31m[!]\033[0m $1" >&2; }

info "SentinelForge Absolute Orchestrator – Phase III to VIII"

# Dependencies
command -v python3 >/dev/null || { error "python3 missing"; exit 1; }
command -v pip3   >/dev/null || { error "pip3 missing"; exit 1; }

# Install required packages quietly
for pkg in fastapi uvicorn; do
    if ! python3 -c "import $pkg" 2>/dev/null; then
        info "Installing $pkg..."
        pip3 install --user "$pkg"
    fi
done

# Directories
INSTALL_DIR="$HOME/sentinelforge"
DB_PATH="$INSTALL_DIR/state/sentinelforge.db"
mkdir -p "$INSTALL_DIR"/{state,lib,modules,platform/{api,web},logs,reports}

# ----------------------------------------------------------------------
# Helper: write a file with copyright header (using heredoc)
# ----------------------------------------------------------------------
write_file() {
    local path="$1" cm="$2"
    mkdir -p "$(dirname "$path")"
    {
        echo "$cm /*"
        echo "$cm * Copyright © 2026 Devin B. Royal. All Rights Reserved."
        echo "$cm */"
        echo ""
        cat
        echo ""
        echo "$cm /* End Copyright */"
    } > "$path"
    if [[ "$path" == *.py || "$path" == *.sh ]]; then
        chmod 755 "$path"
    fi
}

# ----------------------------------------------------------------------
# Phase III: SQLite Stateful Core (state_db.py)
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/lib/state_db.py" "#" << 'EOF'
import sqlite3, os, time
from contextlib import contextmanager
from functools import wraps

DB_PATH = os.path.expanduser('~/sentinelforge/state/sentinelforge.db')

def retry_on_lock(max_retries=5, delay=0.5):
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            for attempt in range(max_retries):
                try:
                    return func(*args, **kwargs)
                except sqlite3.OperationalError as e:
                    if "locked" in str(e) and attempt < max_retries-1:
                        time.sleep(delay * (2 ** attempt))
                        continue
                    raise
            return None
        return wrapper
    return decorator

@contextmanager
def get_db():
    conn = sqlite3.connect(DB_PATH, timeout=30)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA busy_timeout=10000")
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()

@retry_on_lock()
def log_event(event_type, desc):
    with get_db() as conn:
        conn.execute(
            "INSERT INTO system_events (event_type, description) VALUES (?, ?)",
            (event_type, desc)
        )
EOF

# ----------------------------------------------------------------------
# Hardened Database Schema Initialization (with explicit error handling)
# ----------------------------------------------------------------------
info "Initializing database schema..."
SCHEMA_FILE="$INSTALL_DIR/state/schema_init.py"

write_file "$SCHEMA_FILE" "#" << 'EOF'
import sqlite3, os

# Absolute path with directory creation
db_path = os.path.expanduser('~/sentinelforge/state/sentinelforge.db')
db_dir = os.path.dirname(db_path)

os.makedirs(db_dir, exist_ok=True)

try:
    conn = sqlite3.connect(db_path)
    conn.executescript('''
    CREATE TABLE IF NOT EXISTS system_events (
        id INTEGER PRIMARY KEY,
        event_type TEXT,
        description TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    CREATE TABLE IF NOT EXISTS targets (
        id INTEGER PRIMARY KEY,
        url TEXT UNIQUE,
        added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    CREATE TABLE IF NOT EXISTS findings (
        id INTEGER PRIMARY KEY,
        target_id INTEGER,
        module TEXT,
        severity TEXT,
        raw_data TEXT,
        hash TEXT UNIQUE,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    CREATE TABLE IF NOT EXISTS ai_hypotheses (
        id INTEGER PRIMARY KEY,
        findings_ref TEXT,
        hypothesis TEXT,
        score INTEGER,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    CREATE TABLE IF NOT EXISTS queue_items (
        id INTEGER PRIMARY KEY,
        target_id INTEGER,
        module TEXT,
        priority TEXT CHECK(priority IN ('High','Medium','Low')),
        status TEXT DEFAULT 'pending',
        leased_by TEXT,
        lease_expires TIMESTAMP,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    ''')
    conn.commit()
    conn.close()
    print("[+] DB Schema initialized successfully.")
except Exception as e:
    print(f"[!] DB Error: {e}")
    exit(1)
EOF

python3 "$SCHEMA_FILE" || { error "Schema initialization failed"; exit 1; }
rm -f "$SCHEMA_FILE"

# ----------------------------------------------------------------------
# Phase IV: Autonomous Attack Surface Intelligence
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/modules/auto_surface.py" "#" << 'EOF'
import sys, os, re
sys.path.append(os.path.expanduser('~/sentinelforge'))
from lib.state_db import log_event

def normalize_url(url: str) -> str:
    return re.sub(r'#.*$', '', url)

def mine_parameters(data: dict) -> list:
    params = []
    stack = [data]
    while stack:
        obj = stack.pop()
        if isinstance(obj, dict):
            for k, v in obj.items():
                params.append(k)
                stack.append(v)
        elif isinstance(obj, list):
            stack.extend(obj)
    return list(set(params))

if __name__ == "__main__":
    log_event("SURFACE_AUTO", "Attack surface intelligence module online")
EOF

# ----------------------------------------------------------------------
# Phase V: Cognitive Hunt Engine
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/modules/cognitive_hunt.py" "#" << 'EOF'
import sys, os
sys.path.append(os.path.expanduser('~/sentinelforge'))
from lib.state_db import get_db, log_event

def heuristic_decision():
    with get_db() as conn:
        pending = conn.execute("SELECT COUNT(*) as c FROM queue_items WHERE status='pending'").fetchone()['c']
        if pending:
            log_event("COGNITIVE", f"Queue pressure: {pending} pending tasks")
            task = conn.execute(
                "SELECT id, module, priority FROM queue_items "
                "WHERE status='pending' ORDER BY "
                "CASE priority WHEN 'High' THEN 1 WHEN 'Medium' THEN 2 WHEN 'Low' THEN 3 END "
                "LIMIT 1"
            ).fetchone()
            if task:
                conn.execute("UPDATE queue_items SET status='processing' WHERE id=?", (task['id'],))
                log_event("COGNITIVE", f"Selected {task['module']} (priority {task['priority']})")
                return task['module']
    return None

if __name__ == "__main__":
    log_event("COGNITIVE_BOOT", "Hunt engine active")
    heuristic_decision()
EOF

# ----------------------------------------------------------------------
# Phase VI: Distributed Hunter Mesh
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/modules/mesh_worker.py" "#" << 'EOF'
import sys, os, time, socket
sys.path.append(os.path.expanduser('~/sentinelforge'))
from lib.state_db import get_db, log_event

WORKER_ID = socket.gethostname() + ":" + str(os.getpid())

def lease_task():
    with get_db() as conn:
        conn.execute("BEGIN IMMEDIATE")
        task = conn.execute(
            "SELECT id, module FROM queue_items WHERE status='pending' "
            "ORDER BY created_at LIMIT 1 FOR UPDATE"
        ).fetchone()
        if task:
            conn.execute(
                "UPDATE queue_items SET status='processing', leased_by=?, lease_expires=datetime('now','+30 seconds') "
                "WHERE id=?", (WORKER_ID, task['id'])
            )
            conn.commit()
            return task
        conn.commit()
    return None

if __name__ == "__main__":
    log_event("MESH_WORKER", f"Worker {WORKER_ID} online")
    task = lease_task()
    if task:
        log_event("MESH", f"Leased task {task['id']} ({task['module']})")
EOF

# ----------------------------------------------------------------------
# Phase VII: Adversarial Simulation Layer
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/modules/adversary_sim.py" "#" << 'EOF'
import sys, os
sys.path.append(os.path.expanduser('~/sentinelforge'))
from lib.state_db import log_event

def replay_finding(finding_id):
    log_event("ADVERSARY", f"Replaying finding {finding_id} (non‑destructive)")
    return True

if __name__ == "__main__":
    log_event("ADVERSARY_INIT", "Simulation layer ready")
EOF

# ----------------------------------------------------------------------
# Phase VIII: C2 Platform (FastAPI + Dark UI)
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/platform/api/app.py" "#" << 'EOF'
from fastapi import FastAPI, BackgroundTasks
from fastapi.responses import HTMLResponse
import sqlite3, os, subprocess

app = FastAPI(title="SentinelForge C2")
DB = os.path.expanduser('~/sentinelforge/state/sentinelforge.db')
HUNT_ENGINE = os.path.expanduser('~/sentinelforge/modules/cognitive_hunt.py')

@app.get("/api/v1/status")
def status():
    conn = sqlite3.connect(DB)
    conn.row_factory = sqlite3.Row
    events = [dict(r) for r in conn.execute("SELECT * FROM system_events ORDER BY id DESC LIMIT 10").fetchall()]
    queue = [dict(r) for r in conn.execute("SELECT * FROM queue_items WHERE status='pending'").fetchall()]
    conn.close()
    return {"events": events, "queue": queue}

@app.post("/api/v1/hunt/trigger")
def trigger_hunt(background_tasks: BackgroundTasks):
    background_tasks.add_task(subprocess.run, ["python3", HUNT_ENGINE], capture_output=True)
    return {"status": "hunt started"}

@app.get("/", response_class=HTMLResponse)
def root():
    ui = os.path.expanduser('~/sentinelforge/platform/web/index.html')
    if os.path.exists(ui):
        with open(ui) as f:
            return f.read()
    return "<h1>UI not found</h1>"
EOF

write_file "$INSTALL_DIR/platform/web/index.html" "<!--" << 'EOF'
<!DOCTYPE html>
<html>
<head><title>SentinelForge C2</title>
<style>
body{background:#050505;color:#0f0;font-family:monospace;padding:20px}
.log{border-left:2px solid #0f0;padding-left:10px;margin:10px 0}
button{background:#0f0;color:#000;border:none;padding:8px 16px;cursor:pointer}
</style>
</head>
<body>
<h1>SENTINELFORGE COMMAND & CONTROL</h1>
<button onclick="triggerHunt()">Trigger Cognitive Hunt</button>
<div id="events">Loading...</div>
<script>
async function load(){
    try{
        let r=await fetch('/api/v1/status');
        let d=await r.json();
        let html=d.events.map(e=>`<div class="log">[${e.event_type}] ${e.description}</div>`).join('');
        if(d.queue.length) html+=`<div class="log"><b>Pending Queue:</b> ${d.queue.length} tasks</div>`;
        document.getElementById('events').innerHTML=html;
    }catch(e){console.log(e)}
}
async function triggerHunt(){
    await fetch('/api/v1/hunt/trigger',{method:'POST'});
    load();
}
setInterval(load,3000); load();
</script>
</body>
</html>
EOF

# ----------------------------------------------------------------------
# Process Control Script (huntctl.sh)
# ----------------------------------------------------------------------
write_file "$INSTALL_DIR/huntctl.sh" "#" << 'EOF'
#!/bin/bash
PIDFILE="$HOME/sentinelforge/api.pid"
LOGFILE="$HOME/sentinelforge/logs/api.log"

case "$1" in
    start)
        if [ -f "$PIDFILE" ] && kill -0 $(cat "$PIDFILE") 2>/dev/null; then
            echo "Already running"
            exit 1
        fi
        cd "$HOME/sentinelforge/platform/api"
        nohup python3 -m uvicorn app:app --host 127.0.0.1 --port 8000 > "$LOGFILE" 2>&1 &
        echo $! > "$PIDFILE"
        echo "SentinelForge API started (pid $(cat $PIDFILE))"
        ;;
    stop)
        if [ -f "$PIDFILE" ]; then
            kill $(cat "$PIDFILE") && rm "$PIDFILE"
            echo "Stopped"
        else
            echo "Not running"
        fi
        ;;
    status)
        if [ -f "$PIDFILE" ] && kill -0 $(cat "$PIDFILE") 2>/dev/null; then
            echo "Running (pid $(cat $PIDFILE))"
        else
            echo "Stopped"
        fi
        ;;
    *)
        echo "Usage: $0 {start|stop|status}"
        exit 1
        ;;
esac
EOF
chmod 755 "$INSTALL_DIR/huntctl.sh"

# ----------------------------------------------------------------------
# Bootstrap Cognitive Engine (with retry)
# ----------------------------------------------------------------------
info "Bootstrapping cognitive engine..."
python3 << 'PYEOF'
import sys, os, time
sys.path.append(os.path.expanduser('~/sentinelforge'))
from lib.state_db import get_db, log_event

for attempt in range(3):
    try:
        with get_db() as conn:
            conn.execute('INSERT OR IGNORE INTO targets (url) VALUES ("https://127.0.0.1")')
            log_event('COGNITIVE_BOOT', 'System initialized with WAL mode')
        print('[+] AI Reasoning active')
        break
    except Exception as e:
        if 'locked' in str(e) and attempt < 2:
            time.sleep(1)
            continue
        print(f'[!] Bootstrap error: {e}')
        raise
PYEOF

# ----------------------------------------------------------------------
# Done
# ----------------------------------------------------------------------
success "SentinelForge installation complete!"
echo ""
echo "▶ Start the Command & Control dashboard:"
echo "   $INSTALL_DIR/huntctl.sh start"
echo "   Then open http://127.0.0.1:8000"
echo ""
echo "▶ Stop: $INSTALL_DIR/huntctl.sh stop"
echo "▶ Trigger a cognitive hunt manually:"
echo "   python3 $INSTALL_DIR/modules/cognitive_hunt.py"