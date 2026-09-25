# SYSTEM ARCHITECTURE
**Copyright © 2026 Devin B. Royal. All Rights Reserved.**
**Version:** 1.0.0
**Date:** 2026-09-24

---

## 1. PLATFORM OVERVIEW

The JAVA1KIND™ ecosystem is a sovereign, vertically-integrated software production and security platform. It spans 15 subsystems across five architectural planes.

```
┌─────────────────────────────────────────────────────────────────────────┐
│              COMMERCIAL SERVICE PLANE                                    │
│  RoyalUnifiedPlatform (SaaS Portal) · Provenance API · Marketplace     │
│  Stripe Billing · Customer Dashboard · Admin Console                   │
└────────────────────────────┬────────────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────────────┐
│              SECURITY PLANE                                              │
│  Aura-7 Cipher Suite · UPRS · ThreatShield · RoyalSecureAI            │
│  ZKP Identity · Gossip P2P · HSM Integration                          │
└────────────────────────────┬────────────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────────────┐
│              CONTROL PLANE                                               │
│  API Factory / SPOS · Governance API (8765) · API Gateway (8787)       │
│  Royalty Specification · Registry · Attestation · Compliance Export    │
└────────────────────────────┬────────────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────────────┐
│              AI PROCESSING PLANE                                         │
│  UCP (7 layers) · Quantum SaaS · Polyglot Algo Suite                  │
│  Λ-RPM Mathematics · ThreatShield NLP/UBA · RoyalSecureAI ML          │
└────────────────────────────┬────────────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────────────┐
│              DATA PLANE                                                  │
│  RoyalOS (x86_64 target) · SQLite/PostgreSQL · SBOM · Provenance       │
│  Audit Trail · Metering JSONL · Billing JSONL                          │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 2. SERVICE BOUNDARIES AND PORTS

| Service | Port | Protocol | Auth | Purpose |
|---------|------|----------|------|---------|
| SPOS Dashboard / Governance API | 8765 | HTTP (→HTTPS) | API Key (HMAC-SHA256) | Control plane: modules, registry, billing, marketplace |
| API Gateway | 8787 | HTTP (→HTTPS) | HMAC-SHA256 per request | Zero-trust ingress, WAF, rate limiting, audit |
| RoyalUnifiedPlatform | 8000 | HTTP (→HTTPS) | JWT Bearer + API Key | Customer SaaS portal |
| Provenance API | 8080 | HTTP (→HTTPS) | BLOCKED_EXTERNAL (auth not yet wired) | Artifact provenance registration |
| UPRS | 8100 | HTTP | Service token | Risk scoring and attestation |
| UCP API (local dev only) | 8200 | HTTP | NONE (local only) | Simulation and proof execution |
| ThreatShield | CLI/JAR | stdin/stdout | N/A (local process) | Threat detection pipeline |

---

## 3. REQUEST FLOW — AUTHENTICATED API PRODUCTION JOB

```
Customer Browser/Client
    │  POST /api/v1/billing/checkout   (JWT Bearer)
    ▼
RoyalUnifiedPlatform (8000)
    │  Stripe checkout.session.create
    ▼
Stripe (external)  ──webhook──▶  POST /api/v1/billing/webhook
    │                                  Verify Stripe-Signature header
    │                                  Provision tenant on verified event
    ▼
Governance API (8765)
    │  Register tenant + API key
    ▼
Customer makes API request with X-API-Key header
    │
    ▼
API Gateway (8787)
    ├─ HMAC-SHA256 auth verification
    ├─ WAF: SQL injection / XSS / RCE pattern check
    ├─ JSON validation (POST/PUT/PATCH)
    ├─ Rate limiting: 120/min per client+tenant
    ├─ Audit log entry (chained SHA-256)
    │  [FUTURE: ThreatShield NLP+UBA scoring here]
    │  [FUTURE: UPRS policy evaluation here]
    ▼
Governance API (8765) — upstream
    │  Execute authorized action
    │  Meter usage event → .factory_state/metering/TENANT.jsonl
    ▼
API Factory (SPOS)
    │  factory generate api / productize / attest
    │  Generate SBOM (CycloneDX)
    │  Sign attestation (HMAC-SHA256)
    ▼
Provenance API (8080)
    │  Register artifact with cryptographic token
    ▼
