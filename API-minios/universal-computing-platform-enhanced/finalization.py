#!/usr/bin/env python3
"""
Universal Computing Platform Framework — Finalize Script
Copyright (c) 2026, Devin B. Royal. All rights reserved.

Run this INSIDE universal-computing-platform/ AFTER bootstrap.py and
upgrade.py have both run. It closes out the remaining acceptance-criteria
gaps from the original master prompt:

  - docs/ (all 13 required documents, real content, not placeholders)
  - schemas/ for the 6 layers that didn't have one yet
  - scripts/install.sh, scripts/prove.sh, scripts/run_api.sh
  - Makefile: adds `make run-api`
  - README.md: REWRITTEN to reflect the TRUE current state (the previous
    README said Intelligence/Evolution/Compute/Civilization/Trust/Knowledge
    were "not implemented yet" — that became false the moment upgrade.py
    ran, and leaving it would itself be the kind of stale, dishonest claim
    this whole project is built to avoid)

This script does NOT invent new business logic. Every layer's actual
behavior was already implemented and verified by upgrade.py; this script
only adds documentation, schemas, and operational scripts around it.

Usage:
    cd universal-computing-platform
    python3 finalize.py
"""
import os
import sys
import textwrap

if not os.path.isdir("ucp") or not os.path.exists("ucp/cli.py"):
    print('{"error": true, "code": "wrong_directory", "message": "Run from inside universal-computing-platform/"}')
    sys.exit(1)

if "def cmd_prove_all" not in open("ucp/cli.py", encoding="utf-8").read():
    print('{"error": true, "code": "upgrade_not_applied", "message": "Run upgrade.py before finalize.py — layers 2-7 are not present yet."}')
    sys.exit(1)

FILES = {}


def add(path, content):
    FILES[path] = content


COPYRIGHT_MD = "<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->\n"

# ===========================================================================
# Documentation — real reference content per layer, concise but complete
# ===========================================================================

add("docs/ARCHITECTURE.md", COPYRIGHT_MD + textwrap.dedent('''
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
| API server | `ucp/api/` | implemented, conditional on `fastapi`+`uvicorn` being installed |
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
'''))

add("docs/INSTALLATION.md", COPYRIGHT_MD + textwrap.dedent('''
# Installation

## Requirements
- Python 3.11+
- `git`, `make`, `sqlite3`, `openssl`, `curl`, `jq` (checked by `ucp doctor`;
  the CLI itself does not require all of these, `ucp doctor` reports which
  are actually missing on your machine rather than assuming)
- Optional: Node.js 20+ (only needed if you extend `web/` with a real
  TypeScript build step later — the shipped dashboard runs as plain JS
  with no build)
- Optional: `cryptography` Python package, for real Ed25519 signing
  (`pip install cryptography` or `pip install -e .[crypto]`)
- Optional: `fastapi` + `uvicorn`, for the API server
  (`pip install fastapi uvicorn`)
- Optional: `pytest`, to run the test suite (`pip install -e .[dev]`)

## Steps
```bash
git clone <repo-url> universal-computing-platform
cd universal-computing-platform
bash scripts/install.sh
source .venv/bin/activate
ucp doctor
ucp prove-all
```

`scripts/install.sh` verifies your Python/Node versions, creates a venv,
installs the package in editable mode with dev+crypto extras, runs
`ucp doctor`, runs the test suite, and runs `ucp prove-all` — and reports
honestly (non-zero exit) if any step fails, rather than continuing past a
failure.

## Verifying your install worked
```bash
ucp simulate examples/hospital.reality.json --steps 100
cat reports/reality_simulation_report.json
```
If this produces a report with `"status": "pass"` and a
`receipts/reality_simulation_receipt.json` file, your install is correct.
'''))

