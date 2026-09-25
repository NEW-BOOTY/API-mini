<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Commercialization Notes

## What exists today that has standalone value
- The **Reality Fabric + Civilization** engine is the most mature and
  reusable piece: a small, auditable declarative simulation engine with
  no eval() and real invariant checking. This is the closest thing here
  to a sellable primitive on its own — e.g. as an embeddable "what-if"
  simulation library for ops/capacity-planning tools.
- The **Trust + Proof** pattern (hash + signature + receipt on every
  claim, explicit verified/simulated/planned/not_available labeling) is a
  reusable pattern independent of the other layers, and is arguably the
  most differentiated idea in the whole project — most internal tools
  don't self-report their own honesty this rigorously.

## What is NOT yet commercially viable as shipped
- No multi-tenant support, no auth, no billing, no persistence beyond
  local JSON files. This is a single-user local CLI.
- The Intelligence layer has no actual ML/LLM integration — "Universal
  Intelligence Composition" as named in the original spec implies far
  more than keyword-overlap scoring delivers today. Positioning this as
  an AI product without disclosing that would be a false claim.
- The Civilization model's formulas are illustrative, not validated
  against any real dataset. Do not present `stability_score` etc. as a
  scientifically validated metric.

## Honest next steps toward commercial viability
1. Multi-tenant + auth on the API server (currently local-only by design).
2. A real (even if simple) ML-backed Intelligence node as an *additional*
   node type alongside the deterministic one, clearly labeled which is
   which in every report.
3. Persistent storage beyond flat JSON files (SQLite is already a
   `ucp doctor`-checked dependency and a natural next step) if usage
   volume ever exceeds what flat files handle comfortably.
4. Validate the Civilization formulas against at least one real dataset
   before making any external claim about their accuracy.
5. Decide on a licensing model — the current LICENSE is "all rights
   reserved," which blocks any external adoption; commercialization
   requires an explicit decision here (proprietary SaaS vs. open-core vs.
   fully open source).

No claim of "market-ready" or "enterprise-ready" is made in this document.
That status must be earned by the steps above, not asserted in advance.
