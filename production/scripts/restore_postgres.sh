#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# PostgreSQL restore script for SPOS production.
# =============================================================================

set -euo pipefail

: "${DATABASE_URL:?required}"
BACKUP_FILE="${1:?usage: restore_postgres.sh BACKUP.dump}"

sha256sum -c "$BACKUP_FILE.sha256"
pg_restore "$BACKUP_FILE" --dbname "$DATABASE_URL" --clean --if-exists --no-owner --no-acl

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
