#!/bin/bash
# Run migrations manually
# Copyright (c) 2025 Devin B. Royal

set -e

DB_URL=${DB_URL:-postgres://provenance:password@localhost:5432/provenance}

echo "🚀 Running migrations on $DB_URL"
psql $DB_URL -f migrations/001_init.sql
echo "✅ Migrations applied successfully"
