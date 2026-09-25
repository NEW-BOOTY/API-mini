#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# PostgreSQL backup script for SPOS production.
# =============================================================================

set -euo pipefail

: "${DATABASE_URL:?required}"
BACKUP_DIR="${SPOS_BACKUP_DIR:-/var/backups/spos}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"

mkdir -p "$BACKUP_DIR"
OUTPUT="$BACKUP_DIR/spos-postgres-$STAMP.dump"
pg_dump "$DATABASE_URL" --format=custom --no-owner --no-acl --file "$OUTPUT"
sha256sum "$OUTPUT" > "$OUTPUT.sha256"
find "$BACKUP_DIR" -name 'spos-postgres-*.dump' -mtime +"$RETENTION_DAYS" -delete
find "$BACKUP_DIR" -name 'spos-postgres-*.dump.sha256' -mtime +"$RETENTION_DAYS" -delete
printf 'backup=%s\n' "$OUTPUT"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
