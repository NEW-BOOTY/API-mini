# JAVA1KIND™ Operator Control Panel

Copyright © Devin B. Royal. All Rights Reserved.

A localhost-only operator dashboard for the entire **JAVA1KIND™ API-mini** platform. It wraps
six existing capabilities, executes real commands against real services, and doubles as a
customer-demonstration tool (proof that claims are true). It does **not** rebuild any service.

Built with Python 3 standard library only (`http.server`) — no framework, no build step.

---

## What this panel manages / talks to

| Capability | Target | Channel the panel uses |
|---|---|---|
| Platform lifecycle | `API_SUPERVISOR.SH {start\|stop\|restart\|status\|heal}` | subprocess (allowlisted argv) |
| API generation + qualification | `API_DESIGNER.SH`, `api_engineer.sh`, `tools/qualification/qualify_worker.py` | subprocess (allowlisted argv) |
| Gateway + ThreatShield demo | stdlib zero-trust gateway `services/api_gateway/gateway.py` on **:8787** | HTTP to :8787 (Bearer + X-API-Key); panel starts/stops a panel-managed instance |
| Royalty SDK Node.js | `services/royalty_sdk/node` (`dist/cjs/cli.js`) | subprocess (allowlisted argv) |
| Royalty SDK Python | `services/royalty_sdk/python` (`java1kind_royalty`) | subprocess running a panel-provided demo script |
| Proof panel | `governance_api` :8090, `factory.db.audit_chain`, `.factory_state/attestations/`, `release_evidence/` | authenticated GET to :8090 (X-API-Key) + read-only SQLite + filesystem reads |

The panel brokers every backend call with the key loaded from the environment at startup; the
browser never sends the key to a raw backend.

## Prerequisites

- Python 3.11+ (stdlib only — no pip install needed for the panel itself).
- A populated `.env` at the workspace root with at least `GOVERNANCE_API_KEY`.
- For best results the platform services should be running (`bash API_SUPERVISOR.SH start`).
  The gateway demo on :8787 is started by the panel itself (it is **not** the supervisor's :8000
  gateway). Governance (:8090) and ThreatShield (:8900) should be up for the proof panel; the
  panel reports their reachability on the Dashboard.

## Environment variables

The panel introduces **no new required secrets** — it reuses the platform's `GOVERNANCE_API_KEY`.
It reads (all optional except the key) from `.env` / the environment:

| Variable | Purpose | Default |
|---|---|---|
| `GOVERNANCE_API_KEY` | **Required.** Panel auth + backend credentials. Fail-closed if unset/placeholder. | — |
| `PANEL_PORT` | Port the panel binds (localhost only). | `8099` |
| `PANEL_HOST` | Bind address. The panel forces `127.0.0.1` regardless. | `127.0.0.1` |
| `FACTORY_ATTESTATION_KEY` | If set, the proof panel HMAC-verifies signed attestations. | unset (attestations shown as unsigned) |
| `THREATSHIELD_URL` | ThreatShield base URL. | `http://127.0.0.1:8900` |
| `THREATSHIELD_ENABLED` | Whether the gateway scores requests via ThreatShield. | `true` |
| `ROYALTY_SECRET` | Secret used by the Royalty Python demo Sovereign. | `panel-demo-sovereign-secret-32` |

Generate a strong key if you ever need one:
`python3 -c "import secrets; print(secrets.token_urlsafe(32))"`

## Run

```bash
bash services/control_panel/run_panel.sh
```

Then open <http://127.0.0.1:8099> and paste the value of `GOVERNANCE_API_KEY` to unlock.

- **Default URL:** `http://127.0.0.1:8099`
- **Default login:** the value of `GOVERNANCE_API_KEY` (stored only in this browser tab's
  `sessionStorage` and sent as the `X-Panel-Key` header).
- **Lock / change key:** click *Lock* in the header (clears `sessionStorage`); to change the key,
  rotate `GOVERNANCE_API_KEY` in `.env` and restart.

## Test

```bash
# Unit + smoke tests (fast, hermetic):
python3 -m pytest -q services/control_panel/tests/

# Include the live gateway demo test (starts :8787, probes, stops it):
PANEL_TEST_LIVE=1 python3 -m pytest -q services/control_panel/tests/

# Dependency audit (panel is stdlib-only; requirements.txt has no third-party deps):
python3 -m pip_audit -r services/control_panel/requirements.txt
```

