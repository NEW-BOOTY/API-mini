#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# SaaS cloud deploy adapter for SPOS. Default provider: AWS.
# =============================================================================

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV_FILE="${SPOS_ENV_FILE:-$ROOT/.env.saas}"
TF_DIR="$ROOT/production/targets/saas-cloud/terraform"

"$ROOT/production/scripts/validate_target.sh" saas "$ENV_FILE"

set -a
# shellcheck source=/dev/null
. "$ENV_FILE"
set +a

IMAGE="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPOSITORY}:$(git -C "$ROOT" rev-parse --short HEAD)"

aws ecr describe-repositories --repository-names "$ECR_REPOSITORY" >/dev/null 2>&1 || aws ecr create-repository --repository-name "$ECR_REPOSITORY" >/dev/null
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
docker build -f "$ROOT/Dockerfile.production" -t "$IMAGE" "$ROOT"
docker push "$IMAGE"

terraform -chdir="$TF_DIR" init
terraform -chdir="$TF_DIR" apply -auto-approve \
  -var "aws_region=$AWS_REGION" \
  -var "domain=$SPOS_DOMAIN" \
  -var "image=$IMAGE" \
  -var "secrets_prefix=$SECRETS_PREFIX" \
  -var "s3_bucket_name=$S3_BUCKET_NAME" \
  -var "rds_instance_class=${RDS_INSTANCE_CLASS:-db.t4g.medium}" \
  -var "redis_node_type=${ELASTICACHE_NODE_TYPE:-cache.t4g.small}"

printf 'image=%s\nrollback_hint=%s\n' "$IMAGE" "redeploy previous ECR tag through Terraform variable image"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
