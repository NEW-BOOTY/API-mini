"""
Copyright © Devin B. Royal. All Rights Reserved.
JAVA1KIND™ Royalty Specification SDK — Sovereign Engine (Python)

The Sovereign class is the main entry point. It loads a royalty.yaml config,
initializes all subsystems, and provides:
  - enforce(ctx)     — full enforcement pipeline (auth + trust + policy + audit)
  - protect(data)    — encrypt PII fields in a response
  - audit()          — get audit chain
  - verify_chain()   — verify Merkle-DAG integrity
  - status()         — runtime status

For FastAPI/Flask integration, use the `enforce` decorator:

    from java1kind_royalty import Sovereign
    from fastapi import FastAPI

    app = FastAPI()
    royalty = Sovereign("./royalty.yaml")

    @app.get("/patients/{patient_id}")
    @royalty.enforce(auth="zk-snark", pii_fields=["diagnosis"], audit="hipaa")
    async def get_patient(patient_id: str):
        return await db.find_patient(patient_id)
"""
from __future__ import annotations

import functools
import json
import os
import time
from pathlib import Path
from typing import Any, Callable, Optional

from .auth import AuthLayer, AuthResult
from .trust import TrustScorer, TrustScore
from .policy import PolicyEngine, PolicyDecision
from .audit import AuditChain, AuditEntry
from .crypto import sha256, hmac_sign, generate_zk_proof

COPYRIGHT = "Copyright © Devin B. Royal. All Rights Reserved."


class EnforcementResult:
    def __init__(self, auth: AuthResult, trust: TrustScore, policy: PolicyDecision,
                 audit_entry: AuditEntry, duration_ms: float, allowed: bool,
                 error: Optional[str] = None):
        self.auth = auth
        self.trust = trust
        self.policy = policy
        self.audit = audit_entry
        self.duration_ms = duration_ms
        self.allowed = allowed
        self.error = error

    def to_dict(self) -> dict:
        return {
            "auth": self.auth.to_dict(),
            "trust": self.trust.to_dict(),
            "policy": self.policy.to_dict(),
            "audit": self.audit.to_dict(),
            "durationMs": self.duration_ms,
            "allowed": self.allowed,
            "error": self.error,
            "copyright": COPYRIGHT,
        }