## Verification procedure (the §7 checks, all passing)

```bash
B=http://127.0.0.1:8099; K=$(grep ^GOVERNANCE_API_KEY= .env | cut -d= -f2)
curl -fsS $B/health                                       # {"status":"ok",...}
curl -s -o /dev/null -w '%{http_code}\n' $B/api/session   # 401 (no key)
curl -s -o /dev/null -w '%{http_code}\n' -H "X-Panel-Key: $K" $B/api/session   # 200
curl -s -I $B/health | grep -iE 'X-Frame-Options|Content-Security-Policy'    # present
```

The full results are in the build report.

## Security posture

- **Auth:** single shared key (`GOVERNANCE_API_KEY`), constant-time compared, **fail-closed** if
  unset or a placeholder. Stored in the browser's `sessionStorage` only; sent as `X-Panel-Key`.
- **CSRF:** mutations require a custom `X-Panel-Key` header plus `application/json` content-type;
  the panel sends **no CORS headers**, so cross-origin requests are blocked. (This is a documented
  deviation from multi-user RBAC — the operator's architecture is single-key, not multi-user.)
- **XSS / CSP:** strict `Content-Security-Policy` with `default-src 'self'`, no `unsafe-inline`,
  `frame-ancestors 'none'`, `base-uri 'none'`. All JS is external; dynamic data is rendered via
  `textContent`/properties, never interpolated HTML.
- **SQLi:** the panel uses parameterized sqlite3 queries and read-only connections; no string
  interpolation into SQL.
- **Secure transport / headers:** every response carries `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, a restrictive `Permissions-Policy`,
  and the CSP above. The panel is localhost-only.
- **No-leak:** errors return only a `correlation_id`; full tracebacks are logged server-side only.
- **Audit logging:** every state-changing panel action is recorded in a SHA-256-chained
  tamper-evident log in the panel's own local SQLite store (`data/panel_audit.db`), viewable in the
  Audit tab; integrity is verified on read.
- **Subprocess safety:** every subprocess uses an explicit argv list with command + argument
  allowlists — **never `shell=True`**, never user-controlled strings into a shell.
- **Least privilege / blast radius:** read-mostly. Destructive actions (stop / restart /
  gateway-stop) require a confirmation step-up in the UI. No direct DB writes to any backend.
- **Dependency audit:** stdlib-only → `pip-audit` reports no known vulnerabilities.

### Gateway-only backend access (and the one documented exception)

- Gateway demo traffic goes through the zero-trust gateway on **:8787** (WAF + auth + ThreatShield
  scoring + tamper-evident `audit_chain`).
- Proof/evidence reads go to `governance_api` **:8090** with `X-API-Key` (fail-closed auth) — these
  endpoints are not exposed through the :8787 proxy and are read-only.
- **One read-only direct DB access, by design:** the proof panel reads `factory.db.audit_chain`
  **read-only** (`mode=ro`) to display and verify the gateway's Merkle-DAG audit chain. This is
  explicitly requested (the gateway audit DB is a named evidence source), and the governance
  `/api/audit-chain` path is currently unusable because the `factory audit verify` CLI crashes on
  `services/self_healer.py` (a pre-existing platform bug). The panel never writes to `factory.db`.

## What this panel does NOT do

- No direct DB writes; no bypassing authenticated channels for control paths.
- No modification of any target service (the supervisor, designer, engineer, qualification engine,
  gateway, and both SDKs are invoked as-is).
- No multi-user RBAC (single shared key, per the operator's architecture).
- Does not expose the raw key to the browser's backend calls — the panel proxies all backend calls.
- Does not run un-allowlisted commands or pass user strings to a shell.

## Layout

```
services/control_panel/
  PLAN.md              scope contract
  README.md            this file
  requirements.txt     stdlib-only (no third-party runtime deps)
  run_panel.sh         one-command launcher
  panel.py             the stdlib http.server app (routes, auth, subprocess runners, clients, SSE)
  demo_royalty.py      Royalty Python demo (run as a subprocess by panel.py)
  static/index.html    single-page UI (sections/tabs)
  static/style.css     dark theme
  static/app.js        client logic (external; CSP: no inline scripts)
  tests/test_panel.py  unit + live smoke tests
  data/                panel_audit.db lives here (git-ignored)
```
