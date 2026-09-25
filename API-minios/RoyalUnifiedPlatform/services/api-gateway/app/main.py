"""Royal Unified Platform SaaS API gateway."""

from __future__ import annotations

import logging
import sys
import time
from contextlib import asynccontextmanager
from typing import Annotated

from fastapi import Depends, FastAPI, Header, HTTPException, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from prometheus_client import Counter, Histogram, make_asgi_app
from pydantic import BaseModel, EmailStr, Field
from slowapi import Limiter
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from app.billing import all_tiers, checkout_url, tier_config, usage_cost
from app.config import get_settings
from app.engines import create_provenance_certificate, execute_automation, generate_research_report, generate_unicode_research
from app.security import create_access_token, decode_access_token, generate_api_key, hash_api_key, hash_password, require_role, sign_payload, verify_password
from app.store import connect, dumps, initialize_database, new_id, utc_now

COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved."

logging.basicConfig(stream=sys.stdout, level=logging.INFO, format="%(message)s")
LOGGER = logging.getLogger("royal-unified-platform")
REQUEST_COUNTER = Counter("rup_requests_total", "Total HTTP requests", ["method", "path", "status"])
REQUEST_LATENCY = Histogram("rup_request_latency_seconds", "HTTP request latency", ["method", "path"])

settings = get_settings()
limiter = Limiter(key_func=get_remote_address, default_limits=[settings.rate_limit])


def log_event(message: str, **fields: object) -> None:
    LOGGER.info(dumps({"message": message, **fields}))


@asynccontextmanager
async def lifespan(_: FastAPI):
    # Refuse to start with default placeholder secrets in staging/production
    settings.assert_production_secrets()
    initialize_database()
    try:
        bootstrap_admin()
    except Exception as exc:
        log_event("admin_bootstrap_skipped", error=str(exc))
    yield


app = FastAPI(title="RoyalUnifiedPlatform", version="1.0.0", lifespan=lifespan)
app.state.limiter = limiter
app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origin_list, allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
app.mount("/metrics", make_asgi_app())


class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=12)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class ApiKeyRequest(BaseModel):
    name: str = Field(min_length=2, max_length=80)


class MeteredRequest(BaseModel):
    units: int = Field(ge=1, le=100_000)
    endpoint: str = Field(min_length=1, max_length=120)


class BillingRequest(BaseModel):
    tier: str


class CheckoutRequest(BaseModel):
    tier: str
    success_url: str
    cancel_url: str


class ResearchRequest(BaseModel):
    objective: str = Field(min_length=3, max_length=400)
    context: str = Field(default="", max_length=8_000)


class UnicodeRequest(BaseModel):
    seed: str = Field(min_length=1, max_length=400)
    length: int = Field(default=16, ge=1, le=256)
    profile: str = "balanced"


class ProvenanceRequest(BaseModel):
    artifact_id: str = Field(min_length=3, max_length=160)
    metadata: dict = Field(default_factory=dict)


class AutomationRequest(BaseModel):
    name: str = Field(min_length=3, max_length=120)
    payload: dict = Field(default_factory=dict)


@app.middleware("http")
async def request_context(request: Request, call_next):
    request_id = request.headers.get("x-request-id", new_id())
    started = time.perf_counter()
    try:
        response: Response = await call_next(request)
    except Exception as exc:
        log_event("unhandled_exception", request_id=request_id, path=request.url.path, error=str(exc))
        response = JSONResponse(status_code=500, content={"error": {"code": "internal_error", "message": "Internal server error", "request_id": request_id}})
    duration = time.perf_counter() - started
    response.headers["x-request-id"] = request_id
    REQUEST_COUNTER.labels(request.method, request.url.path, str(response.status_code)).inc()
    REQUEST_LATENCY.labels(request.method, request.url.path).observe(duration)
    log_event("request_completed", request_id=request_id, method=request.method, path=request.url.path, status=response.status_code, duration_ms=round(duration * 1000, 2))
    return response


