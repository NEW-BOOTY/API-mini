<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Knowledge Genome Framework

Knowledge as evolutionary lineage.

- **Unit** (`ucp/knowledge/genome.py`): `id`, `subject`, `claim`,
  `assertion` (bool or number), `evidence`, `confidence`, `parents`.
- **Evidence grading** (`ucp/knowledge/evidence.py`): explicit mapping —
  `peer_reviewed` → A, `official_report` → B, `news` → C, `anecdote` → D,
  unknown → F. Not a guess or an LLM call — a fixed lookup table, by
  design, so grading is reproducible.
- **Lineage** (`ucp/knowledge/lineage.py`): each unit gets a
  `lineage_hash` over its id/claim/parents; parent→child edges are
  derived, not stored redundantly.
- **Contradiction detection** (`ucp/knowledge/search.py`): real rule —
  two units on the same `subject` contradict if (a) both assertions are
  boolean and disagree, or (b) both are numeric and differ by more than a
  5% tolerance. This exact rule is what `examples/knowledge_genome.json`
  is built to exercise: it contains one genuine boolean contradiction
  (oxygen supply adequate: true vs. false) and one near-equal numeric
  claim (20 vs. 21 beds) that is correctly NOT flagged, because it's
  within tolerance.

Run: `ucp knowledge-ingest examples/knowledge_genome.json` then
`ucp knowledge-lineage`.
