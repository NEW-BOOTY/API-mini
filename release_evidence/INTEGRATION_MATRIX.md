# INTEGRATION MATRIX
**Copyright © 2026 Devin B. Royal. All Rights Reserved.**
**Version:** 1.0.0
**Date:** 2026-09-24

This matrix shows which subsystems communicate with, depend on, or feed data to other subsystems.

---

## INTEGRATION STATUS LEGEND
| Symbol | Meaning |
|--------|---------|
| ✅ | Integrated and tested |
| ⚠️ | Partially integrated / integration path exists but not fully wired |
| ❌ | Not integrated (gap identified) |
| 📋 | Specified / documented but not implemented |
| N/A | Not applicable |

---

## INTEGRATION MATRIX

| Consumer \ Provider | Factory/SPOS | RoyalUnifiedPlatform | API Gateway | Governance API | ThreatShield | UPRS | Provenance API | UCP | RoyalSecureAI | Aura-7 | Polyglot Suite |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **Factory/SPOS** | — | N/A | ✅ proxies to GovernanceAPI | ✅ primary data store | ❌ not wired | ⚠️ planned | ⚠️ planned | ❌ | N/A | N/A | ✅ packages algos |
| **RoyalUnifiedPlatform** | ⚠️ planned | — | N/A | ⚠️ planned | ❌ | ⚠️ planned | ⚠️ planned | ❌ | N/A | N/A | N/A |
| **API Gateway (8787)** | N/A | N/A | — | ✅ forwards requests | ❌ not wired | ❌ not wired | N/A | N/A | ❌ | N/A | N/A |
| **Governance API (8765)** | ✅ | N/A | ✅ receives forwarded requests | — | ❌ | N/A | N/A | N/A | N/A | N/A | N/A |
| **ThreatShield** | N/A | N/A | ❌ should receive requests | N/A | — | N/A | N/A | N/A | ⚠️ anomaly detector overlap | N/A | N/A |
| **UPRS** | ⚠️ compliance export | ⚠️ planned | ❌ should enforce policies | N/A | N/A | — | N/A | N/A | N/A | N/A | N/A |
| **Provenance API** | ⚠️ planned | ✅ internal provenance (RUP has its own) | N/A | N/A | N/A | N/A | — | N/A | N/A | N/A | N/A |
| **UCP** | ❌ | N/A | N/A | N/A | N/A | ⚠️ trust layer overlap | N/A | — | ❌ | N/A | N/A |
| **RoyalSecureAI** | ⚠️ packaged by factory | N/A | N/A | N/A | ⚠️ anomaly detector feeds | ⚠️ risk scoring inputs | N/A | N/A | — | N/A | N/A |
| **Aura-7** | N/A | 📋 specified | 📋 specified | N/A | N/A | ✅ Ed25519 signing | N/A | N/A | N/A | — | N/A |
| **Quantum SaaS** | ⚠️ packaged | ⚠️ planned marketplace | N/A | N/A | N/A | N/A | N/A | ⚠️ compute abstraction | N/A | N/A | N/A |
| **Λ-RPM** | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | 📋 entropy concept | N/A |
| **RoyalOS** | ✅ deployment target | ✅ runs on | ✅ runs on | ✅ runs on | ✅ runs on | ✅ runs on | ✅ runs on | ✅ runs on | ✅ runs on | N/A | N/A |
| **MIMIC/Pentest** | ⚠️ adversarial validation | ⚠️ tests | ⚠️ tests | ⚠️ tests | N/A | N/A | N/A | N/A | N/A | N/A | N/A |

---

## CRITICAL INTEGRATION GAPS

### GAP-001: ThreatShield → API Gateway [HIGH PRIORITY]
**Current state:** ThreatShield operates as a standalone CLI/JAR. API Gateway has no scoring hook.
**Required integration:**
1. Wrap ThreatShield as HTTP microservice (POST `/score`, returns risk JSON)
2. API Gateway calls ThreatShield before forwarding request to upstream
3. If score > threshold: block or flag request
4. Circuit breaker: if ThreatShield unavailable, configurable fail-open/fail-closed policy
**Effort:** 2–3 weeks (Java 17 required for ThreatShield HTTP wrapper)
**Impact:** Enables runtime threat detection on all API traffic

### GAP-002: UPRS → API Gateway [HIGH PRIORITY]
**Current state:** UPRS runs as standalone FastAPI service. Gateway has no policy evaluation hook.
**Required integration:**
1. Gateway extracts tenant ID from API key
2. Gateway calls UPRS `/risk/score-and-enforce` with request context
3. UPRS returns allow/deny decision with Ed25519 signed attestation
4. Gateway enforces decision, logs attestation hash in audit chain
**Effort:** 1–2 weeks
**Impact:** Cryptographic policy enforcement at ingress

### GAP-003: Provenance API → Factory Pipeline [MEDIUM PRIORITY]
**Current state:** Factory generates artifacts and signs them locally. Provenance API is a separate service.
**Required integration:**
1. After `factory attest`, call `POST /api/registerArtifact` with artifact ID + metadata
2. Store provenance token in attestation record
3. Customer receives provenance token with their product package
**Effort:** 1 week (after Provenance API auth is implemented)
**Impact:** Every Factory-generated product gets external provenance record

### GAP-004: RoyalUnifiedPlatform → Factory/SPOS [MEDIUM PRIORITY]
**Current state:** RUP is an independent SaaS platform. Factory is a separate system.
**Required integration:**
1. RUP webhook: on subscription.created → call Factory to provision customer's namespace
2. Customer's API keys scoped to Factory-generated products
3. Usage events from Factory metering → RUP usage tracking
**Effort:** 2–3 weeks
**Impact:** Single customer journey from purchase to product delivery

---

## CURRENTLY WORKING INTEGRATIONS

### Integration A: API Gateway → Governance API [VERIFIED]
- Gateway (8787) proxies authenticated requests to Governance API (8765)
- HMAC-SHA256 auth verified at gateway
- Audit chain maintained in gateway log

### Integration B: Factory Scan → Registry [VERIFIED]
- `factory_scan.sh` scans active + generated code
- Polyglot registry (`polyglot_registry.json`) deduplicated
- Attestation records written to `.factory_state/attestations/`

### Integration C: UPRS → Ed25519 Attestation [VERIFIED (code reviewed)]
- UPRS `provenance.py` signs risk assessments with Ed25519
- Attestation v2 envelope: payload digest → signing envelope → signature
- 7-step verification protocol implemented

### Integration D: RoyalUnifiedPlatform → Stripe (stub) [VERIFIED via tests]
- `billing.py` calls `stripe.checkout.Session.create()`
- Webhook handler parses `checkout.session.completed` events
- Stub verified to function with empty Stripe keys (returns placeholder URL)
- Full integration requires live Stripe keys (EXT-005)
