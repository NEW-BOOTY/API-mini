# JAVA1KIND™ Operator Control Panel — PLAN.md (scope contract)

Copyright © Devin B. Royal. All Rights Reserved.

This is the **operator dashboard for the entire JAVA1KIND™ API-mini platform**.
It wraps 6 existing capabilities and doubles as a customer-demonstration tool
(proof that claims are true). It does **not** rebuild any target service.

## Target services (all pre-existing; not modified)
| # | Capability | Target | Backend used by panel |
|---|------------|--------|-----------------------|
| 1 | Platform lifecycle | `API_SUPERVISOR.SH {start|stop|restart|status|heal}` | subprocess (allowlisted) |
| 2 | API generation + qualification | `API_DESIGNER.SH`, `api_engineer.sh`, `tools/qualification/qualify_worker.py` | subprocess (allowlisted) |
| 3 | Gateway + ThreatShield demo | stdlib zero-trust gateway `services/api_gateway/gateway.py` on **:8787** | HTTP client to :8787 (Bearer + X-API-Key) |
| 4 | Royalty SDK Node.js | `services/royalty_sdk/node` (`dist/cjs/cli.js`) | subprocess (allowlisted) |
| 5 | Royalty SDK Python | `services/royalty_sdk/python` (`java1kind_royalty`) | subprocess running a panel-provided demo script |
| 6 | Proof panel | `governance_api` :8090 (read endpoints), `factory.db.audit_chain`, `.factory_state/attestations/`, `release_evidence/` | HTTP to :8090 (X-API-Key) + read-only SQLite + filesystem reads |
| 7 | Customer API delivery guide | static content + `tools/qualification/inventory.py` status | filesystem reads |

## Architecture (per operator request)
- **Runtime:** Python 3.13 stdlib `http.server.ThreadingHTTPServer` — no framework.
- **Bind:** `127.0.0.1:8099` (localhost only). Refuses to bind elsewhere.
- **Panel auth:** reuse `GOVERNANCE_API_KEY` from `.env`; constant-time compare;
  **fail-closed** if unset. Browser holds the key in `sessionStorage` and sends it
  as the `X-Panel-Key` header on every API call. The panel server is the only thing
  that talks to backends, using the key loaded from env at startup — the browser
  never sends the key to a raw backend (proxy model).
- **CSP:** `default-src 'self'; img-src 'self' data:; connect-src 'self';
  frame-ancestors 'none'; base-uri 'none'` — no inline scripts; all JS external.
- **Subprocess safety:** every subprocess uses an explicit argv list (never
  `shell=True`), with command and argument allowlists. No user-controlled string
  ever reaches a shell.
- **Real-time logs:** Server-Sent Events on `/api/stream/logs`.
- **Output dir:** `services/control_panel/`.

## Resources exposed & actions
- **Lifecycle (read + admin):** status of 6 services (from pid files + supervisor);
  start/stop/restart/heal via `API_SUPERVISOR.SH`. stop/restart are
  confirm-gated (step-up: `{confirm:true}`).
- **Generation (admin):** run `API_DESIGNER.SH` with `GENERATE_COUNT` (1–5,
  int-validated) then `api_engineer.sh` (`API_FACTORY_ONCE=1`). Streamed logs.
- **Qualification (admin):** run `qualify_worker.py --all` or `qualify_worker.py <dir>`
  (dir validated against `^[A-Za-z0-9_.\-/]{1,128}$`). Streamed logs.
- **Gateway demo (admin + read):** start/stop the **demo gateway on :8787**
  (panel-managed child of `services/api_gateway/gateway.py`, env
  `GATEWAY_UPSTREAM_PORT=8090`); send benign / SQLi / XSS / no-auth probes to :8787
  and show the real status + masked body; read `audit_chain` (read-only) and
  verify the SHA-256 hash chain in-panel.
- **Royalty Python (admin):** run a panel-provided demo subprocess that exercises
  `Sovereign.enforce()`, `protect()` (PII encryption), `verify_chain()`,
  `generate_zk_proof()`, AES round-trip, KEM key agreement, and ZK verify.
- **Royalty Node (admin):** run `node dist/cjs/cli.js generate-proof --identity <id>`
  (identity validated) and `audit --verify`; show status.
- **Proof panel (read):** platform test counts (parsed from
  `release_evidence/FINAL_PRODUCTION_QUALIFICATION.md`), qualification
  summary/latest (via governance :8090), attestation evidence + HMAC verification,
  gateway audit-chain integrity, ThreatShield status.
- **Delivery guide (read):** the 6-step customer API delivery workflow.
- **Panel audit log (read, admin):** tamper-evident chain of every state-changing
  panel action.

## Roles
The operator's architecture is **single shared-key auth** (one `GOVERNANCE_API_KEY`),
not multi-user RBAC. The panel honors that: one authenticated principal ("operator").
This is a documented deviation from the system prompt's RBAC default; it matches
the operator's explicit design. Destructive actions (stop/restart/gateway-stop)
require an explicit `confirm:true` step-up in the UI.

## Ports / URLs
- Panel: `http://127.0.0.1:8099`
- Demo gateway (started by panel): `http://127.0.0.1:8787` (stdlib zero-trust)
- Governance evidence: `http://127.0.0.1:8090` (X-API-Key)
- ThreatShield: `http://127.0.0.1:8900`
- (Platform gateway managed by supervisor on :8000 is surfaced in lifecycle only.)

## Security checklist (§4 mapping)
- [x] Auth: single shared key, constant-time compare, fail-closed if unset.
- [x] CSRF: mutations require custom `X-Panel-Key` header + `application/json`
      content-type; no CORS enabled (cross-origin blocked). Documented.
- [x] XSS/CSP: stdlib sends strict CSP; no inline scripts; no `|safe`-style
      interpolation (Python-side JSON encoding; HTML is static).
- [x] SQLi: panel uses parameterized sqlite3 queries only; no string interpolation.
- [x] Headers on every response: nosniff, frame-deny, no-referrer,
      restrictive Permissions-Policy, CSP.
- [x] No-leak: errors return a correlation ID only; full detail server-side.
- [x] Subprocess safety: explicit argv, allowlists, never `shell=True`.
- [x] Least privilege: read-mostly; backends reached via authenticated channels;
      no direct DB writes; the only direct DB access is a **read-only** query of
      `factory.db.audit_chain` for evidence display (explicitly requested by the
      operator and the `factory audit verify` CLI path is currently broken).
- [x] Audit: panel-local tamper-evident audit chain (SHA-256 linked) of every
      state-changing action.
- [x] Dependencies: panel is stdlib-only (`requirements.txt` empty/notes);
      `pip-audit` run in verification.

## What this panel does NOT do
- No direct DB writes; no bypassing authenticated channels for control paths.
- No modification of any target service. No new framework introduced.
- Does not expose the raw key to the browser's backend calls (panel proxies).
- Does not run un-allowlisted commands or pass user strings to a shell.