class Sovereign:
    """The main Royalty Specification SDK entry point."""

    def __init__(self, config_path: str, secret: Optional[str] = None):
        
        # REM-013: Never use a hardcoded fallback secret in production
        _env_secret = os.environ.get("ROYALTY_SECRET", "")
        _is_production = os.environ.get("JAVA1KIND_ENV", "development").lower() == "production"
        if secret:
            self.secret = secret
        elif _env_secret:
            self.secret = _env_secret
        elif _is_production:
            raise RuntimeError(
                "FATAL: ROYALTY_SECRET environment variable is required in production. "
                "Generate with: python3 -c 'import secrets; print(secrets.token_urlsafe(32))'"
            )
        else:
            import warnings
            warnings.warn(
                "ROYALTY_SECRET not set and no secret provided. Using insecure development fallback. "
                "Set ROYALTY_SECRET environment variable before production deployment.",
                UserWarning, stacklevel=3
            )
            self.secret = "java1kind-royalty-dev-fallback-secret-NOT-FOR-PRODUCTION"
        self.config = self._load_config(config_path)
        self._start_time = time.time()
        self._request_count = 0
        self._audit_chain = AuditChain()

        # ── Auth layer ────────────────────────────────────────────────────────
        default_auth = "zk-snark" if self.config.get("security", {}).get("zk-auth", {}).get("enabled") else "api-key"
        self._auth = AuthLayer(self.secret, default_auth)

        zk_schemes = self.config.get("security", {}).get("zk-auth", {}).get("schemes", [])
        for scheme in zk_schemes:
            for endpoint in scheme.get("endpoints", []):
                self._auth.require_auth(endpoint, "zk-snark")

        # ── Trust scorer ──────────────────────────────────────────────────────
        at = self.config.get("security", {}).get("adaptive-trust", {})
        threshold = at.get("scoring", {}).get("threshold", 0.85)
        decay = at.get("scoring", {}).get("decay-rate", "exponential-15min")
        self._trust = TrustScorer(threshold, decay)

        # ── Policy engine ──────────────────────────────────────────────────────
        policies = self.config.get("governance", {}).get("policies", [])
        standards_raw = self.config.get("governance", {}).get("compliance", {}).get("standards", {})
        standards = [k for k, v in (standards_raw or {}).items() if v == "auto-enforced"]
        self._policy = PolicyEngine(policies, standards)

    def getDefaultAuthType(self) -> str:
        """Return the default auth type from config (zk-snark or api-key)."""
        if self.config.get("security", {}).get("zk-auth", {}).get("enabled"):
            return "zk-snark"
        return "api-key"

    def enforce(self, ctx: Optional[dict] = None, **kwargs) -> EnforcementResult:
        """
        Run the full enforcement pipeline on a request context.

        Can be used as a decorator on FastAPI/Flask handlers:
            @royalty.enforce(auth="zk-snark", pii_fields=["diagnosis"])
            async def get_patient(patient_id: str): ...

        Or called directly:
            result = royalty.enforce(ctx_dict)
        """
        # ── Decorator mode ─────────────────────────────────────────────────────
        if ctx is None or kwargs:
            auth_type = kwargs.get("auth", self.getDefaultAuthType())
            pii_fields = kwargs.get("pii_fields", [])

            def decorator(func: Callable) -> Callable:
                @functools.wraps(func)
                async def async_wrapper(*args, **inner_kwargs):
                    # Extract request context from FastAPI/Flask args
                    request_ctx = _extract_request_context(args, inner_kwargs, auth_type)
                    # Run full enforcement pipeline
                    enforcement = self.enforce(request_ctx)
                    if not enforcement.allowed:
                        try:
                            from fastapi import HTTPException
                            raise HTTPException(
                                status_code=401 if not enforcement.auth.authenticated else 403,
                                detail=enforcement.error or "unauthorized"
                            )
                        except ImportError:
                            raise PermissionError(enforcement.error or "unauthorized")
                    # Execute protected handler
                    result = await func(*args, **inner_kwargs) if _is_async(func) else func(*args, **inner_kwargs)
                    # Protect PII in response
                    if isinstance(result, dict) and pii_fields:
                        result = self._policy.protect_response(result, pii_fields)
                    return result

                @functools.wraps(func)
                def sync_wrapper(*args, **inner_kwargs):
                    request_ctx = _extract_request_context(args, inner_kwargs, auth_type)
                    # Register the decorator-specified auth type for this path
                    # so the auth layer honours it even if not in royalty.yaml
                    if auth_type:
                        self._auth.require_auth(request_ctx.get("path", "/"), auth_type)
                    enforcement = self.enforce(request_ctx)
                    if not enforcement.allowed:
                        raise PermissionError(enforcement.error or "unauthorized")
                    result = func(*args, **inner_kwargs)
                    if isinstance(result, dict) and pii_fields:
                        result = self._policy.protect_response(result, pii_fields)
                    return result

                return async_wrapper if _is_async(func) else sync_wrapper
            return decorator

        # ── Direct call mode ────────────────────────────────────────────────────
        t0 = time.time()
        self._request_count += 1

        # Step 1: Authentication
        auth_result = self._auth.authenticate(ctx)

        # Step 2: Trust scoring
        trust_result = self._trust.score(ctx)

        # Step 3: Policy evaluation
        # Pass auth context so deny-by-default can check if auth succeeded
        policy_ctx = dict(ctx)
        policy_ctx["_auth_result"] = auth_result
        policy_result = self._policy.evaluate(policy_ctx)

        # Step 4: Determine allow/deny
        allowed = (
            auth_result.authenticated and
            trust_result.decision != "block" and
            policy_result.allowed
        )

        # Step 5: Audit
        audit_entry = self._audit_chain.append(
            timestamp=ctx.get("timestamp", int(time.time() * 1000)),
            method=ctx.get("method", "GET"),
            path=ctx.get("path", "/"),
            status=200 if allowed else 401,
            auth_method=auth_result.method,
            trust_score=trust_result.score,
            policy_allowed=policy_result.allowed,
            response_digest=sha256(json.dumps(ctx.get("body", {}), default=str)),
        )

        duration_ms = round((time.time() - t0) * 1000, 2)

        return EnforcementResult(
            auth=auth_result,
            trust=trust_result,
            policy=policy_result,
            audit_entry=audit_entry,
            duration_ms=duration_ms,
            allowed=allowed,
            error=None if allowed else (
                auth_result.error or
                ("trust_score_blocked" if trust_result.decision == "block" else None)
            ),
        )

    def protect(self, data: dict, fields: Optional[list[str]] = None) -> dict:
        """Encrypt PII fields in a response object."""
        if fields is None:
            fields = []
        return self._policy.protect_response(data, fields)

    def audit(self) -> list[dict]:
        """Get the full audit chain."""
        return self._audit_chain.to_list()

    def verify_chain(self) -> dict:
        """Verify the Merkle-DAG audit chain integrity."""
        return self._audit_chain.verify()

    def status(self) -> dict:
        """Runtime status summary."""
        return {
            "security": {
                "mode": self.config.get("security", {}).get("mode", "hybrid"),
                "zkAuth": self.config.get("security", {}).get("zk-auth", {}).get("enabled", False),
                "pqc": self.config.get("security", {}).get("pqc", {}).get("key-encapsulation", "none"),
            },
            "governance": {
                "policies": len(self.config.get("governance", {}).get("policies", [])),
                "compliance": [k for k, v in self.config.get("governance", {}).get("compliance", {}).get("standards", {}).items()],
            },
            "audit": {
                "entries": self._audit_chain.length,
                "chainValid": self._audit_chain.verify()["valid"],
            },
            "runtime": {
                "uptimeSeconds": round(time.time() - self._start_time),
                "totalRequests": self._request_count,
            },
            "copyright": COPYRIGHT,
        }

    def generate_zk_proof(self, identity: str) -> str:
        """Generate a ZK-proof token for client-side use."""
        token = generate_zk_proof(self.secret, identity)
        import base64
        return base64.b64encode(json.dumps({
            "identity": token.identity, "nonce": token.nonce,
            "proof": token.proof, "timestamp": token.timestamp,
        }).encode()).decode()

    def _load_config(self, path: str) -> dict:
        text = Path(path).read_text(encoding="utf-8")
        try:
            import yaml
            return yaml.safe_load(text) or {}
        except ImportError:
            # Minimal YAML parse: top-level key: value
            result: dict = {}
            current_section: Optional[str] = None
            for line in text.split("\n"):
                stripped = line.strip()
                if not stripped or stripped.startswith("#"): continue
                if ":" in stripped and not stripped.startswith("-"):
                    key, _, val = stripped.partition(":")
                    key = key.strip()
                    val = val.strip().strip('"').strip("'")
                    if val:
                        result[key] = val
            return result


