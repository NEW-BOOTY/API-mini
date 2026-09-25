# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

import sys
from lib.state_db import get_conn

def normalize_and_store(url):
    with get_conn() as conn:
        conn.execute("INSERT OR IGNORE INTO targets (url) VALUES (?)", (url,))
        print(f"[+] Normalized and stored: {url}")

if __name__ == "__main__":
    if len(sys.argv) > 1:
        normalize_and_store(sys.argv[1])

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
