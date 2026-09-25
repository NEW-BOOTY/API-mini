# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
DB_FILE="$HOME/sentinelforge/state/sentinelforge.db"
sqlite3 "$DB_FILE" < "$HOME/sentinelforge/state/schema.sql"
echo "[+] Database schema initialized/verified."

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
