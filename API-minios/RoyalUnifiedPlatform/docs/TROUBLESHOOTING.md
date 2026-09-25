Copyright © 2026 Devin B. Royal. All Rights Reserved.

# Troubleshooting

## Bootstrap Issues

**Problem:** `./royal_platform_build.sh --bootstrap` fails  
**Solutions:**
- Verify Python 3.10+ is installed: `python3 --version`
- Set `PYTHON_BIN` to a specific interpreter: `PYTHON_BIN=python3.12 ./royal_platform_build.sh --bootstrap`
- Check network access for pip downloads
- If venv is stale (Python 3.9), the script will recreate it automatically

**Problem:** `pip install` fails with SSL errors  
**Solution:** Update pip: `python3 -m pip install --upgrade pip`

## Authentication Issues

**Problem:** JWT validation fails with "Invalid token"  
**Solutions:**
- Verify `JWT_SECRET`, `JWT_ISSUER`, and `JWT_AUDIENCE` match across all services
- Check token expiry (default 15 minutes)
- Ensure the token is passed as `Authorization: Bearer <token>`

**Problem:** Admin login fails  
**Solutions:**
- Verify `ADMIN_BOOTSTRAP_EMAIL` and `ADMIN_BOOTSTRAP_PASSWORD` match what was set at startup
- Check that the admin user was bootstrapped: look for `admin_bootstrap_skipped` in logs
- If the DB was recreated, the admin user needs to be re-bootstrapped

**Problem:** API key authentication fails  
**Solutions:**
- Verify the key is passed as `X-API-Key: <key>` header
- Check that the key has not been revoked
- Verify the key was copied correctly (shown only once at creation)

## Quota and Billing Issues

**Problem:** 429 "Quota exceeded"  
**Solutions:**
- Check current usage: `GET /api/v1/me`
- Upgrade tier: `POST /api/v1/billing/tier` with `{"tier": "starter"}`
- Review usage events: `GET /api/v1/usage-events`

**Problem:** Billing tier update not reflected  
**Solution:** Re-fetch `/api/v1/me` — the subscription is updated immediately

## Docker Issues

**Problem:** Docker healthcheck fails  
**Solutions:**
- Check logs: `docker compose logs api-gateway`
- Verify the API gateway started: `docker compose ps`
- Check that port 8000 is not already in use

**Problem:** Container build fails  
**Solutions:**
- Ensure Docker is running: `docker info`
- Check Dockerfile syntax: `docker build services/api-gateway`
- Verify `.dockerignore` is not excluding required files

## Database Issues

**Problem:** SQLite "unable to open database file"  
**Solutions:**
- Check file permissions on the data directory
- For Docker: verify the volume is mounted correctly
- Run `./royal_platform_build.sh --clean` to remove stale DB files

**Problem:** PostgreSQL connection refused  
**Solutions:**
- Verify `DATABASE_URL` format: `postgresql://user:password@host:5432/dbname`
- Check network connectivity to the database host
- Verify credentials and database name

## Security Scan Issues

**Problem:** `--security-scan` reports potential secrets  
**Solutions:**
- Review the flagged patterns — they may be false positives in documentation
- If real secrets are found, rotate them immediately
- Remove committed secrets from git history using `git filter-branch` or BFG Repo Cleaner

**Problem:** `pip-audit` reports vulnerabilities  
**Solutions:**
- Update the affected package in `requirements-prod.txt`
- Run `./royal_platform_build.sh --bootstrap` to reinstall
- If no fix is available, document the risk and monitor for updates

## Test Failures

**Problem:** Tests fail with "Email already registered"  
**Solution:** Each test function creates a fresh DB via `fresh_client()` / `client()`. If tests share state, ensure each test uses a unique email address.

**Problem:** Tests fail with "JWT secret must be at least 32 characters"  
**Solution:** Ensure `JWT_SECRET` env var is set to 32+ characters in the test environment.

Copyright © 2026 Devin B. Royal. All Rights Reserved.
