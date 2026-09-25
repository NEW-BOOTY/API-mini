# Copyright © Devin B. Royal. All Rights Reserved.

# SPOS Production SaaS Upgrade Pack

This directory turns the local SPOS/API Factory into a deployable SaaS platform surface. It contains production hosting assets, Kubernetes and VPS deployment options, identity/payment/secret-management integration points, security policies, compliance packs, customer/admin/marketplace UI shells, OpenAPI schemas, CI/CD, backup/restore scripts, observability configuration, and validation tests.

## Architecture

```mermaid
flowchart LR
  "Customer Browser" --> "TLS Reverse Proxy"
  "TLS Reverse Proxy" --> "Zero Trust API Gateway"
  "Zero Trust API Gateway" --> "Governance API"
  "Zero Trust API Gateway" --> "Customer Portal"
  "Zero Trust API Gateway" --> "Admin Dashboard"
  "Zero Trust API Gateway" --> "Marketplace"
  "Governance API" --> "PostgreSQL"
  "Governance API" --> "Redis"
  "Governance API" --> "Object Storage"
  "Governance API" --> "Stripe"
  "Governance API" --> "OIDC Provider"
  "Worker Queue" --> "PostgreSQL"
  "Worker Queue" --> "Redis"
  "Worker Queue" --> "Signing Service"
  "Signing Service" --> "KMS or Vault"
  "Observability" --> "Logs Metrics Traces"
```

## Folder Structure

```text
production/
  docker-compose.production.yml
  env.schema
  README.md
  ci/
  docs/
  helm/spos/
  observability/
  openapi/
  portal/admin/
  portal/customer/
  portal/marketplace/
  scripts/
  security/compliance-packs/
  security/policies/
  terraform/vps/
  tests/
```

## Deployment Paths

VPS path:

```bash
cd /Volumes/IAmCdRom/API-FACTORY
production/scripts/validate_production_assets.py
production/scripts/deploy_vps.sh
```

Kubernetes path:

```bash
helm upgrade --install spos production/helm/spos \
  --namespace spos --create-namespace \
  --set global.domain="$SPOS_DOMAIN" \
  --set image.repository="$SPOS_IMAGE_REPOSITORY" \
  --set image.tag="$SPOS_IMAGE_TAG"
```

## Required Runtime Integrations

The production pack expects these values to be injected by CI/CD, Vault, SOPS, External Secrets, or the hosting provider. They are intentionally not committed:

- `SPOS_DOMAIN`
- `OIDC_ISSUER_URL`
- `OIDC_CLIENT_ID`
- `OIDC_CLIENT_SECRET`
- `JWT_AUDIENCE`
- `STRIPE_SECRET_KEY`
- `STRIPE_WEBHOOK_SECRET`
- `POSTGRES_PASSWORD`
- `REDIS_PASSWORD`
- `SPOS_SIGNING_PRIVATE_KEY_B64`
- `OBJECT_STORAGE_ACCESS_KEY`
- `OBJECT_STORAGE_SECRET_KEY`

## Security Guarantees

- all public traffic terminates at TLS reverse proxy
- all application traffic enters through the zero-trust gateway
- JWT/OIDC enforcement is modeled at gateway and app layers
- secrets are runtime-injected only
- deployment assets never commit private keys
- PostgreSQL/Redis/object storage are persistent services
- audit records are tamper-evident
- legal documents are versioned and included in product bundles
- SBOM, attestation, signature, policy, and compliance checks are release gates

## Commercial Readiness Gates

Before a production release:

```bash
production/scripts/validate_production_assets.py
./factory --json zero-trust check spos-reference-api-1778036056
./factory --json verify artifact releases/products/spos-reference-api-1778036056-customer-package-20260506T144434Z.tar.gz
```

# Copyright © Devin B. Royal. All Rights Reserved.
