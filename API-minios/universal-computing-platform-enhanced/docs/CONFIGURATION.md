<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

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
