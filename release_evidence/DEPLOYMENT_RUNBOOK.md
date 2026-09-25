# DEPLOYMENT RUNBOOK
**Copyright © 2026 Devin B. Royal. All Rights Reserved.**
**Version:** 1.0.0
**Date:** 2026-09-24

---

## PREREQUISITES

### Local Development
- Python 3.12+ (venv required)
- Node.js v18+ (nvm recommended)
- Rust stable (cargo)
- Java 17 JDK (for ThreatShield, Aura-7, Quantum SaaS)
- SQLite 3.x (bundled with Python)
- bash 5.x

### Staging / Production
- Docker 24+ or Podman 4.x
- PostgreSQL 15+
- Redis 7+
- Stripe account (test mode keys)
- Domain with TLS certificate (Let's Encrypt / Cert Manager)
- Object storage (S3-compatible for artifacts)

---

## QUICK START — LOCAL DEVELOPMENT

### 1. Clone and Initialize Repository

```bash
git clone <repository-url> API-mini
cd API-mini
```

### 2. Start API Factory SPOS

```bash
# Set required environment variables
export GATEWAY_AUTH_KEY=$(openssl rand -base64 32)
export FACTORY_ATTESTATION_KEY=$(openssl rand -base64 32)

# Start all supervised services
bash API_SUPERVISOR.SH start

# Verify status
bash API_SUPERVISOR.SH status
# Expected: governance_api=running, api_gateway=running

# Open SPOS Dashboard
open http://127.0.0.1:8765
```

### 3. Start RoyalUnifiedPlatform

```bash
cd API-minios/RoyalUnifiedPlatform

# Create environment file
cp .env.example .env
# Edit .env and set:
#   JWT_SECRET=$(openssl rand -base64 48)
#   EXPORT_SIGNING_SECRET=$(openssl rand -base64 48)
#   ADMIN_BOOTSTRAP_PASSWORD=<choose-a-strong-password>
vim .env

# Create Python venv and install dependencies
python3.13 -m venv .venv313
.venv313/bin/pip install -r services/api-gateway/requirements.txt

# Run tests to verify baseline
PYTHONPATH=services/api-gateway .venv313/bin/python -m pytest tests/ --tb=short
# Expected: 30 passed

# Start development server
PYTHONPATH=services/api-gateway .venv313/bin/uvicorn app.main:app --reload --port 8000
# Dashboard available at: http://127.0.0.1:8000/docs
```

### 4. Start Provenance API

```bash
cd API-minios/Provenance-API/provenance-api

# Install Node.js dependencies
npm install

# Create .env (requires PostgreSQL)
echo "DB_URL=postgresql://provenance:${POSTGRES_PASSWORD}@localhost:5432/provenance" > .env
echo "PORT=8080" >> .env

# Run tests (offline, no PostgreSQL required)
node --test tests/routes.test.mjs
# Expected: 13 passed

# Start server (requires PostgreSQL)
node src/server.js
```

### 5. Generate APIs (Optional)

```bash
# Generate 3 new API specifications
bash API_DESIGNER.SH

# Build codebases from specs
bash API_ENGINEER.SH

# Check generated products
ls generated_apis/

# Attest generated products
bash factory_attest.sh --module generated-apis --path generated_apis
```

---

## STAGING DEPLOYMENT (Docker Compose)

### 1. Prepare Environment File

```bash
# Generate secrets
export POSTGRES_PASSWORD=$(openssl rand -base64 32)
export JWT_SECRET=$(openssl rand -base64 48)
export EXPORT_SIGNING_SECRET=$(openssl rand -base64 48)
export STRIPE_SECRET_KEY=sk_test_...       # Stripe test key
export STRIPE_WEBHOOK_SECRET=whsec_test_...

# Write production env file (NEVER commit this)
cat > .env.production <<EOF
ENVIRONMENT=staging
DATABASE_URL=postgresql://royal_platform:${POSTGRES_PASSWORD}@postgres:5432/royal_platform
JWT_SECRET=${JWT_SECRET}
EXPORT_SIGNING_SECRET=${EXPORT_SIGNING_SECRET}
STRIPE_SECRET_KEY=${STRIPE_SECRET_KEY}
STRIPE_WEBHOOK_SECRET=${STRIPE_WEBHOOK_SECRET}
ADMIN_BOOTSTRAP_EMAIL=admin@yourcompany.com
ADMIN_BOOTSTRAP_PASSWORD=$(openssl rand -base64 24)
GATEWAY_AUTH_KEY=$(openssl rand -base64 32)
FACTORY_ATTESTATION_KEY=$(openssl rand -base64 32)
POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
EOF
```

### 2. Deploy with Docker Compose

```bash
cd production
docker-compose -f docker-compose.production.yml --env-file ../.env.production up -d

# Verify services
docker-compose -f docker-compose.production.yml ps
# Expected: all services healthy

# Verify health endpoints
curl http://localhost:8000/api/v1/health
# Expected: {"status":"ok"}
curl http://localhost:8765/health
# Expected: {"status":"ok"}
```

### 3. Run Database Migrations

```bash
# RoyalUnifiedPlatform (auto-migrates on first startup)
# Check logs for: "Database initialized"

# Provenance API
docker exec provenance-db psql -U provenance -d provenance -f /docker-entrypoint-initdb.d/001_init.sql
```

---

## KUBERNETES DEPLOYMENT (Helm)

### 1. Prerequisites

```bash
# Install Helm chart dependencies
helm dependency update production/helm/spos/

# Validate chart
helm lint production/helm/spos/
```

### 2. Create Kubernetes Secrets

```bash
kubectl create namespace java1kind

kubectl create secret generic java1kind-secrets \
  --namespace java1kind \
  --from-literal=jwt-secret="$(openssl rand -base64 48)" \
  --from-literal=export-signing-secret="$(openssl rand -base64 48)" \
  --from-literal=postgres-password="$(openssl rand -base64 32)" \
  --from-literal=stripe-secret-key="sk_test_..." \
  --from-literal=stripe-webhook-secret="whsec_test_..." \
  --from-literal=gateway-auth-key="$(openssl rand -base64 32)"
```

### 3. Deploy

```bash
helm upgrade --install java1kind production/helm/spos/ \
  --namespace java1kind \
  --set image.tag=latest \
  --set environment=production \
  --wait --timeout 5m
```

### 4. Verify Deployment

```bash
kubectl get pods -n java1kind
# Expected: all pods Running

kubectl exec -n java1kind deploy/api-gateway -- curl localhost:8787/health
```

---

## ROLLBACK PROCEDURE

### Docker Compose

```bash
# Tag the current version before upgrade
docker tag java1kind/platform:latest java1kind/platform:rollback-$(date +%Y%m%d)

# Rollback to previous
docker-compose -f docker-compose.production.yml down
docker tag java1kind/platform:rollback-20260924 java1kind/platform:latest
docker-compose -f docker-compose.production.yml up -d
```

### Kubernetes

```bash
helm rollback java1kind 1 --namespace java1kind --wait
```

### Database Rollback

```bash
# RoyalUnifiedPlatform (no migrations applied automatically beyond schema creation)
# Restore from backup:
pg_restore -h localhost -U royal_platform -d royal_platform backup.dump

# Provenance API
psql -h localhost -U provenance -d provenance < backup.sql
```

---

## HEALTH CHECKS AND MONITORING

### Service Health Matrix

| Service | Health URL | Expected Response |
|---------|-----------|-------------------|
| RoyalUnifiedPlatform | `GET /api/v1/health` | `{"status":"ok"}` HTTP 200 |
| RoyalUnifiedPlatform | `GET /api/v1/ready` | `{"ready":true,"db":"ok"}` HTTP 200 |
| Governance API | `GET /health` | `{"status":"ok"}` HTTP 200 |
| API Gateway | `GET /health` | `{"status":"ok"}` HTTP 200 |
| UPRS | `GET /healthz` | `{"status":"ok"}` HTTP 200 |

### Prometheus Metrics

RoyalUnifiedPlatform exposes metrics at `/metrics`:
- `http_requests_total{method,path,status}` — request counter
- `http_request_duration_seconds{method,path}` — latency histogram

### Log Locations

| Service | Log File |
|---------|----------|
| API Gateway | `services/api_gateway/audit_log.jsonl` |
| Factory | `.factory_state/reports/` |
| Metering | `.factory_state/metering/TENANT.jsonl` |
| Billing | `.factory_state/billing/TENANT.jsonl` |

---

## BACKUP AND RECOVERY

### Database Backup

```bash
# RoyalUnifiedPlatform (SQLite)
cp .factory_state/factory.db backups/factory-$(date +%Y%m%d).db

# RoyalUnifiedPlatform (PostgreSQL)
pg_dump -h localhost -U royal_platform royal_platform > backups/rup-$(date +%Y%m%d).dump

# Provenance API (PostgreSQL)
pg_dump -h localhost -U provenance provenance > backups/prov-$(date +%Y%m%d).dump
```

### Backup Verification

```bash
# Verify SQLite backup integrity
sqlite3 backups/factory-$(date +%Y%m%d).db "PRAGMA integrity_check;"
# Expected: ok
```

### Recovery

```bash
# SQLite: stop service, replace file, restart
bash API_SUPERVISOR.SH stop
cp backups/factory-20260924.db .factory_state/factory.db
bash API_SUPERVISOR.SH start

# PostgreSQL: restore from dump
psql -h localhost -U royal_platform royal_platform < backups/rup-20260924.dump
```

---

## FIRST-TIME PRODUCTION CHECKLIST

Before accepting first production customer:

- [ ] All default secrets replaced (JWT_SECRET, EXPORT_SIGNING_SECRET, GATEWAY_AUTH_KEY)
- [ ] Admin bootstrap password changed from default
- [ ] GATEWAY_AUTH_KEY set (dev-governance-key fallback removed — see FINDING-F001)
- [ ] TLS/HTTPS configured on all external endpoints
- [ ] Stripe live keys NOT yet active (test mode first)
- [ ] Database backup scheduled (daily minimum)
- [ ] Health check monitoring configured (uptime alert)
- [ ] Provenance API authentication middleware added (FINDING-PA001 resolved)
- [ ] UCP API disabled or auth-gated (FINDING-P001 resolved)
- [ ] At least one complete end-to-end customer journey test performed
- [ ] Security findings CRITICAL and HIGH resolved
- [ ] `.env` file not committed to git (verify with `git status`)
