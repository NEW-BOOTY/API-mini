# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
# API contract

## POST /risk/score-and-enforce

Input JSON:
{
"asset": { "id": "asset-001", "type": "dataset", ... },
"context": { "region": "US", "approvals": 1, "runtime": { ... } }
}
Output JSON:
- risk: number (0..1)
- components: { C, P, S, G, O }
- decision: "allow" | "allow-with-safeguards" | "deny"
- actions: array of actions
- attestation: signed JSON with provenance header, digest, and signature
