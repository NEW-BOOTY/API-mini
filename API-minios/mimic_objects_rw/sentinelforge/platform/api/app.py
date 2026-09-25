# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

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

# /* End Copyright */
