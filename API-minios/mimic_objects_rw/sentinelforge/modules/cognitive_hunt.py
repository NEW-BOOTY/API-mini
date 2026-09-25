# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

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

# /* End Copyright */
