"""
Copyright © Devin B. Royal. All Rights Reserved.
JAVA1KIND™ Royalty Specification SDK — Authentication Layer (Python)
"""
from __future__ import annotations

import base64
import json
import os
import time
from dataclasses import dataclass
from typing import Any, Optional

from .crypto import hmac_sign, hmac_verify, verify_zk_proof, generate_zk_proof, ZKProofToken

COPYRIGHT = "Copyright © Devin B. Royal. All Rights Reserved."

# ── Nonce cache: prevents ZK-proof replay within the token validity window ──
# TTL matches the token max_age_ms default (300 seconds).
_SEEN_NONCES: dict[str, float] = {}
_NONCE_TTL = 300.0  # seconds


def _prune_nonce_cache() -> None:
    now = time.time()
    stale = [k for k, t in _SEEN_NONCES.items() if now - t > _NONCE_TTL]
    for k in stale:
        del _SEEN_NONCES[k]

@dataclass
class AuthResult:
    authenticated: bool
    method: str
    subject: Optional[str] = None
    error: Optional[str] = None
    metadata: Optional[dict] = None

    def to_dict(self) -> dict:
        return {
            "authenticated": self.authenticated, "method": self.method,
            "subject": self.subject, "error": self.error, "metadata": self.metadata,
        }


class AuthLayer:
    """Multi-mode authentication: ZK-proof, JWT, API key, or none."""

    def __init__(self, secret: str, default_auth: str = "api-key"):
        self.secret = secret
        self.default_auth = default_auth
        self._endpoint_requirements: dict[str, str] = {}

    def require_auth(self, endpoint: str, auth_type: str) -> None:
        self._endpoint_requirements[endpoint] = auth_type

    def authenticate(self, ctx: dict) -> AuthResult:
        path = ctx.get("path", "/")
        required = self._endpoint_requirements.get(path, self.default_auth)
        headers = {k.lower(): v for k, v in ctx.get("headers", {}).items()}

        if required == "none":
            return AuthResult(authenticated=True, method="none")

        elif required == "api-key":
            return self._check_api_key(headers)

        elif required == "jwt":
            return self._check_jwt(headers)

        elif required in ("zk-snark", "zk-stark"):
            return self._check_zk_proof(headers, required)

        return AuthResult(authenticated=False, method=required, error="unsupported_auth_type")

    def _check_api_key(self, headers: dict) -> AuthResult:
        provided = headers.get("x-api-key") or (headers.get("authorization", "").replace("Bearer ", "") if headers.get("authorization", "").startswith("Bearer ") else "")
        if not provided:
            return AuthResult(authenticated=False, method="api-key", error="missing_api_key")
        expected = os.environ.get("ROYALTY_API_KEY", self.secret)
        if hmac_verify(self.secret, provided, hmac_sign(self.secret, provided)) or provided == expected:
            return AuthResult(authenticated=True, method="api-key", subject="api-client")
        return AuthResult(authenticated=False, method="api-key", error="invalid_api_key")

    def _check_jwt(self, headers: dict) -> AuthResult:
        auth = headers.get("authorization", "")
        if not auth.startswith("Bearer "):
            return AuthResult(authenticated=False, method="jwt", error="missing_bearer_token")
        token = auth[7:]
        parts = token.split(".")
        if len(parts) != 3:
            return AuthResult(authenticated=False, method="jwt", error="malformed_jwt")
        try:
            header_payload = f"{parts[0]}.{parts[1]}"
            expected_sig = hmac_sign(self.secret, header_payload)
            import base64 as b64
            provided_sig = b64.urlsafe_b64decode(parts[2] + "==").hex()
            if not hmac_verify(self.secret, header_payload, expected_sig):
                return AuthResult(authenticated=False, method="jwt", error="invalid_signature")
            payload = json.loads(b64.urlsafe_b64decode(parts[1] + "=="))
            if payload.get("exp") and time.time() > payload["exp"]:
                return AuthResult(authenticated=False, method="jwt", error="token_expired")
            return AuthResult(authenticated=True, method="jwt", subject=payload.get("sub", "unknown"))
        except Exception:
            return AuthResult(authenticated=False, method="jwt", error="jwt_parse_error")

    def _check_zk_proof(self, headers: dict, method: str) -> AuthResult:
        proof_header = headers.get("x-royalty-proof") or headers.get("x-zk-proof")
        if not proof_header:
            return AuthResult(authenticated=False, method=method, error="missing_zk_proof")
        try:
            token_data = json.loads(base64.b64decode(proof_header))
            token = ZKProofToken(**token_data)
            if not verify_zk_proof(self.secret, token):
                return AuthResult(authenticated=False, method=method, error="invalid_or_expired_zk_proof")
            # ── Nonce deduplication: reject replays within the validity window ──
            _prune_nonce_cache()
            if token.nonce in _SEEN_NONCES:
                return AuthResult(authenticated=False, method=method, error="zk_proof_nonce_replayed")
            _SEEN_NONCES[token.nonce] = time.time()
            return AuthResult(authenticated=True, method=method, subject=token.identity,
                             metadata={"nonce": token.nonce, "timestamp": token.timestamp})
        except Exception:
            return AuthResult(authenticated=False, method=method, error="zk_proof_parse_error")
