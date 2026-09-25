Copyright © 2026 Devin B. Royal. All Rights Reserved.

# Commercialization Guide

## Revenue Model

RoyalUnifiedPlatform supports four commercial models simultaneously:

### 1. SaaS Subscription
Customers pay monthly/annually for API access tiers.

| Tier | Monthly Quota | Unit Price | Target |
|---|---|---|---|
| Free | 100 units | $0.00 | Evaluation |
| Starter | 10,000 units | $0.0008/unit | Individual builders |
| Growth | 100,000 units | $0.0005/unit | Production SaaS teams |
| Enterprise | 5,000,000 units | $0.0002/unit | Enterprise contracts |

### 2. Enterprise Licensing
Annual contracts with procurement-ready documentation, dedicated support, and custom SLAs.

- Minimum contract: $25,000/year
- Includes: audit exports, compliance documentation, SSO/SAML, dedicated support
- Procurement packet: security overview, architecture, DPA, uptime target, support SLA

### 3. On-Premises Deployment
Private deployment for regulated industries and air-gapped environments.

- License fee: negotiated per deployment
- Includes: offline license validation, deployment tooling, upgrade support
- Target: financial services, healthcare, government, defense

### 4. API Access Tiers
Metered API access for developers and integrators.

- Overage billing from `usage_events.cost_usd`
- API key management via customer dashboard
- Usage analytics and quota monitoring

## Go-to-Market Path

### Phase 1 — Developer Adoption
1. Publish API documentation at `docs.royalunifiedplatform.com`
2. Free tier for evaluation (100 units/month)
3. Self-serve registration and API key creation
4. Developer onboarding guide

### Phase 2 — SMB SaaS
1. Configure Stripe products for Starter and Growth tiers
2. Add in-app upgrade prompts when quota is approached
3. Email onboarding sequence for new signups
4. Usage-based billing alerts

### Phase 3 — Enterprise
1. Enterprise tier with procurement-ready documentation
2. SSO/SAML integration for enterprise identity providers
3. Dedicated support SLA
4. Custom contract negotiation
5. SOC 2 Type II certification

### Phase 4 — On-Premises
1. Offline license validation
2. Air-gapped deployment documentation
3. On-prem installer and upgrade tooling
4. Enterprise support contracts

## Pricing Configuration

### Stripe Setup
1. Create products in Stripe dashboard for each tier
2. Set `STRIPE_PRICE_STARTER`, `STRIPE_PRICE_GROWTH`, `STRIPE_PRICE_ENTERPRISE` in environment
3. Configure webhook endpoint: `POST /api/v1/billing/webhook`
4. Handle lifecycle events: `checkout.session.completed`, `customer.subscription.deleted`, `invoice.payment_failed`

### Overage Billing
Query `usage_events` table for overage calculation:
```sql
SELECT user_id, SUM(cost_usd) as total_cost
FROM usage_events
WHERE created_at >= '2026-01-01'
GROUP BY user_id;
```

## Procurement Readiness

### Required Documents
- [x] Security overview (SECURITY.md)
- [x] Architecture documentation (docs/ARCHITECTURE.md)
- [x] Production readiness checklist (PRODUCTION_READINESS.md)
- [ ] Data Processing Agreement (DPA) — template needed
- [ ] Uptime SLA — define target (99.9% recommended)
- [ ] Support SLA — define response times
- [ ] Penetration test report — required before enterprise customers

### Compliance Exports
Customers can generate signed compliance exports via:
```
GET /api/v1/compliance/export
```

The export includes:
- Usage events (last 500)
- Audit events (last 500)
- HMAC-SHA256 signature for tamper detection

### Audit Trail
All privileged actions are logged to `audit_events` table:
- User registration and login
- API key creation and revocation
- Billing tier changes
- Automation runs
- Provenance certificate creation
- Compliance exports
- Stripe webhook events

Copyright © 2026 Devin B. Royal. All Rights Reserved.
