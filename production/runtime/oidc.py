#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Multi-tenant OIDC trust-store and JWT validation.
# =============================================================================

from __future__ import annotations

import base64
import hashlib
import json
import time
import urllib.request
from dataclasses import dataclass
from typing import Any

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."


def b64url_decode(value: str) -> bytes:
    return base64.urlsafe_b64decode(value + "=" * (-len(value) % 4))


def unverified_claims(token: str) -> dict[str, Any]:
    parts = token.split(".")
    if len(parts) != 3:
        raise ValueError("invalid JWT format")
    return json.loads(b64url_decode(parts[1]).decode("utf-8"))


def unverified_header(token: str) -> dict[str, Any]:
    parts = token.split(".")
    if len(parts) != 3:
        raise ValueError("invalid JWT format")
    return json.loads(b64url_decode(parts[0]).decode("utf-8"))


@dataclass
class IssuerConfig:
    issuer_url: str
    jwks_uri: str
    audience: str
    tenant_id: str
    enabled: bool = True


class OIDCTrustStore:
    def __init__(self) -> None:
        self.issuers: dict[str, IssuerConfig] = {}
        self.jwks_cache: dict[str, tuple[float, dict[str, Any]]] = {}

    def add_issuer(self, issuer_url: str, audience: str, tenant_id: str) -> IssuerConfig:
        discovery_url = issuer_url.rstrip("/") + "/.well-known/openid-configuration"
        with urllib.request.urlopen(discovery_url, timeout=10) as response:
            discovery = json.loads(response.read().decode("utf-8"))
        config = IssuerConfig(issuer_url=issuer_url.rstrip("/"), jwks_uri=discovery["jwks_uri"], audience=audience, tenant_id=tenant_id)
        self.issuers[config.issuer_url] = config
        return config

    def load_static(self, entries: list[dict[str, Any]]) -> None:
        for entry in entries:
            config = IssuerConfig(
                issuer_url=entry["issuer_url"].rstrip("/"),
                jwks_uri=entry["jwks_uri"],
                audience=entry["audience"],
                tenant_id=entry["tenant_id"],
                enabled=bool(entry.get("enabled", True)),
            )
            self.issuers[config.issuer_url] = config

    def jwks(self, issuer: IssuerConfig) -> dict[str, Any]:
        cached = self.jwks_cache.get(issuer.jwks_uri)
        now = time.time()
        if cached and now - cached[0] < 300:
            return cached[1]
        with urllib.request.urlopen(issuer.jwks_uri, timeout=10) as response:
            payload = json.loads(response.read().decode("utf-8"))
        self.jwks_cache[issuer.jwks_uri] = (now, payload)
        return payload

    def validate_claims(self, token: str) -> dict[str, Any]:
        claims = unverified_claims(token)
        header = unverified_header(token)
        issuer_url = str(claims.get("iss", "")).rstrip("/")
        issuer = self.issuers.get(issuer_url)
        if not issuer or not issuer.enabled:
            raise PermissionError("issuer not trusted")
        audience = claims.get("aud")
        if isinstance(audience, list):
            audience_ok = issuer.audience in audience
        else:
            audience_ok = audience == issuer.audience
        if not audience_ok:
            raise PermissionError("invalid audience")
        if int(claims.get("exp", 0)) <= int(time.time()):
            raise PermissionError("token expired")
        jwks = self.jwks(issuer)
        kids = {key.get("kid") for key in jwks.get("keys", [])}
        if header.get("kid") not in kids:
            raise PermissionError("jwt key id not trusted")
        claims["tenant_id"] = claims.get("tenant_id") or issuer.tenant_id
        claims["issuer_fingerprint"] = hashlib.sha256(issuer.issuer_url.encode()).hexdigest()
        return claims


EXAMPLE_ISSUER_CONFIG = [
    {
        "issuer_url": "https://keycloak.example.com/realms/spos",
        "jwks_uri": "https://keycloak.example.com/realms/spos/protocol/openid-connect/certs",
        "audience": "spos-api",
        "tenant_id": "enterprise-keycloak",
    },
    {
        "issuer_url": "https://login.microsoftonline.com/common/v2.0",
        "jwks_uri": "https://login.microsoftonline.com/common/discovery/v2.0/keys",
        "audience": "spos-api",
        "tenant_id": "azure-entra",
    },
]

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
