# JAVA1KIND™ — Owner Action Required

**Copyright © Devin B. Royal. All Rights Reserved.**
**Directive:** J1K-APIMINI-PERA-001
**Date:** 2026-11-21

These are genuine external blockers that cannot be completed without owner authorization or external service access. All independent engineering work has been completed.

---

## OAR-001 — Cloudflare Cache Purge (IMMEDIATE)

**Blocker for:** Control panel login screen showing stale cached version in browser

**Action required:**
1. Log into Cloudflare dashboard at dash.cloudflare.com
2. Select java1kind.xyz domain
3. Go to Caching → Configuration → Purge Everything
4. Click "Purge Everything"

After purge, open https://panel.java1kind.xyz in a **new incognito window**. The login screen will appear. Enter your GOVERNANCE_API_KEY from `.env`.

---

## OAR-002 — New Panel Password

**Action required:**  
Your new operator key is in `/tmp/j1k_new_panel_key.txt` on this machine. It was rotated as part of REM-002/REM-012. Run:

```bash
cat /tmp/j1k_new_panel_key.txt
```

Use this value as your login password at https://panel.java1kind.xyz

---

## OAR-003 — GitHub Branch Protection Rules

**Blocker for:** GATE-001 (Repository integrity)

**Action required:**
1. GitHub → API-mini repository → Settings → Branches
2. Add rule for `main` branch:
   - Require status checks to pass before merging
   - Require the `ci-summary` job to pass
   - Require signed commits (optional but recommended)

---

## OAR-004 — Stripe Live Keys

**Blocker for:** Revenue collection (not blocking current operation)

**Action required:**
1. Stripe Dashboard → Developers → API keys
2. Copy live Secret key
3. Add to `.env`: `STRIPE_SECRET_KEY=sk_live_...`
4. Configure webhook and add: `STRIPE_WEBHOOK_SECRET=whsec_...`

---

## OAR-005 — Production Deployment Infrastructure

**Blocker for:** GATE-003, full `production.yml` pipeline

**Action required:**
The production deployment pipeline (`production.yml`) references deployment scripts that require a target server. Decide on deployment target (VPS, Kubernetes, or cloud) and provision the infrastructure. The Terraform module at `services/terraform_module/` can provision the cloud resources.

---

## OAR-006 — UPRS PostgreSQL Migration

**Blocker for:** Production-scale UPRS operation

**Current state:** SQLite. Works for development and small-scale production.

**Action required:**
1. Provision a PostgreSQL instance
2. Set `DATABASE_URL=postgresql://...` in `.env`
3. Run SQL migrations: `python3 services/sql_migrations/migrate.py up`

---

## OAR-007 — Merge Remediation Branch

**Action required:**
After completing OAR-001 and verifying the panel works:

```bash
cd /Volumes/INTELLECTUAL-PROPERTY/API-mini
git add -A
git commit -m "J1K-APIMINI-PERA-001: Security remediation — 15 findings resolved"
git checkout main
git merge remediation/J1K-APIMINI-PERA-001
```

---

*Copyright © Devin B. Royal. All Rights Reserved.*
