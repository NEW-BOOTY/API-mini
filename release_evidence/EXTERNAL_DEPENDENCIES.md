# EXTERNAL DEPENDENCIES
**Copyright © 2026 Devin B. Royal. All Rights Reserved.**
**Version:** 1.0.0
**Date:** 2026-09-24

This document lists every external dependency, infrastructure requirement, or third-party certification that must be satisfied before specific subsystems can be declared PRODUCTION_READY.

---

## EXT-001: Java 17 JDK
**Type:** Build environment
**Required by:** Aura-7 Cipher (test suite), ThreatShield (compilation), Quantum SaaS (compilation), Royal API Suite (Spring Boot)
**Impact if absent:** Cannot compile or run Java tests. Source code verified but binaries not built in this session.
**Resolution:** Install OpenJDK 17 (`brew install openjdk@17` or SDKMAN `sdk install java 17.0.11-tem`)
**Effort:** 15 minutes

## EXT-002: Independent Cryptographic Audit — Aura-7
**Type:** Third-party certification
**Required by:** Any production deployment of Aura-7 as a primary cipher
**Recommended providers:** Trail of Bits, NCC Group, Kudelski Security, INRIA
**Estimated cost:** $25,000–$75,000
**Estimated duration:** 6–12 weeks
**Note:** The AES-256-GCM inner layer is independently secure regardless of Aura-7 audit result. The audit is required specifically for the Aura-7-only modes and for marketing Aura-7 as a security feature.

## EXT-003: PostgreSQL 15+
**Type:** Infrastructure
**Required by:** UPRS (risk scoring persistence), Provenance API (artifact storage), RoyalUnifiedPlatform production (SQLite acceptable for pilot)
**Options:**
- Managed: AWS RDS, Google Cloud SQL, Supabase, Neon
- Self-hosted: PostgreSQL 15 Docker container
**Estimated cost:** $0–$50/month (managed, small tier)
**Effort:** 1–2 hours to provision and configure

## EXT-004: Redis 7+
**Type:** Infrastructure
**Required by:** UPRS worker queue
**Options:**
- Managed: AWS ElastiCache, Upstash Redis
- Self-hosted: Redis 7 Docker container
**Estimated cost:** $0–$15/month
**Effort:** 30 minutes

## EXT-005: Stripe Account with Test Mode Keys
**Type:** Third-party payment processor
**Required by:** RoyalUnifiedPlatform billing flow (checkout, webhooks, subscription management)
**Setup required:**
1. Create Stripe account at stripe.com
2. Generate test secret key (`sk_test_...`)
3. Configure webhook endpoint + webhook secret (`whsec_...`)
4. Create Price objects for each tier
**Estimated cost:** $0 for test mode; 2.9% + $0.30 per transaction in production
**Effort:** 2–4 hours

## EXT-006: Stripe Live Mode Authorization
**Type:** Business authorization from Devin B. Royal
**Required by:** Activating live billing (real customer charges)
**Requirement:** Explicit written authorization required before activating Stripe live keys
**Current status:** BLOCKED — must not activate without explicit authorization

## EXT-007: TLS Certificate / Domain
**Type:** Infrastructure
**Required by:** All externally-exposed services (RoyalUnifiedPlatform, API Gateway, Provenance API)
**Options:**
- Let's Encrypt (free, automated via Certbot or Caddy)
- AWS ACM (free with load balancer)
**Effort:** 1–2 hours to configure reverse proxy with TLS

## EXT-008: Go Toolchain
**Type:** Build environment
**Required by:** Polyglot Suite Algo2 (priority engine) compilation and testing
**Resolution:** `brew install go` or download from go.dev
**Effort:** 10 minutes

## EXT-009: Linux Build Environment
**Type:** Platform
**Required by:** RoyalOS reproducible build (requires GCC, mkinitramfs, GRUB2, xorriso, binutils)
**Options:**
- Linux VM (UTM/Parallels on macOS)
- GitHub Actions runner (ubuntu-latest)
- Docker container (ubuntu:24.04)
**Effort:** 30 minutes to provision

## EXT-010: Mathematical Peer Review — Λ-RPM
**Type:** Academic validation
**Required by:** Any claim that Λ-RPM constitutes a proof or near-proof of the Riemann Hypothesis, or that it provides a cryptographically secure entropy source
**Recommended path:** Submit to arXiv, engage number theory researchers
**Note:** Numerical observations do not constitute proof. Marketing must accurately represent current status as "numerical evidence and mathematical framework."

## EXT-011: OIDC/Identity Provider
**Type:** Infrastructure
**Required by:** Enterprise SSO integration (SAML/OIDC) for RoyalUnifiedPlatform enterprise customers
**Options:** Keycloak (self-hosted), Auth0, Okta, AWS Cognito
**Current status:** Not required for initial pilot (JWT-only is sufficient for early customers)

## EXT-012: Compliance Certifications (SOC 2, HIPAA, FedRAMP)
**Type:** Third-party certification
**Required by:** Any regulated enterprise customer (healthcare, finance, government)
**Estimated cost:** SOC 2 Type II: $30,000–$100,000; HIPAA assessment: $10,000–$30,000; FedRAMP: $1,000,000+
**Note:** The platform has architectural support for these frameworks (UPRS, audit trail, encryption). Certification requires external auditor engagement and is a multi-month process.
**Current status:** BLOCKED_EXTERNAL for all certifications

## EXT-013: Object Storage (S3-Compatible)
**Type:** Infrastructure
**Required by:** Long-term artifact storage (generated APIs, release tarballs, SBOMs)
**Options:** AWS S3, Cloudflare R2, MinIO (self-hosted), BackBlaze B2
**Current status:** Local filesystem used (sufficient for pilot)

---

## SUMMARY TABLE

| ID | Dependency | Cost | Time | Blocks |
|----|-----------|------|------|--------|
| EXT-001 | Java 17 JDK | Free | 15 min | Aura-7, ThreatShield, Quantum |
| EXT-002 | Crypto audit (Aura-7) | $25K–$75K | 6–12 wk | Aura-7 production |
| EXT-003 | PostgreSQL 15 | $0–$50/mo | 1–2 hr | UPRS, Provenance, RUP prod |
| EXT-004 | Redis 7 | $0–$15/mo | 30 min | UPRS worker |
| EXT-005 | Stripe test keys | Free | 2–4 hr | RUP billing |
| EXT-006 | Stripe live authorization | Free (authorization) | — | Live billing |
| EXT-007 | TLS certificate + domain | $0–$20/yr | 1–2 hr | External exposure |
| EXT-008 | Go toolchain | Free | 10 min | Algo2 |
| EXT-009 | Linux build env | Free | 30 min | RoyalOS |
| EXT-010 | Λ-RPM peer review | $0–$5K | 3–12 mo | Mathematical claims |
| EXT-011 | OIDC provider | $0–$500/mo | 2–8 hr | Enterprise SSO |
| EXT-012 | Compliance certifications | $30K–$1M+ | 3–18 mo | Regulated customers |
| EXT-013 | Object storage | $1–$50/mo | 1 hr | Long-term artifact storage |
