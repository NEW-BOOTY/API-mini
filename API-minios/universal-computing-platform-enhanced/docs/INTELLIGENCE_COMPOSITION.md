<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Universal Intelligence Composition Framework

Local, deterministic, no paid API required.

- **Nodes** (`ucp/intelligence/node.py`): declare `specializes_in` task
  types and `keywords`. Fitness for a task is keyword-overlap based —
  simple and fully reproducible (same input always gives the same score).
- **Routing** (`ucp/intelligence/router.py`): a task is routed to every
  node whose `specializes_in` includes the task's `type`.
- **Graph** (`ucp/intelligence/graph.py`): topologically orders tasks by
  `depends_on`, raising `ValidationError` on a cycle instead of hanging.
- **Consensus** (`ucp/intelligence/consensus.py`): default strategy is
  confidence-weighted voting (documented rationale: it weights a
  high-confidence node's vote more than several low-confidence dissenters,
  which plain majority voting cannot express). Majority voting is also
  implemented and available.
- **External models**: not called. `UCP_EXTERNAL_MODEL_API_KEY` is
  reserved but currently unused; `intelligence-plan` reports
  `"external_model_used": false, "mode": "local_deterministic"` always, as
  of this revision.

Run: `ucp intelligence-plan examples/api_factory.ucp.json`.
