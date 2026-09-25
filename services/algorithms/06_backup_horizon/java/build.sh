#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v javac >/dev/null 2>&1; then
  echo "javac is required to build BackupHorizon." >&2
  exit 127
fi
mkdir -p build/classes ../../../bin
javac -encoding UTF-8 -d build/classes src/main/java/com/royal/backup/BackupHorizon.java
cat > ../../../bin/backup-horizon <<'RUNNER'
#!/usr/bin/env bash
exec java -cp "$(dirname "$0")/../algorithms/06_backup_horizon/java/build/classes" com.royal.backup.BackupHorizon "$@"
RUNNER
chmod +x ../../../bin/backup-horizon
echo "Built BackupHorizon at bin/backup-horizon"
# End of file. © 2026 Devin B. Royal. All rights reserved.