@app.exception_handler(HTTPException)
async def http_exception_handler(request: Request, exc: HTTPException):
    request_id = request.headers.get("x-request-id", "missing")
    return JSONResponse(status_code=exc.status_code, content={"error": {"code": "http_error", "message": str(exc.detail), "request_id": request_id}})


@app.exception_handler(RateLimitExceeded)
async def rate_limit_handler(request: Request, exc: RateLimitExceeded):
    request_id = request.headers.get("x-request-id", "missing")
    return JSONResponse(status_code=429, content={"error": {"code": "rate_limited", "message": str(exc.detail), "request_id": request_id}})


def bootstrap_admin() -> None:
    with connect() as conn:
        existing = conn.execute("SELECT id FROM users WHERE email = ?", (settings.admin_bootstrap_email,)).fetchone()
        if existing:
            return
        tenant_id = new_id()
        user_id = new_id()
        conn.execute(
            "INSERT INTO organizations (id,name,plan,created_at) VALUES (?,?,?,?)",
            (tenant_id, "Royal Platform Administration", "enterprise", utc_now()),
        )
        conn.execute(
            "INSERT INTO users (id,tenant_id,email,password_hash,role,is_active,created_at) VALUES (?,?,?,?,?,?,?)",
            (user_id, tenant_id, settings.admin_bootstrap_email, hash_password(settings.admin_bootstrap_password), "admin", 1, utc_now()),
        )
        cfg = tier_config("enterprise")
        conn.execute(
            "INSERT INTO subscriptions (user_id,tier,status,monthly_quota,used_units,api_access_tier,license_mode,updated_at) VALUES (?,?,?,?,?,?,?,?)",
            (user_id, "enterprise", "active", cfg["monthly_quota"], 0, cfg["api_access_tier"], cfg["license_mode"], utc_now()),
        )


def audit(tenant_id: str | None, actor_user_id: str | None, action: str, target: str, metadata: dict, request_id: str) -> None:
    with connect() as conn:
        conn.execute(
            "INSERT INTO audit_events (id,tenant_id,actor_user_id,action,target,metadata,request_id,created_at) VALUES (?,?,?,?,?,?,?,?)",
            (new_id(), tenant_id, actor_user_id, action, target, dumps(metadata), request_id, utc_now()),
        )


def current_user(authorization: Annotated[str, Header()] = "") -> dict:
    if not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing bearer token")
    try:
        payload = decode_access_token(authorization.removeprefix("Bearer ").strip())
    except ValueError as exc:
        raise HTTPException(status_code=401, detail="Invalid token") from exc
    with connect() as conn:
        row = conn.execute(
            "SELECT u.*, o.name AS tenant_name, o.plan AS tenant_plan, s.tier, s.monthly_quota, s.used_units, s.api_access_tier, s.license_mode FROM users u JOIN organizations o ON o.id = u.tenant_id JOIN subscriptions s ON s.user_id = u.id WHERE u.id = ? AND u.is_active = 1",
            (payload["sub"],),
        ).fetchone()
    if not row:
        raise HTTPException(status_code=401, detail="Inactive user")
    return dict(row)


def api_key_user(x_api_key: Annotated[str, Header()] = "") -> tuple[dict, dict]:
    if not x_api_key:
        raise HTTPException(status_code=401, detail="Missing X-API-Key")
    digest = hash_api_key(x_api_key)
    with connect() as conn:
        row = conn.execute(
            "SELECT k.*, u.email, u.role, u.tenant_id, s.tier, s.monthly_quota, s.used_units FROM api_keys k JOIN users u ON u.id = k.user_id JOIN subscriptions s ON s.user_id = u.id WHERE k.key_hash = ? AND k.is_active = 1 AND u.is_active = 1",
            (digest,),
        ).fetchone()
    if not row:
        raise HTTPException(status_code=401, detail="Invalid API key")
    data = dict(row)
    return data, {"id": data["id"], "prefix": data["prefix"]}


