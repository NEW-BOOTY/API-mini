# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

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

# /* End Copyright */