def _is_async(func: Callable) -> bool:
    import asyncio
    return asyncio.iscoroutinefunction(func)


def _extract_request_context(args, kwargs, auth_type):
    """Extract a Sovereign request context dict from FastAPI/Flask request args.
    Supports FastAPI Request objects, Flask request objects, and any duck-typed
    request-like object with method, url/path, and headers attributes.
    Copyright © Devin B. Royal. All Rights Reserved.
    """
    import time as _time
    for arg in list(args) + list(kwargs.values()):
        # Match by class name (FastAPI) OR by duck-typing (any request-like object)
        has_method  = hasattr(arg, "method")
        has_headers = hasattr(arg, "headers")
        has_url     = hasattr(arg, "url") or hasattr(arg, "path")
        if not (has_method and has_headers and has_url):
            continue
        try:
            path = str(getattr(arg, "path", None) or getattr(arg.url, "path", "/"))
            headers_raw = arg.headers
            headers = dict(headers_raw) if hasattr(headers_raw, "items") else {}
            return {
                "method": str(arg.method),
                "path":   path,
                "headers": headers,
                "body": b"",
                "query": dict(getattr(arg, "query_params", {}) or {}),
                "ip":   str(getattr(getattr(arg, "client", None), "host", "unknown") or "unknown"),
                "user_agent": headers.get("user-agent", ""),
                "timestamp": int(_time.time() * 1000),
            }
        except Exception:
            continue
    # Fallback: return a context that will fail auth (no credentials)
    return {
        "method": "UNKNOWN", "path": "/unknown", "headers": {},
        "body": b"", "query": {}, "ip": "unknown",
        "user_agent": "", "timestamp": int(_time.time() * 1000),
    }