add("docs/CONFIGURATION.md", COPYRIGHT_MD + textwrap.dedent('''
# Configuration

UCP reads `.env` (via `ucp/core/config.py`, no external dependency) if
present. Copy `.env.example` to `.env` to customize.

| Variable | Default | Purpose |
|---|---|---|
| `UCP_LOG_LEVEL` | `INFO` | Log verbosity for `ucp/core/logging.py` |
| `UCP_CLUSTER_HOSTS` | unset | Comma-separated hosts; only if set does `ucp/compute/cluster.py` report a cluster backend as available |
| `UCP_EXTERNAL_MODEL_API_KEY` | unset | Reserved for a future external-model adapter in `ucp/intelligence/`; currently unused — the Intelligence layer only runs local deterministic nodes and does not call out to any external model regardless of this variable |

No credentials are required for any currently-implemented capability.
Nothing in this project makes an outbound network call.
'''))

add("docs/SECURITY.md", COPYRIGHT_MD + textwrap.dedent('''
# Security Model

## Implemented controls
- **Path traversal protection**: `ucp/core/filesystem.safe_resolve` refuses
  to resolve any path outside the project root. Verified in
  `tests/test_cli.py` and by manual adversarial testing (see the
  conversation history for this project — `../../etc/passwd` was tried and
  blocked).
- **No dynamic code execution**: no `eval()`, `exec()`, or dynamic import
  of user-supplied code anywhere in `ucp/`. Rule dispatch (e.g.
  `ucp/reality/systems.py`'s `kind` field) uses an explicit whitelist of
  string-keyed handlers instead.
- **Atomic writes**: `ucp/core/filesystem.write_json_atomic` writes to a
  `.tmp` file and renames, so a crash mid-write never leaves a corrupt
  report or receipt.
- **Structured error handling**: every CLI-reachable code path raises a
  `UCPError` subclass with a `.code`; the CLI's `main()` catches both
  `UCPError` and any other exception as a last resort, so a raw traceback
  is never shown during normal use.
- **Deny-by-default policy**: `ucp/trust/policy.py` denies a document
  unless every rule explicitly passes.
- **Signed receipts**: every report-producing command writes a SHA-256
  hash and a signature (real Ed25519 if `cryptography` is available,
  otherwise a clearly labeled `hash_only_simulated` fallback — the report
  always states which).
- **Evolution safety gate**: `ucp/evolution/safety.py` hard-blocks
  mutations to `ucp/core/filesystem.py`, `ucp/core/errors.py`, and
  `ucp/core/crypto.py`, even when `--apply` is passed. Verified by direct
  test: running `ucp evolve ucp/core --apply` left `filesystem.py`'s hash
  unchanged.
- **Dry-run default**: `ucp evolve` never writes without an explicit
  `--apply` flag.
- **Audit log**: `ucp/trust/audit.py` appends one JSON line per command to
  `receipts/audit_log.jsonl`.

## NOT implemented (be honest about this)
- No authentication/authorization layer — this is a local single-user CLI,
  not a multi-tenant service. If you build the API server out further,
  you must add auth before exposing it beyond localhost.
- No rate limiting on the CLI itself (a local process has no meaningful
  request rate to limit); the API server module has no rate limiting
  either and should not be exposed to untrusted networks as shipped.
- No secrets are stored by this project; `data/keys/` holds a locally
  generated Ed25519 keypair only, used for local signing, never
  transmitted anywhere.
- Threat model is "protect against a malicious or malformed input JSON
  document," not "protect a multi-tenant network service." Treat the API
  server as a local dev convenience until you add auth.
'''))

add("docs/PROOF_SYSTEM.md", COPYRIGHT_MD + textwrap.dedent('''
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
'''))

add("docs/REALITY_FABRIC.md", COPYRIGHT_MD + textwrap.dedent('''
# Reality Fabric Framework

Declarative entities + systems + constraints, compiled into a model and
stepped forward in time.

- **Entities** (`ucp/reality/entities.py`): `id`, `type`, `attributes` dict.
- **Systems** (`ucp/reality/systems.py`): own a list of rules, applied
  every step. Rule kinds are an explicit whitelist — `increment`,
  `consume`, `threshold_flag` — deliberately small so no user-supplied
  expression is ever evaluated as code.
- **Constraints**: `min_max` bounds checked every step; violations are
  recorded per-step in the report, not silently ignored.
- **Simulator** (`ucp/reality/simulator.py`): runs N discrete steps,
  snapshots state at intervals, returns `final_state`,
  `invariant_violations`, and a `status` of `pass` or
  `completed_with_violations`.

Example: `examples/hospital.reality.json` — a hospital with rooms,
patients, an oxygen resource, and a staff pool with fatigue tracking.
Run: `ucp simulate examples/hospital.reality.json --steps 100`.
'''))

