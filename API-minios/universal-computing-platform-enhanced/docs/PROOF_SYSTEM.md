<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Proof System

`ucp prove-all` runs `ucp/proofs/prove_<layer>.py` for each of the 7
mandatory layers. Each `prove_<layer>.run()` genuinely exercises that
layer's real code path against a real example file and asserts on the
actual output — it does not just check that a file exists.

| Proof | What it actually does |
|---|---|
| `prove_reality` | Compiles + simulates `examples/hospital.reality.json` for 20 steps, asserts step count and entity count |
| `prove_intelligence` | Runs the full task graph in `examples/api_factory.ucp.json` through routing + consensus, asserts execution order length matches task count |
| `prove_compute` | Runs the real planner, asserts the selected backend is one of the actually-available backends and `real_quantum_used is False` |
| `prove_trust` | Computes a real trust score from real inputs, asserts it's in `[0, 100]` |
| `prove_evolution` | Runs the real AST analyzer against `ucp/reality/`, asserts the safety gate blocks `ucp/core/filesystem.py` |
| `prove_civilization` | Runs the real civilization simulation for 30 steps, asserts stability/resilience scores are present |
| `prove_knowledge` | Ingests `examples/knowledge_genome.json`, asserts lineage covers every unit |

`production_ready` in `reports/final_proof_report.json` is `True` **only**
if all 7 return `passed: true`. It is computed, never hardcoded.

`capabilities_simulated` currently lists exactly one item:
`ed25519_signature_if_no_cryptography_lib` — because on a machine without
the `cryptography` package, receipts fall back to a hash-only signature
that is explicitly labeled as simulated in every receipt.

`capabilities_not_available` currently lists `api_server_full_stack` and
`web_dashboard_live_serve` — the API server code is real but its full
request/response cycle isn't exercised by an automated proof (it needs a
running process + HTTP client), and the dashboard needs a local HTTP
server to be viewed in a browser.
