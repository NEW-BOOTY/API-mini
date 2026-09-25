Copyright © 2026 Devin B. Royal. All Rights Reserved.

# Security

## Implemented Controls

### Authentication
- PBKDF2-HMAC-SHA256 password hashing with per-user random salt (390,000 iterations — NIST SP 800-132 compliant).
- Short-lived JWT access tokens (15 minutes default) with issuer and audience validation.
- JWT secrets must be 32+ characters; validated at startup.
- Hashed API keys (SHA-256); raw keys returned only once at creation time.

### Authorization
- Role-based access control: `admin` and `customer` roles.
- Least-privilege default: all new users receive `customer` role.
- Admin endpoints enforce `admin` role; return 403 for unauthorized access.
- Tenant isolation: usage events, audit events, provenance records, and compliance exports are scoped to tenant ID.

### API Security
- Rate limiting: 120 requests/minute per IP (configurable via `RATE_LIMIT`).
- Request IDs on all requests and error responses.
- Structured JSON error responses (no stack traces in production).
- Input validation via Pydantic with strict field constraints.
- CORS restricted to configured origins.

### Audit & Compliance
- Audit logging for: registration, login, API key creation/revocation, billing tier changes, automation runs, provenance certificate creation, compliance exports, Stripe webhook events.
- Compliance exports are HMAC-SHA256 signed with `EXPORT_SIGNING_SECRET`.
- Provenance certificates include artifact ID, metadata hash, issued timestamp, and HMAC signature.

### Infrastructure
- TLS-ready: terminate TLS at ingress, load balancer, or service mesh. Do not run HTTP in production.
- Secrets-manager-ready: all secrets injected via environment variables. No secrets in code or config files.
- Docker containers run as non-root (Python base image default).
- Production Docker Compose uses `read_only: true`, `no-new-privileges: true`, and `cap_drop: ALL`.

### Scanning
- Secret scanning: `./royal_platform_build.sh --security-scan` scans for private key patterns, AWS key patterns, and hardcoded password patterns.
- Dependency scanning: `pip-audit` against pinned `requirements-prod.txt`.
- Static analysis: `bandit` against all application source.

## Security Boundaries

| Boundary | Control |
|---|---|
| Password storage | PBKDF2-HMAC-SHA256, per-user salt |
| API key storage | SHA-256 hash only; raw key never stored |
| JWT signing | HS256 with 32+ char secret |
| Export signing | HMAC-SHA256 with separate signing secret |
| Tenant data isolation | Tenant ID scoped queries |
| Admin access | Role check on every admin endpoint |
| Rate limiting | Per-IP, configurable |
| Secret storage | Environment variables / secrets manager |

## Quarantined Security Risks

The following were found in the workspace and excluded from the platform:

- `SecurityBypassTool.java` — disables OS firewall and antivirus, implements privilege escalation. Not promoted.
- `MIMIC/` tools — HTTP clients targeting real Google Admin URLs with write operations. Not promoted.
- `SimulatedGrayKey.py` — device extraction simulator. Not promoted.
- `AuthFramework.java` / `auth_framework.py` — hardcoded credentials. Not promoted.
- `enterprise_automation_filled/ssh.key` — committed SSH private key. Rotate immediately if real.
- `toolkit-suite/certs/` — committed private keys and certificates. Rotate immediately if real.

## Reporting Security Issues

Contact: Devin B. Royal  
Do not open public issues for security vulnerabilities.

## Do Not Commit

- `.env` files
- Private keys (`.pem`, `.key`, `.p12`, `.pfx`)
- Certificates with private material
- Database files (`.db`, `.sqlite`)
- Log files
- Compiled artifacts
- Backup folders

Copyright © 2026 Devin B. Royal. All Rights Reserved.