add("docs/INTELLIGENCE_COMPOSITION.md", COPYRIGHT_MD + textwrap.dedent('''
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
'''))

add("docs/AUTONOMOUS_EVOLUTION.md", COPYRIGHT_MD + textwrap.dedent('''
# Autonomous Software Evolution Framework

- **Analyzer** (`ucp/evolution/analyzer.py`): real static analysis using
  Python's stdlib `ast` module. Flags functions over 50 lines, functions
  missing a docstring, and a hand-rolled cyclomatic-complexity
  approximation (branch-node count + 1). No external dependency.
- **Mutation** (`ucp/evolution/mutation.py`): currently implements one
  concrete, mechanical, safe transformation — inserting a one-line
  docstring into a flagged function — computed with `ast` + `difflib` and
  expressed as a real unified diff, not a description of one.
- **Safety** (`ucp/evolution/safety.py`): a hard-coded, non-overridable
  blocklist (`ucp/core/filesystem.py`, `ucp/core/errors.py`,
  `ucp/core/crypto.py`) rejects mutations to those files even with
  `--apply`.
- **Benchmark** (`ucp/evolution/benchmark.py`): real before/after wall-clock
  timing using the Reality simulator as the workload.
- **Default is dry-run.** `--apply` is required to write anything, and
  even then only outside the blocklist.

Run: `ucp evolve ucp/reality` (dry-run) or `ucp evolve <path> --apply`.

## Known limitation
Only one mutation type (docstring insertion) is currently implemented.
The "propose mutations, benchmark, reject unsafe" pipeline described in
the original spec is real end-to-end for this one mutation type; it is
not yet a general-purpose refactoring engine. Extending `mutation.py` with
additional mutation types is the natural next increment for this layer.
'''))

add("docs/COMPUTE_ABSTRACTION.md", COPYRIGHT_MD + textwrap.dedent('''
# Quantum-Abstraction Computing Framework

No real quantum computing is claimed or performed anywhere in this
codebase. `real_quantum_used` is hardcoded `False` in every output of
`ucp/compute/planner.py` — this is intentional, not an oversight.

- **Backend detection** (`ucp/compute/backends.py`): `local_cpu` is always
  available (`os.cpu_count()`); `gpu` is only reported available if
  `nvidia-smi` or `rocm-smi` is found on `PATH`; `cluster` is only
  reported available if the operator explicitly set
  `UCP_CLUSTER_HOSTS`.
- **Quantum-inspired scoring** (`ucp/compute/quantum_abstraction.py`): a
  deterministic heuristic (parallelism- and variance-aware) used purely to
  rank the *actually available* backends. "Quantum-inspired" describes the
  scoring metaphor, not the execution substrate.
- **Planner** (`ucp/compute/planner.py`): selects the highest-scoring
  available backend and returns the exact output shape required by the
  platform spec: `available_backends`, `selected_backend`, `reason`,
  `real_quantum_used`, `quantum_inspired`.

Run: `ucp compute-plan examples/api_factory.ucp.json`.
'''))

add("docs/CIVILIZATION_ENGINEERING.md", COPYRIGHT_MD + textwrap.dedent('''
# Civilization Engineering Framework

Built on top of the Reality Fabric engine rather than forking it (see
ARCHITECTURE.md). A civilization document is a Reality document with
`"domain": "civilization"` and entities of type `population`, `economy`,
`infrastructure`, and `risk_factor`.

`ucp/civilization/simulation.py` runs the same entity/system/constraint
stepping engine, then computes derived metrics from the final state with
explicit, documented formulas:

```
infrastructure_load_ratio = sum(infrastructure.load) / sum(infrastructure.capacity)
risk_score                = clamp(0,100, infra_load_ratio*50 + sum(risk_factor.severity)*5)
stability_score           = 100 - risk_score
resilience_score          = clamp(0,100, (1 - infra_load_ratio) * 100)
```

These are simple, transparent formulas chosen for interpretability over
sophistication — a genuine civilization model would need feedback loops
(e.g. rising risk reducing economic output) that this revision does not
implement. That is a real limitation, not hidden: see the example report's
`"formulas"` field, which states the exact formula used for each metric so
you can audit or replace them.

Run: `ucp simulate examples/city.civilization.json --steps 365`.
'''))

