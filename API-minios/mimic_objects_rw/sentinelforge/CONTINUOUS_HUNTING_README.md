# SentinelForge Continuous Hunting Mode

SentinelForge should always hunt, but it must not recursively call itself forever.

## Correct model

- `sentinelforge_hunterd.sh` is the only infinite loop.
- `main.sh` performs one scan cycle.
- Drift detection must exclude generated outputs.
- Failures trigger bounded backoff instead of immediate recursive restart.
- Missing optional tools are skipped and recorded, not allowed to cascade.

## Commands

```bash
cd /Users/cr/sentinelforge
./huntctl.sh start
./huntctl.sh status
./huntctl.sh logs
./huntctl.sh stop
```

## Required `.env`

```bash
TARGET_URL=https://your-authorized-target.example
HUNT_INTERVAL_SECONDS=90
HUNT_MAX_RUNTIME_SECONDS=900
HUNT_BACKOFF_MAX_SECONDS=900
```

Do not use `api.example.com`.

# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