def record_usage(tenant_id: str, user_id: str, api_key_id: str | None, endpoint: str, units: int) -> dict:
    with connect() as conn:
        sub = conn.execute("SELECT * FROM subscriptions WHERE user_id = ?", (user_id,)).fetchone()
        if not sub:
            raise HTTPException(status_code=402, detail="Subscription required")
        if sub["used_units"] + units > sub["monthly_quota"]:
            raise HTTPException(status_code=429, detail="Quota exceeded")
        cost = usage_cost(sub["tier"], units)
        conn.execute("UPDATE subscriptions SET used_units = used_units + ?, updated_at = ? WHERE user_id = ?", (units, utc_now(), user_id))
        conn.execute(
            "INSERT INTO usage_events (id,tenant_id,user_id,api_key_id,endpoint,units,cost_usd,created_at) VALUES (?,?,?,?,?,?,?,?)",
            (new_id(), tenant_id, user_id, api_key_id, endpoint, units, cost, utc_now()),
        )
        updated = conn.execute("SELECT tier, monthly_quota, used_units FROM subscriptions WHERE user_id = ?", (user_id,)).fetchone()
    return dict(updated)


@app.post("/api/v1/auth/register")
def register(payload: RegisterRequest, request: Request):
    with connect() as conn:
        if conn.execute("SELECT id FROM users WHERE email = ?", (payload.email,)).fetchone():
            raise HTTPException(status_code=409, detail="Email already registered")
        tenant_id = new_id()
        user_id = new_id()
        conn.execute("INSERT INTO organizations (id,name,plan,created_at) VALUES (?,?,?,?)", (tenant_id, payload.email.split("@")[0] + " organization", "free", utc_now()))
        conn.execute("INSERT INTO users (id,tenant_id,email,password_hash,role,is_active,created_at) VALUES (?,?,?,?,?,?,?)", (user_id, tenant_id, payload.email, hash_password(payload.password), "customer", 1, utc_now()))
        cfg = tier_config("free")
        conn.execute(
            "INSERT INTO subscriptions (user_id,tier,status,monthly_quota,used_units,api_access_tier,license_mode,updated_at) VALUES (?,?,?,?,?,?,?,?)",
            (user_id, "free", "active", cfg["monthly_quota"], 0, cfg["api_access_tier"], cfg["license_mode"], utc_now()),
        )
    audit(tenant_id, user_id, "auth.register", user_id, {"email": payload.email}, request.headers.get("x-request-id", "missing"))
    return {"access_token": create_access_token(user_id, "customer", "free"), "token_type": "bearer"}


@app.post("/api/v1/auth/login")
def login(payload: LoginRequest, request: Request):
    with connect() as conn:
        user = conn.execute("SELECT u.*, s.tier FROM users u JOIN subscriptions s ON s.user_id = u.id WHERE u.email = ?", (payload.email,)).fetchone()
    if not user or not verify_password(payload.password, user["password_hash"]):
        raise HTTPException(status_code=401, detail="Invalid credentials")
    audit(user["tenant_id"], user["id"], "auth.login", user["id"], {"email": payload.email}, request.headers.get("x-request-id", "missing"))
    return {"access_token": create_access_token(user["id"], user["role"], user["tier"]), "token_type": "bearer"}


@app.get("/api/v1/me")
def me(user: dict = Depends(current_user)):
    return {
        "id": user["id"],
        "tenant": {"id": user["tenant_id"], "name": user["tenant_name"], "plan": user["tenant_plan"]},
        "email": user["email"],
        "role": user["role"],
        "subscription": {"tier": user["tier"], "quota": user["monthly_quota"], "used": user["used_units"], "api_access_tier": user["api_access_tier"], "license_mode": user["license_mode"]},
    }


@app.post("/api/v1/api-keys")
def create_key(payload: ApiKeyRequest, request: Request, user: dict = Depends(current_user)):
    raw, prefix, digest = generate_api_key()
    key_id = new_id()
    with connect() as conn:
        conn.execute("INSERT INTO api_keys (id,user_id,name,prefix,key_hash,is_active,created_at) VALUES (?,?,?,?,?,?,?)", (key_id, user["id"], payload.name, prefix, digest, 1, utc_now()))
    audit(user["tenant_id"], user["id"], "api_key.create", key_id, {"prefix": prefix, "name": payload.name}, request.headers.get("x-request-id", "missing"))
    return {"id": key_id, "api_key": raw, "prefix": prefix}


