Copyright © 2026 Devin B. Royal. All Rights Reserved.

# WWWW — Who, What, When, Why

## Who

**Customers:** SaaS operators, API developers, enterprise engineering teams, compliance reviewers, procurement teams.

**Operators:** Platform administrators managing users, billing, audit trails, and compliance exports.

**Buyers:** Enterprise procurement teams evaluating vendor readiness, security posture, and compliance documentation.

## What

RoyalUnifiedPlatform is a commercially viable SaaS/API platform providing:

- **Identity & Auth:** Registration, login, JWT access tokens, RBAC, admin bootstrap.
- **API Monetization:** Hashed API keys, metered usage, quota enforcement, per-tier pricing.
- **Billing:** SaaS subscription tiers (free → enterprise), Stripe checkout, webhook lifecycle, tier catalog.
- **Research Engine:** Deterministic research report generation with provenance hashing.
- **Unicode Generation:** Deterministic Unicode research output with NFKC normalization.
- **Provenance:** Cryptographically signed artifact provenance certificates with tenant isolation.
- **Compliance:** Signed audit exports, usage event history, admin-level audit log access.
- **Analytics:** Per-user usage summary, platform-wide admin usage summary.
- **Automation:** Idempotent automation engine with audit trail.
- **Dashboards:** Customer web dashboard, admin console, desktop client shell.
- **Infrastructure:** Docker Compose, Helm, Terraform, CI/CD workflow.

## When

| Mode | When to Use |
|---|---|
| Local (SQLite) | Development, testing, demonstrations |
| Docker Compose | Local integration testing, team demos |
| Kubernetes (Helm) | Staging and production deployments |
| On-prem | Enterprise customers requiring private deployment |

Use production mode after:
- PostgreSQL is configured and backed up
- Secrets are stored in a secrets manager
- TLS is terminated at ingress
- Stripe live keys are configured
- Observability (logs, traces, alerts) is active

## Why

The workspace contained 30+ fragmented projects with mixed production-readiness, committed secrets, unsafe tooling, and placeholder logic. This unified tree:

1. Converts viable capabilities into one defensible product surface.
2. Excludes unsafe, non-production, and security-risk artifacts.
3. Provides a clean, runnable, testable, and deployable platform.
4. Supports commercial SaaS, enterprise licensing, and on-prem deployment models.
5. Meets procurement-readiness requirements with security documentation, audit trails, and compliance exports.

Copyright © 2026 Devin B. Royal. All Rights Reserved.
