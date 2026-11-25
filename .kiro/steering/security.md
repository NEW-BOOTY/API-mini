# JAVA1KIND™ Security Architecture Steering Rules

**Copyright © Devin B. Royal. All Rights Reserved.**
**Directive:** J1K-APIMINI-PERA-001 — Permanent Engineering Invariants

---

## MANDATORY: Before modifying any of these components, run the associated regression tests first.

### Authentication & Authorization
- **INV-001**: No privileged credential may appear in HTML, meta tags, JS bundles, or any browser-accessible content. `panel.py` must never inject `GOVERNANCE_API_KEY` or any secret into page content.
- **INV-002**: All services must reject startup when required secrets are absent, too short (<24 chars), or match known placeholders.
- **INV-003**: `Sovereign.enforce()` decorator MUST call the full auth+trust+policy pipeline. Never let it execute the wrapped function without successful authorization. Regression: `test_rem007.py`.
- **INV-004**: ThreatShield unavailability (timeout, connection error) is NEVER a safe score. It must be logged as ASSESSMENT_UNAVAILABLE and handled per `THREATSHIELD_REQUIRED` policy.

### Secret Management
- Never hardcode secrets or fallback credentials in source code for production use.
- `ROYALTY_SECRET` fallback string must include `NOT-FOR-PRODUCTION` to prevent accidental production use.
- When rotating secrets, update `.env` only — never commit secrets to git.
- Run `grep -r "GOVERNANCE_API_KEY=" --include="*.py" --include="*.ts" . | grep -v "os.getenv\|process.env\|environ"` before any commit touching auth code.

### Cryptography
- Use `hmac.compare_digest` for all constant-time comparisons — never `==` or `!=` on secret values.
- ZK-proof tokens must use the `X-Royalty-Proof` header, not `Authorization: Bearer`.
- KEM encapsulate/decapsulate must produce the same shared secret — verified by `test_royalty_gateway_integration.py::TestKEM::test_encapsulate_decapsulate_agree_on_shared_secret`.

### Control Panel
- Login is session-cookie based (HttpOnly, SameSite=Strict). No key in HTML. No `X-Panel-Key` header auth.
- CSP must remain `script-src 'self'` — no `unsafe-inline`. All JS must be in `/static/app.js`.
- Unauthenticated `/api/session` must return 401. Run `test_rem001.py` after any panel auth changes.

### ThreatShield
- Gateway must pass `X-API-Key: $THREATSHIELD_API_KEY` on all ThreatShield calls.
- Timeout: `THREATSHIELD_TIMEOUT_MS` env var, default 3000ms. Never hardcode.
- ThreatShield binds `127.0.0.1` only — never `0.0.0.0`.

### Autonomous Launcher
- `java1kind_autonomous.sh` must run `_preflight_check()` before any service operation.
- Must use `flock` to prevent concurrent instances.
- Must have SIGTERM handler for graceful shutdown.

### Database
- Gateway calls `_init_db()` at startup — schema must exist before first request.
- Never rely on another service to have created required tables.

---

*These rules are enforced through executable tests in `assurance/regression/` and CI gates.*
*Copyright © Devin B. Royal. All Rights Reserved.*
