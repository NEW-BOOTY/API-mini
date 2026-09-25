#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Unified deployment target validator for SPOS.
# =============================================================================

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="${1:-}"
ENV_FILE="${2:-$ROOT/.env.$TARGET}"

if [[ -z "$TARGET" ]]; then
  echo "usage: validate_target.sh {vps|kubernetes|saas} [env-file]" >&2
  exit 2
fi

case "$TARGET" in
  vps) SCHEMA="$ROOT/production/env/vps.schema" ;;
  kubernetes) SCHEMA="$ROOT/production/env/kubernetes.schema" ;;
  saas) SCHEMA="$ROOT/production/env/saas.schema" ;;
  *) echo "unknown target: $TARGET" >&2; exit 2 ;;
esac

[[ -f "$SCHEMA" ]] || { echo "schema missing: $SCHEMA" >&2; exit 2; }
[[ -f "$ENV_FILE" ]] || { echo "env file missing: $ENV_FILE" >&2; exit 2; }

python3 "$ROOT/production/scripts/validate_production_assets.py" >/dev/null

require_env() {
  local name="$1"
  if ! grep -Eq "^${name}=" "$ENV_FILE"; then
    echo "missing required env var in $ENV_FILE: $name" >&2
    exit 3
  fi
}

for name in SPOS_DOMAIN OIDC_ISSUER_URL OIDC_CLIENT_ID JWT_AUDIENCE STRIPE_SECRET_KEY STRIPE_WEBHOOK_SECRET DATABASE_URL REDIS_URL OBJECT_STORAGE_BUCKET SPOS_SIGNING_PUBLIC_KEY_B64; do
  require_env "$name"
done

case "$TARGET" in
  vps)
    for name in ACME_EMAIL SPOS_IMAGE_REPOSITORY SPOS_IMAGE_TAG POSTGRES_PASSWORD REDIS_PASSWORD; do require_env "$name"; done
    command -v docker >/dev/null || { echo "docker is required for vps target" >&2; exit 4; }
    ;;
  kubernetes)
    for name in KUBE_CONTEXT KUBE_NAMESPACE HELM_RELEASE SPOS_IMAGE_REPOSITORY SPOS_IMAGE_TAG; do require_env "$name"; done
    command -v kubectl >/dev/null || { echo "kubectl is required for kubernetes target" >&2; exit 4; }
    command -v helm >/dev/null || { echo "helm is required for kubernetes target" >&2; exit 4; }
    ;;
  saas)
    for name in AWS_REGION AWS_ACCOUNT_ID ECR_REPOSITORY ECS_CLUSTER_NAME S3_BUCKET_NAME SECRETS_PREFIX; do require_env "$name"; done
    command -v terraform >/dev/null || { echo "terraform is required for saas target" >&2; exit 4; }
    command -v aws >/dev/null || { echo "aws cli is required for saas target" >&2; exit 4; }
    ;;
esac

printf 'target=%s validated=true env=%s schema=%s\n' "$TARGET" "$ENV_FILE" "$SCHEMA"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