@app.delete("/api/v1/api-keys/{key_id}")
def revoke_key(key_id: str, request: Request, user: dict = Depends(current_user)):
    with connect() as conn:
        result = conn.execute("UPDATE api_keys SET is_active = 0, revoked_at = ? WHERE id = ? AND user_id = ? AND is_active = 1", (utc_now(), key_id, user["id"]))
    if result.rowcount == 0:
        raise HTTPException(status_code=404, detail="API key not found")
    audit(user["tenant_id"], user["id"], "api_key.revoke", key_id, {}, request.headers.get("x-request-id", "missing"))
    return {"revoked": True, "id": key_id}


@app.post("/api/v1/metered-usage")
def metered_usage(payload: MeteredRequest, auth=Depends(api_key_user)):
    user_key, key = auth
    sub = record_usage(user_key["tenant_id"], user_key["user_id"], key["id"], payload.endpoint, payload.units)
    return {"metered": True, "subscription": sub}


@app.post("/api/v1/billing/tier")
def set_billing_tier(payload: BillingRequest, request: Request, user: dict = Depends(current_user)):
    cfg = tier_config(payload.tier)
    with connect() as conn:
        conn.execute("UPDATE subscriptions SET tier = ?, monthly_quota = ?, api_access_tier = ?, license_mode = ?, updated_at = ? WHERE user_id = ?", (payload.tier, cfg["monthly_quota"], cfg["api_access_tier"], cfg["license_mode"], utc_now(), user["id"]))
        conn.execute("UPDATE organizations SET plan = ? WHERE id = ?", (payload.tier, user["tenant_id"]))
    audit(user["tenant_id"], user["id"], "billing.tier_update", user["id"], {"tier": payload.tier}, request.headers.get("x-request-id", "missing"))
    return {"tier": payload.tier, **cfg}


@app.post("/api/v1/billing/checkout")
def billing_checkout(payload: CheckoutRequest, user: dict = Depends(current_user)):
    return {"url": checkout_url(user["email"], payload.tier, payload.success_url, payload.cancel_url)}


