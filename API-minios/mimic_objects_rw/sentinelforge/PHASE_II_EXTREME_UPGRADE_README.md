# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

# SentinelForge Phase II Extreme Upgrade

SentinelForge now runs as an always-hunting autonomous daemon with bounded cycles, drift-burst escalation, semaphore-controlled parallel execution, AI hypothesis generation, JWT/OAuth protocol stress verification, and visual drift detection.

## Commands

```bash
cd $HOME/sentinelforge
./phase2_selftest.sh
./huntctl.sh start
./huntctl.sh status
./huntctl.sh logs
./huntctl.sh stop
```

## Required `.env`

```bash
TARGET_URL=https://your-authorized-target
HUNT_INTERVAL_SECONDS=120
HUNT_MAX_RUNTIME_SECONDS=1200
HUNT_BACKOFF_MAX_SECONDS=900
DRIFT_BURST_THRESHOLD=50
SF_PARALLEL_MAX=4
OLLAMA_MODEL=llama3.1:8b
AUTH_FORGE_TIMEOUT=8
AUTH_FORGE_MAX_TESTS=50
```

## Auth Forge inputs

- `$HOME/sentinelforge/config/tokens.txt`
- `$HOME/sentinelforge/config/auth_endpoints.txt`

Only place tokens and endpoints for systems you own or are explicitly authorized to test.

## Operational model

Correct loop:

```text
hunter daemon -> one bounded main.sh cycle -> Phase II enrichment/escalation -> cooldown/backoff -> next cycle
```

Incorrect loop:

```text
main.sh -> sentinel -> vault -> main.sh -> sentinel -> vault -> recursion storm
```

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
