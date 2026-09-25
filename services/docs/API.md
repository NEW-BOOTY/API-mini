<!-- Copyright (c) 2026 Devin B. Royal. All rights reserved.
Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
Proprietary and confidential. -->

# Polyglot Algorithm + API Suite

License: set `LICENSE_KEY=JAVA1KIND-MARKETPLACE-DEMO-KEY` or send `X-License-Key`.

1. AegisAdaptiveAnomaly — Python — `/v1/aegis/anomaly` — input `{ "values": [number], "target": number }`.
2. VectorPriority — Go — `/v1/vector/priority` — input `{ "tasks": [{ "id": string, "urgency": number, "impact": number, "effort": number, "risk": number, "revenue": number, "deadline_hours": number }] }`.
3. ConflictAwareStreamDedup — Rust — `/v1/stream/dedup` — input `{ "records": [string] }`.
4. SignalWeaveRecommendation — Node.js — `/v1/signal/recommend` — input `{ "user": {"interests": [string], "seen": [string]}, "items": [object], "limit": number }`.
5. ChronoVaultRetentionPlanner — Java — `/v1/chrono/retention` — input `{ "daily": number, "weekly": number, "monthly": number, "legal_hold_days": number }`.
6. RippleDependencyImpactEstimator — C++ + Python API — `/v1/ripple/impact` — input `{ "changed": [string], "dependencies": [[dependent, dependency]] }`.
7. QuotaFairDynamicThrottle — Bash local API — `apis/fairness_controller_api.sh` — input `{ "capacity": number, "tenants": [{"tenant": string, "demand": number}] }`.

Meta-generator:
- CLI: `python3 meta_algorithm/meta_generator.py`
- API: `python3 meta_algorithm/meta_generator.py serve`, endpoint `GET /`

<!-- End of file. © 2026 Devin B. Royal. All rights reserved. -->
