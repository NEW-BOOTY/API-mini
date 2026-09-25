#!/usr/bin/env bash
# =========================================================
# Copyright © 2026 Devin B. Royal.
# All Rights Reserved.
# =========================================================

set -euo pipefail

# Generate default environment variables if not set
: "${POSTGRES_HOST:=postgres}"
: "${POSTGRES_PORT:=5432}"
: "${POSTGRES_USER:=postgres}"
: "${POSTGRES_PASSWORD:=postgres}"
: "${REDIS_HOST:=redis}"
: "${REDIS_PORT:=6379}"
: "${REDIS_PASSWORD:=redis}"

echo "Using configuration:"
echo "Postgres -> Host: $POSTGRES_HOST, Port: $POSTGRES_PORT, User: $POSTGRES_USER"
echo "Redis    -> Host: $REDIS_HOST, Port: $REDIS_PORT"

# Wait for Postgres
echo "Waiting for Postgres..."
until PGPASSWORD=$POSTGRES_PASSWORD pg_isready -h "$POSTGRES_HOST" -p "$POSTGRES_PORT" -U "$POSTGRES_USER" >/dev/null 2>&1; do
    echo "Postgres not ready, retrying in 2s..."
    sleep 2
done
echo "Postgres is ready."

# Wait for Redis
echo "Waiting for Redis..."
until redis-cli -h "$REDIS_HOST" -p "$REDIS_PORT" -a "$REDIS_PASSWORD" ping >/dev/null 2>&1; do
    echo "Redis not ready, retrying in 2s..."
    sleep 2
done
echo "Redis is ready."

echo "All dependencies are up and ready."

# Exit cleanly
exit 0
# =========================================================
# Copyright © 2026 Devin B. Royal.
# All Rights Reserved.
# =========================================================