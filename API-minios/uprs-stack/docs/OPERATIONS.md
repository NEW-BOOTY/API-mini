# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
# Operations

## Health checks
- API: GET /healthz
- Readiness: GET /readiness
- Metrics: GET /metrics

## Self-healing
- Compose healthchecks restart unhealthy containers.
- If schema changes, purge volumes and rebuild:
```
podman-compose down
podman volume rm uprs-pgdata
podman-compose up -d --build
```

## Migrations
- Idempotent SQL ensures single application.
- To re-apply after recovery, re-run bootstrap or restart services.