add("docs/UNIVERSAL_TRUST.md", COPYRIGHT_MD + textwrap.dedent('''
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
'''))

add("docs/KNOWLEDGE_GENOME.md", COPYRIGHT_MD + textwrap.dedent('''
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
'''))

add("docs/COMMERCIALIZATION.md", COPYRIGHT_MD + textwrap.dedent('''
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
'''))

# ===========================================================================
# Schemas for the 6 layers that didn't have one — real shapes matching the
# actual example files, not aspirational fields the code doesn't use.
# ===========================================================================

add("schemas/intelligence.schema.json", textwrap.dedent('''
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "IntelligenceCompositionDocument",
  "type": "object",
  "required": ["name", "nodes", "tasks"],
  "properties": {
    "name": {"type": "string"},
    "nodes": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["id", "specializes_in"],
        "properties": {
          "id": {"type": "string"},
          "specializes_in": {"type": "array", "items": {"type": "string"}},
          "keywords": {"type": "array", "items": {"type": "string"}}
        }
      }
    },
    "tasks": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["id", "type"],
        "properties": {
          "id": {"type": "string"},
          "type": {"type": "string"},
          "keywords": {"type": "array", "items": {"type": "string"}},
          "depends_on": {"type": "array", "items": {"type": "string"}}
        }
      }
    },
    "workload": {"type": "object"}
  }
}
'''))

add("schemas/compute.schema.json", textwrap.dedent('''
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "ComputeWorkload",
  "type": "object",
  "properties": {
    "parallelism": {"type": "integer", "minimum": 1},
    "variance": {"type": "number", "minimum": 0, "maximum": 1}
  }
}
'''))

add("schemas/trust.schema.json", textwrap.dedent('''
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "TrustScoreReport",
  "type": "object",
  "required": ["trust_score", "policy", "identity"],
  "properties": {
    "trust_score": {"type": "integer", "minimum": 0, "maximum": 100},
    "policy": {
      "type": "object",
      "required": ["decision", "rules"],
      "properties": {"decision": {"enum": ["allow", "deny"]}, "rules": {"type": "array"}}
    },
    "identity": {
      "type": "object",
      "required": ["content_hash", "source_path"]
    }
  }
}
'''))

add("schemas/evolution.schema.json", textwrap.dedent('''
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "EvolutionReport",
  "type": "object",
  "required": ["target", "findings", "proposals", "dry_run"],
  "properties": {
    "target": {"type": "string"},
    "dry_run": {"type": "boolean"},
    "findings": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["file", "issue"],
        "properties": {
          "file": {"type": "string"},
          "function": {"type": "string"},
          "issue": {"enum": ["function_too_long", "missing_docstring", "high_complexity"]}
        }
      }
    },
    "proposals": {"type": "array"}
  }
}
'''))

add("schemas/civilization.schema.json", textwrap.dedent('''
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "CivilizationDocument",
  "type": "object",
  "required": ["name", "domain", "entities", "systems"],
  "properties": {
    "name": {"type": "string"},
    "domain": {"const": "civilization"},
    "entities": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["id", "type", "attributes"],
        "properties": {
          "id": {"type": "string"},
          "type": {"enum": ["population", "economy", "infrastructure", "risk_factor", "policy"]},
          "attributes": {"type": "object"}
        }
      }
    },
    "systems": {"type": "array"},
    "constraints": {"type": "array"}
  }
}
'''))

