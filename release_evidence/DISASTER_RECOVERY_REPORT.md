# DISASTER RECOVERY REPORT
**Copyright © 2026 Devin B. Royal. All Rights Reserved.**
**Version:** 1.0.0
**Date:** 2026-09-24

---

## RECOVERY OBJECTIVES

| Tier | Service | RTO Target | RPO Target |
|------|---------|-----------|-----------|
| Critical | RoyalUnifiedPlatform (SaaS) | < 30 minutes | < 1 hour |
| Critical | API Gateway | < 15 minutes | Stateless |
| High | Provenance API | < 30 minutes | < 24 hours |
| High | Factory/SPOS | < 15 minutes | < 24 hours |
| Medium | UPRS | < 60 minutes | < 24 hours |
| Low | UCP, ThreatShield | < 4 hours | Restart only |

---

## RECOVERY PROCEDURES

### Scenario 1: RoyalUnifiedPlatform Service Failure

**Detection:** Health check `GET /api/v1/health` returns non-200.

**Step 1 — Restart service:**
```bash
# Docker Compose
docker-compose -f production/docker-compose.production.yml restart api

# Kubernetes
kubectl rollout restart deployment/royal-unified-platform -n java1kind
```

**Step 2 — If restart fails, restore from last known good:**
```bash
helm rollback java1kind 1 --namespace java1kind --wait
```

**Step 3 — If database corrupted (SQLite):**
```bash
# Stop service
docker-compose stop api

# Verify backup integrity
sqlite3 backups/factory-latest.db "PRAGMA integrity_check;"

# Restore
cp backups/factory-latest.db .factory_state/factory.db

# Restart
docker-compose start api
```

**Step 4 — If PostgreSQL unavailable:**
```bash
# Check connection
psql "${DATABASE_URL}" -c "SELECT 1;"

# Failover to replica (if configured)
export DATABASE_URL="${DATABASE_URL_REPLICA}"
docker-compose restart api

# Restore from backup
pg_restore -h localhost -U royal_platform -d royal_platform backups/rup-latest.dump
```

---

### Scenario 2: API Gateway Key Compromise

**Detection:** Unexpected 401 responses or unauthorized audit log entries.

**Step 1 — Immediately rotate gateway key:**
```bash
export NEW_KEY=$(openssl rand -base64 32)
# Update environment variable and restart
GATEWAY_AUTH_KEY="$NEW_KEY" docker-compose restart api-gateway
```

**Step 2 — Audit the log for unauthorized access:**
```bash
grep '"auth_result":"fail"' services/api_gateway/audit_log.jsonl | tail -100
```

**Step 3 — Rotate all dependent API keys:**
```bash
# Via SPOS CLI
./factory tenant list | xargs -I{} ./factory apikey rotate {}
```

---

### Scenario 3: Factory State Database Corruption

**Detection:** `./factory status` fails, SQLite integrity check fails.

**Step 1 — Verify corruption:**
```bash
sqlite3 .factory_state/factory.db "PRAGMA integrity_check;"
```

**Step 2 — Stop all factory services:**
```bash
bash API_SUPERVISOR.SH stop
```

**Step 3 — Restore from backup:**
```bash
cp backups/factory-$(date +%Y%m%d).db .factory_state/factory.db
# Verify restored DB
sqlite3 .factory_state/factory.db "PRAGMA integrity_check;"
```

**Step 4 — Restart and verify:**
```bash
bash API_SUPERVISOR.SH start
bash API_SUPERVISOR.SH status
./factory status
```

---

### Scenario 4: Provenance API Database Loss

**Detection:** Provenance verification returns `valid: false` for known-valid artifacts.

**Step 1 — Restore PostgreSQL:**
```bash
# Create fresh database
psql -h localhost -U postgres -c "CREATE DATABASE provenance;"
psql -h localhost -U postgres -c "CREATE USER provenance WITH PASSWORD '${POSTGRES_PASSWORD}';"
psql -h localhost -U postgres -c "GRANT ALL ON DATABASE provenance TO provenance;"

# Restore schema
psql -h localhost -U provenance -d provenance < migrations/001_init.sql

# Restore data
psql -h localhost -U provenance -d provenance < backups/prov-latest.sql
```

**Step 2 — Verify restoration:**
```bash
# Run integration tests against restored DB
node --test tests/routes.test.mjs
```

---

### Scenario 5: Secrets Exposure

**If a secret is suspected to have been exposed:**

**Step 1 — Immediately invalidate exposed secret:**
- JWT_SECRET: Rotate → invalidates all existing tokens (users must re-login)
- API keys: Revoke via `./factory apikey revoke <key_id>` or RUP admin endpoint
- STRIPE_SECRET_KEY: Rotate in Stripe Dashboard
- GATEWAY_AUTH_KEY: Rotate and restart gateway

**Step 2 — Audit access logs:**
```bash
# Gateway audit log
cat services/api_gateway/audit_log.jsonl | python3 -c "
import sys, json
for line in sys.stdin:
    try:
        e = json.loads(line)
        if e.get('status', 200) < 400:
            print(e)
    except: pass
" | tail -1000
```

**Step 3 — Notify affected tenants** (if customer data accessed).

**Step 4 — File incident report** with timestamp, scope, remediation actions.

---

## BACKUP PROCEDURES

### Automated Backup Script

```bash
#!/bin/bash
# backup.sh — Run daily via cron: 0 2 * * * /path/to/backup.sh
BACKUP_DIR="/backups/java1kind/$(date +%Y%m%d)"
mkdir -p "$BACKUP_DIR"

# Factory state
cp .factory_state/factory.db "$BACKUP_DIR/factory.db"
cp -r .factory_state/attestations/ "$BACKUP_DIR/attestations/"
cp -r .factory_state/metering/ "$BACKUP_DIR/metering/"

# RUP PostgreSQL
pg_dump "${DATABASE_URL}" > "$BACKUP_DIR/rup.dump"

# Provenance PostgreSQL  
pg_dump "${PROVENANCE_DB_URL}" > "$BACKUP_DIR/provenance.dump"

# Verify backups
sqlite3 "$BACKUP_DIR/factory.db" "PRAGMA integrity_check;" | grep -q "^ok$"
echo "Backup completed: $BACKUP_DIR"
```

### Backup Retention Policy
- Daily backups: retain 30 days
- Weekly backups: retain 12 weeks
- Monthly backups: retain 12 months

---

## CURRENT RECOVERY GAPS

| Gap | Risk | Remediation |
|-----|------|-------------|
| No automated backup script in repo | MEDIUM | Add `production/scripts/backup.sh` |
| No WAL archiving configured in PostgreSQL | HIGH | Set `archive_mode=on` in `postgresql.conf` |
| Factory state not replicated | MEDIUM | Add object storage sync to factory pipeline |
| No cross-region backup | HIGH | Add S3 cross-region replication for production |
| No tested recovery runbook with actual timings | MEDIUM | Execute recovery drill before production launch |

**Note:** Recovery procedures above have NOT been executed in this session. They represent documented procedures based on the architecture. A formal recovery drill must be performed before production go-live.
