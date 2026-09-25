#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Production VPS deployer for SPOS.
# =============================================================================

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV_FILE="${SPOS_ENV_FILE:-$ROOT/.env.production}"
COMPOSE_FILE="$ROOT/production/targets/vps-docker/docker-compose.yml"

require_file() {
  [[ -f "$1" ]] || {
    echo "required file missing: $1" >&2
    exit 2
  }
}

require_file "$ENV_FILE"
require_file "$COMPOSE_FILE"

"$ROOT/production/scripts/validate_target.sh" vps "$ENV_FILE"

set -a
# shellcheck source=/dev/null
. "$ENV_FILE"
set +a

: "${SPOS_DOMAIN:?required}"
: "${SPOS_IMAGE_REPOSITORY:?required}"
: "${SPOS_IMAGE_TAG:?required}"
: "${POSTGRES_PASSWORD:?required}"
: "${REDIS_PASSWORD:?required}"
: "${OIDC_ISSUER_URL:?required}"
: "${STRIPE_SECRET_KEY:?required}"
: "${STRIPE_WEBHOOK_SECRET:?required}"

docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" pull
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" up -d --remove-orphans
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" ps

"$ROOT/production/scripts/healthcheck.sh"

printf 'rollback_hint=%s\n' "docker compose --env-file $ENV_FILE -f $COMPOSE_FILE down && restore previous image tag in $ENV_FILE"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