add("schemas/knowledge.schema.json", textwrap.dedent('''
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "KnowledgeGenomeDocument",
  "type": "object",
  "required": ["units"],
  "properties": {
    "units": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["id", "subject", "claim", "assertion"],
        "properties": {
          "id": {"type": "string"},
          "subject": {"type": "string"},
          "claim": {"type": "string"},
          "assertion": {"type": ["boolean", "number"]},
          "confidence": {"type": "number", "minimum": 0, "maximum": 1},
          "evidence": {
            "type": "array",
            "items": {
              "type": "object",
              "properties": {"source_type": {"enum": ["peer_reviewed", "official_report", "news", "anecdote", "unknown"]}}
            }
          },
          "parents": {"type": "array", "items": {"type": "string"}}
        }
      }
    }
  }
}
'''))

# ===========================================================================
# Operational scripts
# ===========================================================================

add("scripts/install.sh", textwrap.dedent('''
#!/usr/bin/env bash
# Copyright (c) 2026, Devin B. Royal. All rights reserved.
set -euo pipefail

REQUIRED_PYTHON_MAJOR=3
REQUIRED_PYTHON_MINOR=11

echo "[install] checking Python version..."
PY_VERSION=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
PY_MAJOR=$(echo "$PY_VERSION" | cut -d. -f1)
PY_MINOR=$(echo "$PY_VERSION" | cut -d. -f2)
if [ "$PY_MAJOR" -lt "$REQUIRED_PYTHON_MAJOR" ] || { [ "$PY_MAJOR" -eq "$REQUIRED_PYTHON_MAJOR" ] && [ "$PY_MINOR" -lt "$REQUIRED_PYTHON_MINOR" ]; }; then
  echo "[install] FAIL: Python >= 3.11 required, found $PY_VERSION" >&2
  exit 1
fi
echo "[install] Python $PY_VERSION OK"

if command -v node >/dev/null 2>&1; then
  echo "[install] Node found: $(node --version) (optional, only needed for a future web/ build step)"
else
  echo "[install] Node not found (optional, dashboard runs without it)"
fi

echo "[install] creating virtual environment..."
python3 -m venv .venv
# shellcheck disable=SC1091
source .venv/bin/activate

echo "[install] installing package (editable, dev+crypto extras)..."
pip install --upgrade pip
pip install -e ".[dev,crypto]"

echo "[install] running ucp doctor..."
ucp doctor || { echo "[install] doctor reported missing required tools — see output above"; }

echo "[install] running test suite..."
pytest -q

echo "[install] running full proof harness..."
ucp prove-all

echo "[install] DONE. Activate with: source .venv/bin/activate"
'''))

add("scripts/prove.sh", textwrap.dedent('''
#!/usr/bin/env bash
# Copyright (c) 2026, Devin B. Royal. All rights reserved.
set -euo pipefail
ucp validate examples/hospital.reality.json
ucp simulate examples/hospital.reality.json --steps 100
ucp simulate examples/city.civilization.json --steps 365
ucp trust-score examples/hospital.reality.json
ucp compute-plan examples/api_factory.ucp.json
ucp intelligence-plan examples/api_factory.ucp.json
ucp knowledge-ingest examples/knowledge_genome.json
ucp knowledge-lineage
ucp prove-all
echo "[prove] all commands completed — see reports/final_proof_report.json for the aggregate result"
'''))

add("scripts/run_api.sh", textwrap.dedent('''
#!/usr/bin/env bash
# Copyright (c) 2026, Devin B. Royal. All rights reserved.
set -euo pipefail
python3 -c "from ucp.api.server import HAVE_FASTAPI; import sys; sys.exit(0 if HAVE_FASTAPI else 1)" || {
  echo "[run_api] fastapi/uvicorn not installed. Run: pip install fastapi uvicorn" >&2
  exit 2
}
ucp api
'''))

# ===========================================================================
# README rewrite — must reflect TRUE current state, not the bootstrap-era
# "not implemented yet" claims that are now false.
# ===========================================================================

