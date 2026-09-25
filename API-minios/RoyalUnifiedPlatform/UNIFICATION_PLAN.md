Copyright © 2026 Devin B. Royal. All Rights Reserved.

# Unification Plan

## Phase 1 — Foundation (Completed)

1. ✅ Establish `RoyalUnifiedPlatform/` as the only clean product root.
2. ✅ Promote the SaaS core from `royal_ai_revenue_platform`.
3. ✅ Rebuild core behavior as deterministic, testable production modules.
4. ✅ Add security controls: PBKDF2 passwords, short-lived JWTs, hashed API keys, RBAC, rate limiting.
5. ✅ Add metering, billing tiers, audit events, compliance export, provenance certificates, analytics, and admin APIs.
6. ✅ Add Stripe checkout URL generation and webhook handler.
7. ✅ Add public tier catalog endpoint.
8. ✅ Add API key listing and usage events listing.
9. ✅ Add admin audit events, usage summary, and compliance exports endpoints.
10. ✅ Keep app shells real: customer dashboard (full UI), admin console (full UI), desktop client shell.
11. ✅ Add Docker Compose for local execution.
12. ✅ Add Helm and Terraform scaffolds for production deployment.
13. ✅ Add CI workflow and root orchestrator commands.
14. ✅ Quarantine unsafe and non-production artifacts by exclusion and documentation.
15. ✅ 18 tests covering all critical paths — all passing.

## Phase 2 — Production Hardening (Next)

1. Migrate persistence from SQLite to managed PostgreSQL.
2. Implement Stripe subscription lifecycle webhooks (checkout.session.completed, subscription.deleted, invoice.payment_failed).
3. Add refresh token endpoint and token rotation.
4. Add SSO/SAML/OIDC for enterprise tenants.
5. Add MFA support.
6. Add tenant-scoped rate limiting.
7. Add tenant admin role (separate from platform admin).
8. Add GDPR data deletion endpoint.
9. Add OpenTelemetry distributed tracing.
10. Add centralized log aggregation integration.

## Phase 3 — Scale and Compliance

1. Extract identity, licensing, compliance, analytics, research, and automation into independently deployable services.
2. Add message bus for async exports and automation jobs.
3. Add SOC 2 Type II evidence collection.
4. Add penetration test before first enterprise customer.
5. Add enterprise license issuance with signed offline entitlements.
6. Publish API documentation and customer onboarding portal.
7. Build procurement packet: security overview, architecture, DPA, uptime target, support SLA.

## Phase 4 — Desktop and On-Prem

1. Package desktop client with Tauri or Electron.
2. Add offline license validation for on-prem deployments.
3. Add air-gapped deployment documentation.
4. Add on-prem installer and upgrade tooling.

Copyright © 2026 Devin B. Royal. All Rights Reserved.