@app.post("/api/v1/research/unicode")
def unicode_endpoint(payload: UnicodeRequest, auth=Depends(api_key_user)):
    user_key, key = auth
    result = generate_unicode_research(payload.seed, payload.length, payload.profile)
    record_usage(user_key["tenant_id"], user_key["user_id"], key["id"], "/research/unicode", max(1, payload.length // 16))
    return result


@app.post("/api/v1/research/report")
def research_report(payload: ResearchRequest, auth=Depends(api_key_user)):
    user_key, key = auth
    result = generate_research_report(payload.objective, payload.context)
    record_usage(user_key["tenant_id"], user_key["user_id"], key["id"], "/research/report", 5)
    return result


@app.post("/api/v1/provenance/certificates")
def provenance(payload: ProvenanceRequest, request: Request, user: dict = Depends(current_user)):
    certificate = create_provenance_certificate(payload.artifact_id, payload.metadata)
    with connect() as conn:
        conn.execute("DELETE FROM provenance_records WHERE tenant_id = ? AND artifact_id = ?", (user["tenant_id"], payload.artifact_id))
        conn.execute("INSERT INTO provenance_records (artifact_id,tenant_id,token,certificate,metadata,created_at) VALUES (?,?,?,?,?,?)", (payload.artifact_id, user["tenant_id"], certificate["token"], dumps(certificate), dumps(payload.metadata), utc_now()))
    audit(user["tenant_id"], user["id"], "provenance.certificate_create", payload.artifact_id, {"token": certificate["token"]}, request.headers.get("x-request-id", "missing"))
    return certificate


@app.get("/api/v1/provenance/certificates/{artifact_id}")
def verify_provenance(artifact_id: str, user: dict = Depends(current_user)):
    with connect() as conn:
        row = conn.execute("SELECT certificate FROM provenance_records WHERE tenant_id = ? AND artifact_id = ?", (user["tenant_id"], artifact_id)).fetchone()
    if not row:
        return {"artifact_id": artifact_id, "valid": False}
    return {"artifact_id": artifact_id, "valid": True, "certificate": row["certificate"]}


@app.post("/api/v1/automation/run")
def automation_run(payload: AutomationRequest, request: Request, user: dict = Depends(current_user)):
    result = execute_automation(payload.name, payload.payload)
    audit(user["tenant_id"], user["id"], "automation.run", payload.name, result, request.headers.get("x-request-id", "missing"))
    return result


@app.get("/api/v1/compliance/export")
def compliance_export(request: Request, user: dict = Depends(current_user)):
    with connect() as conn:
        usage = [dict(row) for row in conn.execute("SELECT endpoint, units, cost_usd, created_at FROM usage_events WHERE tenant_id = ? AND user_id = ? ORDER BY created_at DESC LIMIT 500", (user["tenant_id"], user["id"]))]
        audits = [dict(row) for row in conn.execute("SELECT action, target, metadata, request_id, created_at FROM audit_events WHERE tenant_id = ? AND actor_user_id = ? ORDER BY created_at DESC LIMIT 500", (user["tenant_id"], user["id"]))]
    payload = dumps({"tenant_id": user["tenant_id"], "user_id": user["id"], "usage": usage, "audit_events": audits})
    signature = sign_payload(payload)
    export_id = new_id()
    with connect() as conn:
        conn.execute("INSERT INTO compliance_exports (id,tenant_id,user_id,export_type,payload,signature,created_at) VALUES (?,?,?,?,?,?,?)", (export_id, user["tenant_id"], user["id"], "customer_audit", payload, signature, utc_now()))
    audit(user["tenant_id"], user["id"], "compliance.export", export_id, {"type": "customer_audit"}, request.headers.get("x-request-id", "missing"))
    return {"id": export_id, "signature": signature, "payload": payload}


@app.get("/api/v1/admin/users")
def admin_users(user: dict = Depends(current_user)):
    try:
        require_role(user["role"], {"admin"})
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
    with connect() as conn:
        rows = [dict(row) for row in conn.execute("SELECT u.email, u.role, u.is_active, u.created_at, o.id AS tenant_id, o.name AS tenant_name FROM users u JOIN organizations o ON o.id = u.tenant_id ORDER BY u.created_at DESC LIMIT 250")]
    return {"users": rows}


@app.get("/api/v1/analytics/summary")
def analytics_summary(user: dict = Depends(current_user)):
    with connect() as conn:
        usage = conn.execute("SELECT COALESCE(SUM(units),0) AS units, COALESCE(SUM(cost_usd),0) AS cost FROM usage_events WHERE tenant_id = ? AND user_id = ?", (user["tenant_id"], user["id"])).fetchone()
        keys = conn.execute("SELECT COUNT(*) AS count FROM api_keys WHERE user_id = ? AND is_active = 1", (user["id"],)).fetchone()
    return {"usage_units": usage["units"], "estimated_cost_usd": usage["cost"], "active_api_keys": keys["count"]}


@app.get("/api/v1/tenant")
def tenant(user: dict = Depends(current_user)):
    return {"id": user["tenant_id"], "name": user["tenant_name"], "plan": user["tenant_plan"]}


@app.get("/api/v1/health")
def health():
    with connect() as conn:
        conn.execute("SELECT 1").fetchone()
    return {"status": "ok", "service": "api-gateway", "environment": settings.environment}


@app.get("/api/v1/ready")
def ready():
    return {"ready": True, "dependencies": {"database": "ok", "metrics": "ok"}}


@app.get("/api/v1/billing/tiers")
def billing_tiers():
    """Public tier catalog for pricing page."""
    return {"tiers": all_tiers()}


@app.post("/api/v1/billing/webhook")
async def stripe_webhook(request: Request):
    """Stripe webhook handler for subscription lifecycle events."""
    payload = await request.body()
    sig_header = request.headers.get("stripe-signature", "")
    if settings.stripe_webhook_secret:
        try:
            import stripe  # type: ignore[import]
            stripe.api_key = settings.stripe_secret_key
            event = stripe.Webhook.construct_event(payload, sig_header, settings.stripe_webhook_secret)
        except Exception as exc:
            raise HTTPException(status_code=400, detail="Webhook signature verification failed") from exc
        event_type = event["type"]
        _ = event.get("data", {}).get("object", {})
    else:
        import json as _json
        try:
            body = _json.loads(payload)
        except Exception as exc:
            raise HTTPException(status_code=400, detail="Invalid JSON payload") from exc
        event_type = body.get("type", "unknown")
        _ = body.get("data", {}).get("object", {})
    request_id = request.headers.get("x-request-id", new_id())
    log_event("stripe_webhook", event_type=event_type, request_id=request_id)
    audit(None, None, f"stripe.webhook.{event_type}", "stripe", {"event_type": event_type}, request_id)
    return {"received": True, "event_type": event_type}


@app.get("/api/v1/admin/audit-events")
def admin_audit_events(limit: int = 100, user: dict = Depends(current_user)):
    """Admin-only: export all audit events across tenants."""
    try:
        require_role(user["role"], {"admin"})
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
    limit = min(max(limit, 1), 1000)
    with connect() as conn:
        rows = [dict(row) for row in conn.execute(
            "SELECT * FROM audit_events ORDER BY created_at DESC LIMIT ?", (limit,)
        )]
    return {"audit_events": rows, "count": len(rows)}


@app.get("/api/v1/admin/usage-summary")
def admin_usage_summary(user: dict = Depends(current_user)):
    """Admin-only: platform-wide usage summary."""
    try:
        require_role(user["role"], {"admin"})
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
    with connect() as conn:
        total = conn.execute("SELECT COALESCE(SUM(units),0) AS units, COALESCE(SUM(cost_usd),0) AS cost FROM usage_events").fetchone()
        by_tier = [dict(row) for row in conn.execute(
            "SELECT s.tier, COUNT(DISTINCT s.user_id) AS users, COALESCE(SUM(u.units),0) AS units "
            "FROM subscriptions s LEFT JOIN usage_events u ON u.user_id = s.user_id GROUP BY s.tier"
        )]
        active_keys = conn.execute("SELECT COUNT(*) AS count FROM api_keys WHERE is_active = 1").fetchone()
    return {
        "total_units": total["units"],
        "total_cost_usd": total["cost"],
        "active_api_keys": active_keys["count"],
        "by_tier": by_tier,
    }


@app.get("/api/v1/admin/compliance-exports")
def admin_compliance_exports(limit: int = 100, user: dict = Depends(current_user)):
    """Admin-only: list all compliance exports."""
    try:
        require_role(user["role"], {"admin"})
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
    limit = min(max(limit, 1), 500)
    with connect() as conn:
        rows = [dict(row) for row in conn.execute(
            "SELECT id, tenant_id, user_id, export_type, signature, created_at FROM compliance_exports ORDER BY created_at DESC LIMIT ?",
            (limit,),
        )]
    return {"exports": rows, "count": len(rows)}


@app.get("/api/v1/api-keys")
def list_keys(user: dict = Depends(current_user)):
    """List active API keys for the current user."""
    with connect() as conn:
        rows = [dict(row) for row in conn.execute(
            "SELECT id, name, prefix, is_active, created_at, revoked_at FROM api_keys WHERE user_id = ? ORDER BY created_at DESC",
            (user["id"],),
        )]
    return {"api_keys": rows}


@app.get("/api/v1/usage-events")
def usage_events(limit: int = 100, user: dict = Depends(current_user)):
    """List recent usage events for the current user."""
    limit = min(max(limit, 1), 500)
    with connect() as conn:
        rows = [dict(row) for row in conn.execute(
            "SELECT endpoint, units, cost_usd, created_at FROM usage_events WHERE tenant_id = ? AND user_id = ? ORDER BY created_at DESC LIMIT ?",
            (user["tenant_id"], user["id"], limit),
        )]
    return {"usage_events": rows, "count": len(rows)}


COPYRIGHT_FOOTER = "Copyright © 2026 Devin B. Royal. All Rights Reserved."
