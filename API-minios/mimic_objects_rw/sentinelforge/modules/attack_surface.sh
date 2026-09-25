# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
DB_FILE="$HOME/sentinelforge/state/sentinelforge.db"
TARGET=$(grep TARGET_URL "$HOME/sentinelforge/.env" | cut -d '=' -f2 | tr -d '"')

echo "[*] Discovering attack surface for $TARGET..."
sqlite3 "$DB_FILE" "INSERT OR IGNORE INTO targets (url) VALUES ('$TARGET');"

# Simulated discovery insertion (in production, run katana/hakrawler here)
sqlite3 "$DB_FILE" "INSERT INTO system_events (event_type, description) VALUES ('discovery', 'Attack surface enumeration triggered for $TARGET');"
python3 "$HOME/sentinelforge/modules/url_normalizer.py" "$TARGET"

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