Customer receives artifact + provenance token + attestation
```

---

## 4. TENANT IDENTIFICATION CONVENTION

All tenant-scoped resources use the following identifiers:

```
organization_id: UUID v4 (e.g., "org_550e8400-e29b-41d4-a716-446655440000")
api_key_prefix:  rup_live_<14-char-random>
api_key_hash:    SHA-256(raw_api_key)     [stored, never raw key]
jwt_sub:         user_id (UUID)
jwt_iss:         "royal-unified-platform"
jwt_aud:         "royal-unified-platform-customers"
```

---

## 5. AUTHENTICATION AND AUTHORIZATION CONVENTIONS

| Layer | Mechanism | Implementation |
|-------|-----------|----------------|
| Customer auth (RUP) | JWT HS256 + PBKDF2-SHA256 (390K iterations) | `security.py` |
| API key auth (RUP) | SHA-256 hash comparison (constant-time) | `security.py` |
| Gateway auth | HMAC-SHA256 per-request | `gateway.py` |
| Governance API auth | API key header | `server.py` |
| UPRS attestation | Ed25519 signed envelopes | `provenance.py` |
| Export signing | HMAC-SHA256 | `security.py` |

---

## 6. API VERSIONING CONVENTION

All APIs use path-based versioning: `/api/v1/...`

Breaking changes increment the major version: `/api/v2/...`

The factory-generated APIs use timestamp-suffix namespacing for collision prevention.

---

## 7. ERROR RESPONSE CONVENTION

All services return structured JSON errors:

```json
{
  "detail": "Human-readable error message",
  "status_code": 422,
  "request_id": "req_550e8400..."
}
```

Sensitive internals are masked at the gateway layer. Stack traces never returned to clients.

---

## 8. HEALTH AND READINESS CONVENTIONS

| Endpoint | Returns | Service |
|----------|---------|---------|
| `GET /api/v1/health` | `{"status":"ok","version":"..."}` | RoyalUnifiedPlatform |
| `GET /api/v1/ready` | `{"ready":true,"db":"ok"}` | RoyalUnifiedPlatform |
| `GET /health` | `{"status":"ok"}` | Governance API |
| `GET /healthz` | `{"status":"ok"}` | UPRS |
| `GET /readiness` | `{"ready":true}` | UPRS |

---

## 9. RATE LIMITING CONVENTION

Default: **120 requests per minute** per authenticated identity.

Gateway enforces additional per-IP + per-tenant rate limiting.

UPRS endpoint: rate limiting `BLOCKED_EXTERNAL` (not yet configured).

---

## 10. SECRETS MANAGEMENT CONVENTION

**Development:** `.env` file (never committed to git)
**Staging:** Environment variables injected by CI/CD
**Production:** External secrets manager (Vault, AWS Secrets Manager, GCP Secret Manager)

Required secrets per service:
```
RoyalUnifiedPlatform:  JWT_SECRET, EXPORT_SIGNING_SECRET, STRIPE_SECRET_KEY, STRIPE_WEBHOOK_SECRET, DATABASE_URL
API Gateway:           GATEWAY_AUTH_KEY
Governance API:        GOVERNANCE_API_KEY, FACTORY_ATTESTATION_KEY
UPRS:                  POSTGRES_DSN, REDIS_URL, PROVENANCE_PRIVATE_KEY_PATH
Provenance API:        POSTGRES_PASSWORD, JWT_SECRET
```

---

## 11. DISTRIBUTED TRACING AND OBSERVABILITY

| Signal | Implementation |
|--------|---------------|
| Request ID | `x-request-id` header (auto-generated UUID if absent) |
| Prometheus metrics | `REQUEST_COUNTER`, `REQUEST_LATENCY` on RoyalUnifiedPlatform |
| Audit trail | Chained SHA-256 events in `services/api_gateway/audit_log.jsonl` |
| Governance events | SQLite `audit_events` table |
| Metering | JSONL per tenant in `.factory_state/metering/` |

**Missing:** OpenTelemetry tracing not implemented across service boundaries.

---

## 12. DATABASE SCHEMA SUMMARY

### RoyalUnifiedPlatform (SQLite/PostgreSQL)
```
organizations     (id, name, plan, created_at)
users             (id, org_id, email, password_hash, role, created_at)
subscriptions     (id, org_id, tier, quota, price_per_unit, created_at)
api_keys          (id, org_id, user_id, name, key_hash, active, created_at)
usage_events      (id, org_id, user_id, subject, units, created_at)
audit_events      (id, org_id, user_id, action, detail, created_at)
provenance_records(id, org_id, artifact_id, hash, certificate, created_at)
compliance_exports(id, org_id, payload, signature, created_at)
```

### Provenance API (PostgreSQL)
```
artifacts          (artifact_id TEXT PK, metadata JSONB, created_at)
provenance_tokens  (id SERIAL, artifact_id FK, token TEXT UNIQUE, created_at)
brands             (id SERIAL, artifact_id FK, brand_name TEXT, created_at)
```

### UPRS (PostgreSQL)
```
attestations       (id, asset_json, policy_ids, risk_score, decision, signature, created_at)
policies           (id, name, rules_json, version, active, created_at)
```

### Factory State (SQLite)
```
.factory_state/factory.db  — marketplace, tenants, billing, metering
```

---

## 13. KNOWN INTEGRATION GAPS (RELEASE BLOCKERS)

| Gap | Severity | Blocks |
|-----|----------|--------|
| ThreatShield not wired to Gateway | HIGH | Production security scoring |
| UPRS not invoked by Gateway | HIGH | Policy enforcement at ingress |
| Provenance API has no authentication | CRITICAL | Any external exposure |
| UCP API has no authentication | CRITICAL | Any external exposure |
| Royalty Specification SDK not built | HIGH | Customer-facing SDK delivery |
| Aura-7 cryptographic audit not complete | HIGH | Crypto layer production release |
| No OpenTelemetry distributed tracing | MEDIUM | Full observability |
