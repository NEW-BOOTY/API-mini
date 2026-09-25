# Copyright © 2026 Devin B. Royal. All Rights Reserved.
import os
import sys
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
API_ROOT = ROOT / "services" / "api-gateway"
sys.path.insert(0, str(API_ROOT))
os.environ["DATABASE_URL"] = f"sqlite:///{ROOT / 'build' / 'test-platform.db'}"
os.environ["JWT_SECRET"] = "test-secret-that-is-longer-than-thirty-two-characters"
os.environ["EXPORT_SIGNING_SECRET"] = "test-export-secret-that-is-long-enough"
os.environ["ADMIN_BOOTSTRAP_PASSWORD"] = "AdminBootstrapPassword123!"

from fastapi.testclient import TestClient  # noqa: E402

from app.main import app, bootstrap_admin  # noqa: E402
from app.config import get_settings  # noqa: E402
from app.store import initialize_database  # noqa: E402


def client() -> TestClient:
    get_settings.cache_clear()
    db_path = ROOT / "build" / "test-platform.db"
    db_path.parent.mkdir(exist_ok=True)
    if db_path.exists():
        db_path.unlink()
    initialize_database()
    try:
        bootstrap_admin()
    except Exception:
        pass
    return TestClient(app)


def auth_headers(token: str) -> dict:
    return {"Authorization": f"Bearer {token}", "x-request-id": "test-request"}


def register_and_key(c: TestClient, email: str = "customer@example.com") -> tuple[str, str, str]:
    res = c.post("/api/v1/auth/register", json={"email": email, "password": "StrongPassword123!"})
    assert res.status_code == 200, res.text
    token = res.json()["access_token"]
    key_res = c.post("/api/v1/api-keys", json={"name": "primary"}, headers=auth_headers(token))
    assert key_res.status_code == 200, key_res.text
    body = key_res.json()
    return token, body["api_key"], body["id"]


def test_register_login_jwt_validation_and_json_errors():
    c = client()
    reg = c.post("/api/v1/auth/register", json={"email": "user@example.com", "password": "StrongPassword123!"})
    assert reg.status_code == 200
    login = c.post("/api/v1/auth/login", json={"email": "user@example.com", "password": "StrongPassword123!"})
    assert login.status_code == 200
    me = c.get("/api/v1/me", headers=auth_headers(login.json()["access_token"]))
    assert me.status_code == 200
    assert me.json()["subscription"]["tier"] == "free"
    bad = c.get("/api/v1/me")
    assert bad.status_code == 401
    assert bad.json()["error"]["code"] == "http_error"


def test_api_key_creation_revocation_metering_and_quota():
    c = client()
    token, api_key, key_id = register_and_key(c)
    tier = c.post("/api/v1/billing/tier", json={"tier": "starter"}, headers=auth_headers(token))
    assert tier.json()["monthly_quota"] == 10000
    metered = c.post("/api/v1/metered-usage", json={"endpoint": "/unit-test", "units": 7}, headers={"X-API-Key": api_key})
    assert metered.status_code == 200
    assert metered.json()["subscription"]["used_units"] == 7
    revoke = c.delete(f"/api/v1/api-keys/{key_id}", headers=auth_headers(token))
    assert revoke.status_code == 200
    rejected = c.post("/api/v1/metered-usage", json={"endpoint": "/unit-test", "units": 1}, headers={"X-API-Key": api_key})
    assert rejected.status_code == 401


def test_billing_tier_logic_and_quota_enforcement():
    c = client()
    token, api_key, _ = register_and_key(c)
    c.post("/api/v1/billing/tier", json={"tier": "free"}, headers=auth_headers(token))
    over = c.post("/api/v1/metered-usage", json={"endpoint": "/expensive", "units": 101}, headers={"X-API-Key": api_key})
    assert over.status_code == 429
    checkout = c.post("/api/v1/billing/checkout", json={"tier": "enterprise", "success_url": "https://example.com/s", "cancel_url": "https://example.com/c"}, headers=auth_headers(token))
    assert "enterprise" in checkout.json()["url"]


def test_compliance_exports_audit_logging_unicode_research_and_provenance():
    c = client()
    token, api_key, _ = register_and_key(c)
    unicode_res = c.post("/api/v1/research/unicode", json={"seed": "royal", "length": 12}, headers={"X-API-Key": api_key})
    assert unicode_res.status_code == 200
    assert unicode_res.json()["seed_hash"]
    report = c.post("/api/v1/research/report", json={"objective": "market readiness", "context": "saas compliance"}, headers={"X-API-Key": api_key})
    assert report.status_code == 200
    assert report.json()["provenance_hash"]
    cert = c.post("/api/v1/provenance/certificates", json={"artifact_id": "artifact-1", "metadata": {"version": "1.0"}}, headers=auth_headers(token))
    assert cert.status_code == 200
    assert cert.json()["signature"]
    export = c.get("/api/v1/compliance/export", headers=auth_headers(token))
    assert export.status_code == 200
    assert export.json()["signature"]


def test_health_frontend_admin_and_docker_readiness_artifacts():
    c = client()
    assert c.get("/api/v1/health").json()["status"] == "ok"
    assert c.get("/api/v1/ready").json()["ready"] is True
    web = (ROOT / "apps" / "web-dashboard" / "index.html").read_text()
    admin = (ROOT / "apps" / "admin-console" / "index.html").read_text()
    desktop = (ROOT / "apps" / "desktop-client" / "index.html").read_text()
    assert "login-form" in web
    assert "customer-dashboard" in web
    assert "admin-console" in admin
    assert "desktop-client" in desktop
    assert (ROOT / "docker-compose.yml").exists()


def test_tenant_isolation_for_provenance_and_exports():
    c = client()
    token_a, api_key_a, _ = register_and_key(c, "tenant-a@example.com")
    token_b, api_key_b, _ = register_and_key(c, "tenant-b@example.com")
    tenant_a = c.get("/api/v1/tenant", headers=auth_headers(token_a)).json()
    tenant_b = c.get("/api/v1/tenant", headers=auth_headers(token_b)).json()
    assert tenant_a["id"] != tenant_b["id"]
    c.post("/api/v1/research/report", json={"objective": "tenant a report"}, headers={"X-API-Key": api_key_a})
    cert_a = c.post("/api/v1/provenance/certificates", json={"artifact_id": "shared-artifact", "metadata": {"tenant": "a"}}, headers=auth_headers(token_a))
    cert_b = c.post("/api/v1/provenance/certificates", json={"artifact_id": "shared-artifact", "metadata": {"tenant": "b"}}, headers=auth_headers(token_b))
    assert cert_a.json()["metadata_hash"] != cert_b.json()["metadata_hash"]
    verify_a = c.get("/api/v1/provenance/certificates/shared-artifact", headers=auth_headers(token_a)).json()
    verify_b = c.get("/api/v1/provenance/certificates/shared-artifact", headers=auth_headers(token_b)).json()
    assert json.loads(verify_a["certificate"])["metadata_hash"] == cert_a.json()["metadata_hash"]
    assert json.loads(verify_b["certificate"])["metadata_hash"] == cert_b.json()["metadata_hash"]
    export_a = c.get("/api/v1/compliance/export", headers=auth_headers(token_a)).json()
    export_b = c.get("/api/v1/compliance/export", headers=auth_headers(token_b)).json()
    assert tenant_a["id"] in export_a["payload"]
    assert tenant_a["id"] not in export_b["payload"]


# Copyright © 2026 Devin B. Royal. All Rights Reserved.
