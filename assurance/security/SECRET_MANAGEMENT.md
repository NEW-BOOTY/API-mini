# JAVA1KIND™ Secret Management Standard

**Copyright © Devin B. Royal. All Rights Reserved.**
**Directive:** J1K-APIMINI-PERA-001 — REM-015
**Classification:** Operational Security

---

## Overview

This document is the authoritative reference for all secrets required to operate the JAVA1KIND™ API-mini platform. No actual secret values appear in this document. All secrets are stored exclusively in `.env` (git-ignored, never committed).

---

## Secret Inventory

| ID | Environment Variable | Service | Purpose | Min Length | Generation |
|----|---------------------|---------|---------|-----------|------------|
| SEC-001 | `GOVERNANCE_API_KEY` | All services | Master API key — authenticates gateway, panel, all internal calls | 24 chars | `python3 -c "import secrets; print('J1K-' + secrets.token_urlsafe(32))"` |
| SEC-002 | `JWT_SECRET` | RoyalUnifiedPlatform | JWT HS256 signing | 48 chars | `python3 -c "import secrets; print(secrets.token_urlsafe(48))"` |
| SEC-003 | `EXPORT_SIGNING_SECRET` | RoyalUnifiedPlatform | Compliance export HMAC signing | 48 chars | `python3 -c "import secrets; print(secrets.token_urlsafe(48))"` |
| SEC-004 | `ADMIN_BOOTSTRAP_PASSWORD` | RoyalUnifiedPlatform | Initial admin account | 16 chars | `python3 -c "import secrets; print('J1K-Admin-' + secrets.token_hex(8))"` |
| SEC-005 | `THREATSHIELD_API_KEY` | ThreatShield | Service-to-service auth for port 8900 | 16 chars | `python3 -c "import secrets; print(secrets.token_urlsafe(24))"` |
| SEC-006 | `ROYALTY_SECRET` | Royalty SDK | ZK-proof HMAC signing key | 32 chars | `python3 -c "import secrets; print(secrets.token_urlsafe(32))"` |
| SEC-007 | `FACTORY_ATTESTATION_KEY` | Qualification | HMAC-SHA256 attestation signing | 32 chars | `python3 -c "import secrets; print(secrets.token_urlsafe(32))"` |
| SEC-008 | `GOVERNANCE_WEBHOOK_SECRET` | Governance API | Webhook signature verification | 16 chars | `python3 -c "import secrets; print(secrets.token_urlsafe(32))"` |

---

## Startup Validation

Each service validates its required secrets at startup and **exits with a non-zero code** if:
- The secret is absent
- The secret matches a known placeholder (`REPLACE_ME`, `GENERATE_WITH_*`, etc.)
- The secret is shorter than the minimum length

Production mode (`JAVA1KIND_ENV=production`) applies stricter validation — development fallbacks are rejected.

---

## Rotation Procedure

1. Generate a new value using the generation command above
2. Update `.env` with the new value
3. Restart affected services: `bash API_SUPERVISOR.SH restart`
4. Verify all services healthy: `bash API_SUPERVISOR.SH status`
5. Document the rotation in `assurance/security/rotation_log.txt` (date only, no values)

---

## Storage Requirements

| Environment | Storage Method |
|-------------|---------------|
| Local development | `.env` file (git-ignored) |
| Production VPS | Environment variables injected by deployment system |
| CI/CD | GitHub Actions Secrets (never in workflow YAML) |
| Cloudflare | Cloudflare Tunnel credentials in `~/.cloudflared/` |

---

## Incident Response

If a secret is believed compromised:
1. Immediately rotate using the procedure above
2. Invalidate all active sessions (restart panel)
3. Review audit logs for unauthorized access
4. Document in `assurance/security/incidents/`

The credential rotation performed under REM-012 (2026-11-21) rotated all 8 platform secrets due to potential exposure on portable storage.

---

*Copyright © Devin B. Royal. All Rights Reserved.*
