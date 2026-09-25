<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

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
