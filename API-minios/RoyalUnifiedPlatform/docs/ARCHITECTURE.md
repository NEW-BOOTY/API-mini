Copyright © 2026 Devin B. Royal. All Rights Reserved.

# Architecture

## Current Architecture

The API gateway is the current runtime composition point. It exposes all platform capabilities through a single FastAPI service backed by SQLite (local) or PostgreSQL (production).

```
┌─────────────────────────────────────────────────────────────────┐
│                     RoyalUnifiedPlatform                        │
├─────────────────────────────────────────────────────────────────┤
│  apps/                                                          │
│    web-dashboard/     ← Customer portal (HTML/JS/CSS)           │
│    admin-console/     ← Admin portal (HTML/JS/CSS)              │
│    desktop-client/    ← Desktop shell (Tauri/Electron path)     │
├─────────────────────────────────────────────────────────────────┤
│  services/api-gateway/                                          │
│    app/main.py        ← FastAPI routes (all endpoints)          │
│    app/security.py    ← Auth, JWT, API keys, RBAC, signing      │
│    app/store.py       ← SQLite/PostgreSQL persistence layer     │
│    app/billing.py     ← Tiers, pricing, Stripe integration      │
│    app/engines.py     ← Research, Unicode, provenance, automation│
│    app/config.py      ← Pydantic settings from environment      │
├─────────────────────────────────────────────────────────────────┤
│  infra/                                                         │
│    docker/            ← Dockerfiles                             │
│    compose/           ← Docker Compose variants                 │
│    helm/              ← Kubernetes Helm chart                   │
│    terraform/         ← Infrastructure as code                  │
└─────────────────────────────────────────────────────────────────┘
```

## Data Model

```
organizations (tenant)
  └── users (1:N)
        └── subscriptions (1:1)
        └── api_keys (1:N)
        └── usage_events (1:N)
        └── audit_events (1:N)
        └── provenance_records (1:N, scoped by tenant+artifact)
        └── compliance_exports (1:N)
```

Every customer user belongs to an organization (tenant). All data is tenant-scoped. Admin reads intentionally cross tenant boundaries and require the `admin` role.

## API Surface

### Public (no auth)
- `GET /api/v1/health` — health check
- `GET /api/v1/ready` — readiness check
- `GET /api/v1/billing/tiers` — public tier catalog
- `GET /metrics` — Prometheus metrics

### JWT Auth (Bearer token)
- `POST /api/v1/auth/register`
- `POST /api/v1/auth/login`
- `GET /api/v1/me`
- `POST /api/v1/api-keys`
- `GET /api/v1/api-keys`
- `DELETE /api/v1/api-keys/{key_id}`
- `GET /api/v1/usage-events`
- `POST /api/v1/billing/tier`
- `POST /api/v1/billing/checkout`
- `POST /api/v1/provenance/certificates`
- `GET /api/v1/provenance/certificates/{artifact_id}`
- `POST /api/v1/automation/run`
- `GET /api/v1/compliance/export`
- `GET /api/v1/analytics/summary`
- `GET /api/v1/tenant`

### API Key Auth (X-API-Key header)
- `POST /api/v1/metered-usage`
- `POST /api/v1/research/unicode`
- `POST /api/v1/research/report`

### Admin Only (JWT + admin role)
- `GET /api/v1/admin/users`
- `GET /api/v1/admin/audit-events`
- `GET /api/v1/admin/usage-summary`
- `GET /api/v1/admin/compliance-exports`

### Webhooks
- `POST /api/v1/billing/webhook` — Stripe webhook

## Persistence Contract

Local: SQLite for deterministic bootstrap and tests.  
Production: Set `DATABASE_URL` to `postgresql://` endpoint.

The persistence layer translates parameterized statements for both SQLite and PostgreSQL. Schema is identical across both backends.

## Production Extraction Path

1. Move persistence from SQLite to managed PostgreSQL.
2. Split identity, licensing, compliance, analytics, research, and automation into independently deployable services behind the gateway.
3. Add a message bus (Kafka, SQS, Pub/Sub) for async exports and automation jobs.
4. Add tenant-scoped authorization middleware.
5. Add OpenTelemetry traces and SIEM export.
6. Add API versioning strategy for breaking changes.

## Security Architecture

```
Client → TLS (ingress) → Rate Limiter → Auth Middleware → Route Handler
                                              ↓
                                    JWT decode / API key hash lookup
                                              ↓
                                    Role check (RBAC)
                                              ↓
                                    Tenant scope enforcement
                                              ↓
                                    Business logic + audit log
```

Copyright © 2026 Devin B. Royal. All Rights Reserved.
