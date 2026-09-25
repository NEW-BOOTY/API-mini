# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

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

# /* End Copyright */
