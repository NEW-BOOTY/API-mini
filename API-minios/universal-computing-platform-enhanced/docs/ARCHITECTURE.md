<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Architecture

## Overview
UCP is a single Python package (`ucp/`) exposing a CLI (`ucp`). There is no
required network service, database, or external API — everything runs
against the local filesystem under the project root.

## Layers
| Layer | Package | Status |
|---|---|---|
| Core | `ucp/core/` | implemented |
| Reality Fabric | `ucp/reality/` | implemented |
| Intelligence Composition | `ucp/intelligence/` | implemented |
| Compute Abstraction | `ucp/compute/` | implemented |
| Universal Trust | `ucp/trust/` | implemented |
| Autonomous Evolution | `ucp/evolution/` | implemented |
| Civilization Engineering | `ucp/civilization/` | implemented (extends `reality/`, does not fork it) |
| Knowledge Genome | `ucp/knowledge/` | implemented |
| Proof Harness | `ucp/proofs/` | implemented |
| API server | `ucp/api/` | implemented, conditional on `fastapi`+`uvicorn`+`httpx` being installed (`pip install -e ".[api]"`); covered by `tests/test_api.py` (skips cleanly if the extra isn't installed) |
| Web dashboard | `web/` | implemented, static HTML/JS, requires a local HTTP server to view |

## Data flow
1. A command reads a JSON document via `ucp/core/filesystem.read_json`
   (which enforces `safe_resolve` path-traversal protection upstream in
   any layer that accepts a user path).
2. The layer's compiler/validator turns the document into an in-memory
   model (currently: `reality.compiler.compile_reality` for both the
   Reality and Civilization layers, since Civilization reuses Reality's
   entity/system/constraint engine rather than duplicating it).
3. The layer's logic runs and produces a JSON-serializable report.
4. `ucp/core/receipts.write_receipt` hashes the report (SHA-256) and signs
   it (Ed25519 if `cryptography` is installed, else a labeled
   `hash_only_simulated` fallback), writing both `reports/*.json` and
   `receipts/*.json`.

## Why Civilization reuses Reality instead of forking it
The two domains (a hospital, a city) are both "entities with attributes,
governed by systems with rules, checked against constraints, stepped
forward in time." Civilization-specific value (population change,
economic output, risk/stability/resilience scores) is computed as a
second pass over the same simulation output, in
`ucp/civilization/simulation.py`, rather than reimplementing the stepping
engine. This keeps the state-transition logic in one tested place.
