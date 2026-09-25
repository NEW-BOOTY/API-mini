<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Universal Trust Framework

Every trust-scored artifact gets:
- **Identity** (`ucp/trust/identity.py`): SHA-256 content hash + declared
  source path.
- **Provenance** (`ucp/trust/provenance.py`): a chain including any prior
  receipt referenced.
- **Policy** (`ucp/trust/policy.py`): deny-by-default — a document must
  explicitly pass every rule (`has_name`, `schema_valid`,
  `non_empty_entities`) to be allowed.
- **Score** (`ucp/trust/scoring.py`): `compute_trust_score()` is a pure
  function of 4 concrete boolean/string inputs (hash presence, signature
  method, schema validity, policy decision) — verified by test to differ
  meaningfully between a minimal-trust and maximal-trust input, and never
  hardcoded.
- **Attestation** (`ucp/trust/attestations.py`): a signed statement over
  the trust result, using the same real-Ed25519-or-labeled-fallback
  signing as receipts.
- **Audit** (`ucp/trust/audit.py`): append-only JSON-lines log.

Run: `ucp trust-score examples/hospital.reality.json`.
