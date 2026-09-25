# Copyright © 2026 Devin B. Royal. All Rights Reserved.
"""
Enhanced test suite for RoyalUnifiedPlatform.
Covers: tier catalog, admin audit export, admin usage summary, admin compliance exports,
        API key listing, usage events listing, Stripe webhook stub, and RBAC enforcement.
"""
import os
import sys
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
API_ROOT = ROOT / "services" / "api-gateway"
sys.path.insert(0, str(API_ROOT))
os.environ["DATABASE_URL"] = f"sqlite:///{ROOT / 'build' / 'test-enhanced.db'}"
os.environ["JWT_SECRET"] = "enhanced-test-secret-that-is-longer-than-thirty-two-characters"
os.environ["EXPORT_SIGNING_SECRET"] = "enhanced-export-secret-that-is-long-enough-for-tests"
os.environ["ADMIN_BOOTSTRAP_PASSWORD"] = "AdminBootstrapPassword123!"

from fastapi.testclient import TestClient  # noqa: E402
from app.main import app, bootstrap_admin  # noqa: E402
from app.config import get_settings  # noqa: E402
from app.store import initialize_database  # noqa: E402


def fresh_client() -> TestClient:
    get_settings.cache_clear()
    db_path = ROOT / "build" / "test-enhanced.db"
    db_path.parent.mkdir(exist_ok=True)
    if db_path.exists():
        db_path.unlink()
    initialize_database()
    try:
        bootstrap_admin()
    except Exception:
        pass
    return TestClient(app)


def auth_headers(tok: str) -> dict:
    return {"Authorization": f"Bearer {tok}", "x-request-id": "test-enhanced"}


def register_and_key(c: TestClient, email: str = "user@enhanced.com") -> tuple[str, str, str]:
    res = c.post("/api/v1/auth/register", json={"email": email, "password": "StrongPassword123!"})
    assert res.status_code == 200, res.text
    tok = res.json()["access_token"]
    key_res = c.post("/api/v1/api-keys", json={"name": "test-key"}, headers=auth_headers(tok))
    assert key_res.status_code == 200, key_res.text
    body = key_res.json()
    return tok, body["api_key"], body["id"]


def admin_token(c: TestClient) -> str:
    res = c.post("/api/v1/auth/login", json={
        "email": "admin@example.com",
        "password": "AdminBootstrapPassword123!",
    })
    assert res.status_code == 200, res.text
    return res.json()["access_token"]


# ── Tier catalog ──────────────────────────────────────────────────────────────
def test_billing_tiers_catalog():
    c = fresh_client()
    res = c.get("/api/v1/billing/tiers")
    assert res.status_code == 200
    tiers = res.json()["tiers"]
    tier_names = [t["tier"] for t in tiers]
    assert "free" in tier_names
    assert "starter" in tier_names
    assert "growth" in tier_names
    assert "enterprise" in tier_names
    assert "on_prem" in tier_names
    for t in tiers:
        assert "display_name" in t
        assert "monthly_quota" in t
        assert "features" in t
        assert isinstance(t["features"], list)


# ── API key listing ───────────────────────────────────────────────────────────
def test_api_key_listing():
    c = fresh_client()
    tok, api_key, key_id = register_and_key(c)
    res = c.get("/api/v1/api-keys", headers=auth_headers(tok))
    assert res.status_code == 200
    keys = res.json()["api_keys"]
    assert len(keys) == 1
    assert keys[0]["id"] == key_id
    assert keys[0]["is_active"] == 1
    # Revoke and verify listing shows revoked
    c.delete(f"/api/v1/api-keys/{key_id}", headers=auth_headers(tok))
    res2 = c.get("/api/v1/api-keys", headers=auth_headers(tok))
    assert res2.status_code == 200
    assert res2.json()["api_keys"][0]["is_active"] == 0


# ── Usage events listing ──────────────────────────────────────────────────────
def test_usage_events_listing():
    c = fresh_client()
    tok, api_key, _ = register_and_key(c, "usage-events@enhanced.com")
    c.post("/api/v1/billing/tier", json={"tier": "starter"}, headers=auth_headers(tok))
    c.post("/api/v1/metered-usage", json={"endpoint": "/test", "units": 5}, headers={"X-API-Key": api_key})
    c.post("/api/v1/metered-usage", json={"endpoint": "/test2", "units": 3}, headers={"X-API-Key": api_key})
    res = c.get("/api/v1/usage-events", headers=auth_headers(tok))
    assert res.status_code == 200
    events = res.json()["usage_events"]
    assert len(events) == 2
    total_units = sum(e["units"] for e in events)
    assert total_units == 8


# ── Admin: users ──────────────────────────────────────────────────────────────
def test_admin_users_endpoint():
    c = fresh_client()
    register_and_key(c, "customer1@enhanced.com")
    register_and_key(c, "customer2@enhanced.com")
    tok = admin_token(c)
    res = c.get("/api/v1/admin/users", headers=auth_headers(tok))
    assert res.status_code == 200
    emails = [u["email"] for u in res.json()["users"]]
    assert "customer1@enhanced.com" in emails
    assert "customer2@enhanced.com" in emails