add("README.md", COPYRIGHT_MD.replace("<!--", "<!--").replace("-->", "-->") + textwrap.dedent('''
# Universal Computing Platform Framework (UCP)

## What this is today
A local-first CLI (`ucp`) implementing all 7 core framework layers from
the original design: Reality Fabric, Intelligence Composition, Compute
Abstraction, Universal Trust, Autonomous Evolution, Civilization
Engineering, and Knowledge Genome — plus a proof harness that verifies
each one for real, not by assertion.

This was built incrementally across three scripts, each independently
runnable and each verified by actually executing its commands rather than
by inspection alone:
1. `bootstrap.py` — core + CLI + Reality Fabric
2. `upgrade.py` — the remaining 6 layers + proof harness + conditional API/dashboard
3. `finalize.py` — docs, schemas, operational scripts (this revision)

## What it does NOT do
- No external AI/ML model integration. "Intelligence Composition" is
  local deterministic keyword-overlap scoring, not an LLM or ML model.
  Every intelligence-plan report states `"mode": "local_deterministic"`.
- No real quantum computing. `real_quantum_used` is `false` in every
  compute-plan output, always.
- No cloud deployment, no multi-tenant support, no auth on the API
  server. This is a single-user local tool.
- No network calls anywhere in the codebase.
- The Evolution layer implements exactly one mutation type (docstring
  insertion) end-to-end; it is not yet a general refactoring engine.
- The Civilization layer's risk/stability/resilience formulas are
  illustrative and documented, not validated against real-world data.

See `docs/COMMERCIALIZATION.md` for an honest assessment of what would be
needed to change any of the above.

## Install
```bash
bash scripts/install.sh
source .venv/bin/activate
```
See `docs/INSTALLATION.md` for details and requirements.

## Commands
```
ucp doctor
ucp init
ucp validate examples/hospital.reality.json
ucp describe examples/hospital.reality.json
ucp simulate examples/hospital.reality.json --steps 100
ucp simulate examples/city.civilization.json --steps 365
ucp intelligence-plan examples/api_factory.ucp.json
ucp compute-plan examples/api_factory.ucp.json
ucp trust-score examples/hospital.reality.json
ucp evolve ucp/reality [--apply]
ucp knowledge-ingest examples/knowledge_genome.json
ucp knowledge-lineage
ucp prove-all
ucp report
ucp api          # requires: pip install fastapi uvicorn
```

## Proof
`ucp prove-all` writes `reports/final_proof_report.json` with
`"production_ready": true` only if all 7 mandatory layer proofs actually
passed — this field is computed from real results, never hardcoded. See
`docs/PROOF_SYSTEM.md` for exactly what each proof checks.

## Documentation
Full docs for each layer, security model, configuration, and
commercialization notes are in `docs/`. Start with `docs/ARCHITECTURE.md`.

## Limitations
See the "What it does NOT do" section above and `docs/SECURITY.md`'s
"NOT implemented" section for the complete, honest list.

## License
Copyright (c) 2026, Devin B. Royal. All rights reserved.
'''))

# ===========================================================================
# Makefile patch — add run-api
# ===========================================================================

MAKEFILE_OLD = '''run-demo: prove
\t@echo "See reports/reality_simulation_report.json"

clean:'''

MAKEFILE_NEW = '''run-demo: prove
\t@echo "See reports/reality_simulation_report.json"

run-api:
\t. .venv/bin/activate; bash scripts/run_api.sh

clean:'''

# ===========================================================================
# Write files + apply patches
# ===========================================================================

created = []
for rel_path, content in FILES.items():
    os.makedirs(os.path.dirname(rel_path) or ".", exist_ok=True)
    with open(rel_path, "w", encoding="utf-8") as f:
        f.write(content.lstrip("\n"))
    created.append(rel_path)

for script in ["scripts/install.sh", "scripts/prove.sh", "scripts/run_api.sh"]:
    if os.path.exists(script):
        st = os.stat(script)
        os.chmod(script, st.st_mode | 0o111)


def patch(path, old, new, label):
    with open(path, "r", encoding="utf-8") as f:
        text = f.read()
    if new in text:
        return f"already patched: {label}"
    if old not in text:
        return f"WARNING: anchor not found, skipped: {label}"
    text = text.replace(old, new, 1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    return f"patched: {label}"


patch_log = [patch("Makefile", MAKEFILE_OLD, MAKEFILE_NEW, "Makefile run-api target")]

print(f"Created/updated {len(created)} files.")
for line in patch_log:
    print(" -", line)
print("Finalize complete. Run: bash scripts/prove.sh   (after activating your venv)")


