Copyright © 2026 Devin B. Royal. All Rights Reserved.

# Runbook

## Local Development Startup

```bash
cd RoyalUnifiedPlatform
chmod +x royal_platform_build.sh
./royal_platform_build.sh --bootstrap   # Create venv, install deps
./royal_platform_build.sh --build       # Compile and validate
./royal_platform_build.sh --test        # Run 18 tests
./royal_platform_build.sh --run         # Start API on :8000
```

Open:
- API docs: http://localhost:8000/docs
- Health: http://localhost:8000/api/v1/health
- Metrics: http://localhost:8000/metrics
- Dashboard: open `apps/web-dashboard/index.html` in browser
- Admin: open `apps/admin-console/index.html` in browser

## Docker Compose Startup

```bash
cp .env.example .env
# Edit .env with real secrets
./royal_platform_build.sh --docker      # Build images
docker compose up
```

Services:
- API gateway: http://localhost:8000
- Web dashboard: http://localhost:5173
- Admin console: http://localhost:5174

## Health Checks

```bash
curl http://localhost:8000/api/v1/health
curl http://localhost:8000/api/v1/ready
curl http://localhost:8000/metrics
```

Expected health response:
```json
{"status": "ok", "service": "api-gateway", "environment": "local"}
```

## Admin Bootstrap

On first startup, the platform creates an admin user using `ADMIN_BOOTSTRAP_EMAIL` and `ADMIN_BOOTSTRAP_PASSWORD` from the environment. Change these before production deployment.

Default admin credentials (local only):
- Email: `admin@example.com`
- Password: `ChangeMeAdminPassword123!`

## Incident Response

### Suspected credential compromise
1. Rotate `JWT_SECRET` and `EXPORT_SIGNING_SECRET` immediately.
2. Revoke all API keys via admin console or database.
3. Force re-login for all users (JWT rotation invalidates existing tokens).
4. Export compliance records for the affected time window.
5. Inspect structured logs by request ID.
6. Redeploy from a clean image with new secrets.

### Quota exhaustion
1. Check `/api/v1/me` for current usage.
2. Upgrade billing tier via `/api/v1/billing/tier`.
3. Review usage events at `/api/v1/usage-events`.

### Database issues
1. Check `docker compose logs api-gateway`.
2. Verify `DATABASE_URL` is correct.
3. For SQLite: check file permissions on the data volume.
4. For PostgreSQL: verify connection string, credentials, and network access.

### High error rate
1. Check `/api/v1/health` and `/api/v1/ready`.
2. Review structured logs for `"unhandled_exception"` events.
3. Check Prometheus metrics at `/metrics` for error counters.

## Backup and Recovery

### SQLite (local/dev)
```bash
cp royal_unified_platform.db royal_unified_platform.db.bak
```

### PostgreSQL (production)
Use managed backup features of your cloud provider. Enable point-in-time recovery.

## Deployment

### Kubernetes (Helm)
```bash
helm upgrade --install royal-unified-platform infra/helm/royal-unified-platform \
  --namespace royal-unified-platform \
  --create-namespace \
  --set image.tag=<version>
```

### Terraform
```bash
cd infra/terraform
terraform init
terraform plan
terraform apply
```

Copyright © 2026 Devin B. Royal. All Rights Reserved.