# ── Admin: audit events ───────────────────────────────────────────────────────
def test_admin_audit_events():
    c = fresh_client()
    register_and_key(c, "audited@enhanced.com")
    tok = admin_token(c)
    res = c.get("/api/v1/admin/audit-events", headers=auth_headers(tok))
    assert res.status_code == 200
    body = res.json()
    assert "audit_events" in body
    assert "count" in body
    actions = [e["action"] for e in body["audit_events"]]
    assert any("auth." in a for a in actions)


# ── Admin: usage summary ──────────────────────────────────────────────────────
def test_admin_usage_summary():
    c = fresh_client()
    tok_c, api_key, _ = register_and_key(c, "metered@enhanced.com")
    c.post("/api/v1/billing/tier", json={"tier": "starter"}, headers=auth_headers(tok_c))
    c.post("/api/v1/metered-usage", json={"endpoint": "/summary-test", "units": 10}, headers={"X-API-Key": api_key})
    tok = admin_token(c)
    res = c.get("/api/v1/admin/usage-summary", headers=auth_headers(tok))
    assert res.status_code == 200
    body = res.json()
    assert body["total_units"] >= 10
    assert "by_tier" in body
    assert "active_api_keys" in body


# ── Admin: compliance exports ─────────────────────────────────────────────────
def test_admin_compliance_exports():
    c = fresh_client()
    tok_c, _, _ = register_and_key(c, "exporter@enhanced.com")
    c.get("/api/v1/compliance/export", headers=auth_headers(tok_c))
    tok = admin_token(c)
    res = c.get("/api/v1/admin/compliance-exports", headers=auth_headers(tok))
    assert res.status_code == 200
    body = res.json()
    assert "exports" in body
    assert body["count"] >= 1


# ── RBAC: non-admin cannot access admin endpoints ─────────────────────────────
def test_rbac_non_admin_blocked():
    c = fresh_client()
    tok, _, _ = register_and_key(c, "nonadmin@enhanced.com")
    for path in ["/api/v1/admin/users", "/api/v1/admin/audit-events", "/api/v1/admin/usage-summary", "/api/v1/admin/compliance-exports"]:
        res = c.get(path, headers=auth_headers(tok))
        assert res.status_code == 403, f"Expected 403 for {path}, got {res.status_code}"


# ── Stripe webhook stub ───────────────────────────────────────────────────────
def test_stripe_webhook_stub():
    c = fresh_client()
    payload = json.dumps({
        "type": "checkout.session.completed",
        "data": {"object": {"customer_email": "test@example.com", "metadata": {"tier": "starter"}}},
    })
    res = c.post("/api/v1/billing/webhook", content=payload, headers={"Content-Type": "application/json"})
    assert res.status_code == 200
    assert res.json()["received"] is True
    assert res.json()["event_type"] == "checkout.session.completed"


# ── Unauthenticated access blocked ───────────────────────────────────────────
def test_unauthenticated_access_blocked():
    c = fresh_client()
    for path in ["/api/v1/me", "/api/v1/api-keys", "/api/v1/compliance/export", "/api/v1/analytics/summary"]:
        res = c.get(path)
        assert res.status_code == 401, f"Expected 401 for {path}, got {res.status_code}"
        assert "error" in res.json()


# ── Health and readiness ──────────────────────────────────────────────────────
def test_health_and_readiness():
    c = fresh_client()
    health = c.get("/api/v1/health")
    assert health.status_code == 200
    assert health.json()["status"] == "ok"
    ready = c.get("/api/v1/ready")
    assert ready.status_code == 200
    assert ready.json()["ready"] is True


# ── Tenant isolation: admin audit events scoped ───────────────────────────────
def test_tenant_isolation_usage_events():
    c = fresh_client()
    tok_a, key_a, _ = register_and_key(c, "tenant-a-enhanced@example.com")
    tok_b, key_b, _ = register_and_key(c, "tenant-b-enhanced@example.com")
    c.post("/api/v1/billing/tier", json={"tier": "starter"}, headers=auth_headers(tok_a))
    c.post("/api/v1/billing/tier", json={"tier": "starter"}, headers=auth_headers(tok_b))
    c.post("/api/v1/metered-usage", json={"endpoint": "/a-only", "units": 7}, headers={"X-API-Key": key_a})
    c.post("/api/v1/metered-usage", json={"endpoint": "/b-only", "units": 3}, headers={"X-API-Key": key_b})
    events_a = c.get("/api/v1/usage-events", headers=auth_headers(tok_a)).json()["usage_events"]
    events_b = c.get("/api/v1/usage-events", headers=auth_headers(tok_b)).json()["usage_events"]
    endpoints_a = [e["endpoint"] for e in events_a]
    endpoints_b = [e["endpoint"] for e in events_b]
    assert "/a-only" in endpoints_a
    assert "/b-only" not in endpoints_a
    assert "/b-only" in endpoints_b
    assert "/a-only" not in endpoints_b


# Copyright © 2026 Devin B. Royal. All Rights Reserved.
