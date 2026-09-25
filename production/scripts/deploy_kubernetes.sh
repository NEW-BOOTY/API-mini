#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Kubernetes/Helm deploy adapter for SPOS.
# =============================================================================

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV_FILE="${SPOS_ENV_FILE:-$ROOT/.env.kubernetes}"

"$ROOT/production/scripts/validate_target.sh" kubernetes "$ENV_FILE"

set -a
# shellcheck source=/dev/null
. "$ENV_FILE"
set +a

kubectl config use-context "$KUBE_CONTEXT"
kubectl get namespace "$KUBE_NAMESPACE" >/dev/null 2>&1 || kubectl create namespace "$KUBE_NAMESPACE"

for secret_name in "${POSTGRES_SECRET_NAME:-spos-postgres}" "${REDIS_SECRET_NAME:-spos-redis}" "${STRIPE_SECRET_NAME:-spos-stripe}" "${SIGNING_SECRET_NAME:-spos-signing}" "${OBJECT_STORAGE_SECRET_NAME:-spos-object-storage}"; do
  kubectl -n "$KUBE_NAMESPACE" get secret "$secret_name" >/dev/null
done

helm lint "$ROOT/production/targets/kubernetes-helm"
helm upgrade --install "${HELM_RELEASE:-spos}" "$ROOT/production/targets/kubernetes-helm" \
  --namespace "$KUBE_NAMESPACE" \
  --set global.namespace="$KUBE_NAMESPACE" \
  --set global.domain="$SPOS_DOMAIN" \
  --set image.repository="$SPOS_IMAGE_REPOSITORY" \
  --set image.tag="$SPOS_IMAGE_TAG" \
  --set ingress.className="${INGRESS_CLASS:-traefik}" \
  --set ingress.tlsSecretName="${TLS_SECRET_NAME:-spos-tls}" \
  --set oidc.issuerUrl="$OIDC_ISSUER_URL" \
  --set oidc.clientId="$OIDC_CLIENT_ID" \
  --set oidc.audience="$JWT_AUDIENCE"

kubectl -n "$KUBE_NAMESPACE" rollout status deployment/spos-platform --timeout=180s
kubectl -n "$KUBE_NAMESPACE" get pods -l app=spos-platform

printf 'rollback_hint=%s\n' "helm rollback ${HELM_RELEASE:-spos} -n $KUBE_NAMESPACE"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
