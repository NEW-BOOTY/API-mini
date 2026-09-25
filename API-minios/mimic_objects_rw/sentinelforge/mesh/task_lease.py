# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

from lib.state_db import get_conn

def process_lease():
    with get_conn() as conn:
        # Fetch pending task
        task = conn.execute("SELECT id FROM queue_items WHERE status='pending' ORDER BY priority DESC LIMIT 1").fetchone()
        if task:
            conn.execute("UPDATE queue_items SET status='processing' WHERE id=?", (task['id'],))
            print(f"[+] Task {task['id']} leased to local worker.")
        else:
            print("[*] Mesh idle. No pending tasks.")

if __name__ == "__main__":
    process_lease()

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
