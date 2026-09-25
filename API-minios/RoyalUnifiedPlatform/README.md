Copyright © 2026 Devin B. Royal. All Rights Reserved.

# RoyalUnifiedPlatform

RoyalUnifiedPlatform is a production-ready, commercially viable SaaS/API platform. It unifies the strongest capabilities from a 30+ project workspace into one clean, runnable, testable, and deployable product tree.

**Core:** FastAPI (Python 3.12), SQLite (local) / PostgreSQL (production), Stripe billing, JWT auth, PBKDF2 passwords, hashed API keys, RBAC, metering, compliance exports, provenance certificates, research engine, Unicode generation, admin console, Docker Compose, Helm, Terraform, CI/CD.

---

## Quick Start

```bash
cd RoyalUnifiedPlatform
chmod +x royal_platform_build.sh
./royal_platform_build.sh --bootstrap   # Install dependencies
./royal_platform_build.sh --build       # Compile + lint
./royal_platform_build.sh --test        # Run 18 tests (all pass)
./royal_platform_build.sh --run         # Start API on :8000
```

- API docs: http://localhost:8000/docs
- Health: http://localhost:8000/api/v1/health
- Metrics: http://localhost:8000/metrics
- Dashboard: open `apps/web-dashboard/index.html`
- Admin: open `apps/admin-console/index.html`

## Docker Compose

```bash
cp .env.example .env
# Edit .env with real secrets
./royal_platform_build.sh --docker
docker compose up
```

- API: http://localhost:8000
- Dashboard: http://localhost:5173
- Admin: http://localhost:5174

## All Commands

```bash
./royal_platform_build.sh --audit          # Scan workspace for quarantine candidates
./royal_platform_build.sh --bootstrap      # Create venv, install deps
./royal_platform_build.sh --build          # Compile + lint
./royal_platform_build.sh --test           # Run test suite
./royal_platform_build.sh --run            # Start API gateway
./royal_platform_build.sh --package        # Create distributable tar.gz
./royal_platform_build.sh --docker         # Build Docker images
./royal_platform_build.sh --clean          # Remove local artifacts
./royal_platform_build.sh --verify         # Verify files + build + test
./royal_platform_build.sh --security-scan  # Secret scan + bandit + pip-audit
```

## Directory Structure

```
RoyalUnifiedPlatform/
├── apps/
│   ├── web-dashboard/       Customer portal (login, dashboard, API keys, billing, compliance)
│   ├── admin-console/       Admin portal (users, audit log, usage, exports)
│   └── desktop-client/      Desktop shell (Tauri/Electron packaging path)
├── services/
│   └── api-gateway/         FastAPI SaaS core (all endpoints)
│       └── app/
│           ├── main.py      Routes: auth, billing, metering, research, provenance, admin
│           ├── security.py  PBKDF2, JWT, API keys, RBAC, signing
│           ├── store.py     SQLite/PostgreSQL persistence
│           ├── billing.py   Tiers, pricing, Stripe integration
│           ├── engines.py   Research, Unicode, provenance, automation
│           └── config.py    Pydantic settings
├── packages/
│   ├── shared-core/         Shared utilities (future extraction)
│   ├── shared-security/     Shared security primitives (future)
│   ├── shared-observability/ Shared metrics/logging (future)
│   └── shared-types/        Shared type definitions (future)
├── infra/
│   ├── docker/              Dockerfiles
│   ├── compose/             Docker Compose variants (local, production)
│   ├── helm/                Kubernetes Helm chart with HPA
│   └── terraform/           Infrastructure as code (K8s + Helm)
├── scripts/                 Utility scripts
├── tests/                   18 tests (all passing)
├── docs/                    ARCHITECTURE, COMMERCIALIZATION, RUNBOOK, TROUBLESHOOTING
├── .github/workflows/       CI: lint, build, test, security scan, container build
├── .env.example             Environment configuration template
├── docker-compose.yml       Local Docker Compose stack
├── royal_platform_build.sh  Root orchestrator (10 commands)
├── README.md
├── SECURITY.md
├── PRODUCTION_READINESS.md
├── PROJECT_AUDIT.md
├── UNIFICATION_PLAN.md
└── WWWW.md
```

## API Endpoints

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | /api/v1/health | None | Health check |
| GET | /api/v1/ready | None | Readiness check |
| GET | /api/v1/billing/tiers | None | Public tier catalog |
| GET | /metrics | None | Prometheus metrics |
| POST | /api/v1/auth/register | None | Register new user |
| POST | /api/v1/auth/login | None | Login, get JWT |
| GET | /api/v1/me | JWT | Current user + subscription |
| POST | /api/v1/api-keys | JWT | Create API key |
| GET | /api/v1/api-keys | JWT | List API keys |
| DELETE | /api/v1/api-keys/{id} | JWT | Revoke API key |
| GET | /api/v1/usage-events | JWT | Usage event history |
| POST | /api/v1/billing/tier | JWT | Change subscription tier |
| POST | /api/v1/billing/checkout | JWT | Stripe checkout URL |
| POST | /api/v1/billing/webhook | Stripe sig | Stripe webhook |
| POST | /api/v1/provenance/certificates | JWT | Create provenance cert |
| GET | /api/v1/provenance/certificates/{id} | JWT | Verify provenance cert |
| POST | /api/v1/automation/run | JWT | Run automation |
| GET | /api/v1/compliance/export | JWT | Signed compliance export |
| GET | /api/v1/analytics/summary | JWT | Usage analytics |
| GET | /api/v1/tenant | JWT | Tenant info |
| POST | /api/v1/metered-usage | API Key | Record metered usage |
| POST | /api/v1/research/unicode | API Key | Unicode generation |
| POST | /api/v1/research/report | API Key | Research report |
| GET | /api/v1/admin/users | JWT+admin | All users |
| GET | /api/v1/admin/audit-events | JWT+admin | All audit events |
| GET | /api/v1/admin/usage-summary | JWT+admin | Platform usage summary |
| GET | /api/v1/admin/compliance-exports | JWT+admin | All compliance exports |

## Commercial Model

| Tier | Monthly Quota | Unit Price | License |
|---|---|---|---|
| Free | 100 | $0.00 | SaaS |
| Starter | 10,000 | $0.0008/unit | SaaS |
| Growth | 100,000 | $0.0005/unit | SaaS |
| Enterprise | 5,000,000 | $0.0002/unit | Enterprise |
| On-Premises | 50,000,000 | $0.00 | On-prem |

## Production Deployment

1. Set `DATABASE_URL` to managed PostgreSQL
2. Generate and store secrets in secrets manager
3. Configure Stripe products and webhook
4. Build and push container images
5. Deploy with Helm or Terraform

See `PRODUCTION_READINESS.md` for the full checklist.

## Security

See `SECURITY.md` for the complete security posture.

## Documentation

- `docs/ARCHITECTURE.md` — system design and data model
- `docs/COMMERCIALIZATION.md` — revenue model and go-to-market
- `docs/RUNBOOK.md` — operational procedures
- `docs/TROUBLESHOOTING.md` — common issues and solutions
- `PROJECT_AUDIT.md` — workspace audit and quarantine log
- `UNIFICATION_PLAN.md` — phased roadmap

Copyright © 2026 Devin B. Royal. All Rights Reserved.
