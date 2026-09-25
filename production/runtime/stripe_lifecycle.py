#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Stripe SaaS lifecycle integration.
# =============================================================================

from __future__ import annotations

import hashlib
import hmac
import json
import os
import time
import urllib.parse
import urllib.request
from typing import Any

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
STRIPE_API = "https://api.stripe.com/v1"


def stripe_key() -> str:
    key = os.environ.get("STRIPE_SECRET_KEY", "")
    if not key:
        raise RuntimeError("STRIPE_SECRET_KEY is required at runtime")
    return key


def stripe_post(path: str, payload: dict[str, str]) -> dict[str, Any]:
    data = urllib.parse.urlencode(payload).encode("utf-8")
    request = urllib.request.Request(f"{STRIPE_API}/{path}", data=data, method="POST")
    request.add_header("Authorization", f"Bearer {stripe_key()}")
    request.add_header("Content-Type", "application/x-www-form-urlencoded")
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.loads(response.read().decode("utf-8"))


def create_checkout_session(tenant_id: str, customer_email: str, price_id: str, success_url: str, cancel_url: str) -> dict[str, Any]:
    return stripe_post(
        "checkout/sessions",
        {
            "mode": "subscription",
            "customer_email": customer_email,
            "line_items[0][price]": price_id,
            "line_items[0][quantity]": "1",
            "success_url": success_url,
            "cancel_url": cancel_url,
            "client_reference_id": tenant_id,
            "metadata[tenant_id]": tenant_id,
        },
    )


def create_customer_portal(customer_id: str, return_url: str) -> dict[str, Any]:
    return stripe_post("billing_portal/sessions", {"customer": customer_id, "return_url": return_url})


def verify_webhook(payload: bytes, signature_header: str, secret: str | None = None) -> dict[str, Any]:
    secret = secret or os.environ.get("STRIPE_WEBHOOK_SECRET", "")
    if not secret:
        raise RuntimeError("STRIPE_WEBHOOK_SECRET is required at runtime")
    parts = dict(item.split("=", 1) for item in signature_header.split(",") if "=" in item)
    timestamp = parts.get("t", "")
    signature = parts.get("v1", "")
    signed = timestamp.encode() + b"." + payload
    expected = hmac.new(secret.encode(), signed, hashlib.sha256).hexdigest()
    if not hmac.compare_digest(signature, expected):
        raise PermissionError("invalid Stripe webhook signature")
    if abs(time.time() - int(timestamp)) > 300:
        raise PermissionError("stale Stripe webhook")
    return json.loads(payload.decode("utf-8"))


def subscription_state(event: dict[str, Any]) -> dict[str, str]:
    obj = event.get("data", {}).get("object", {})
    status = obj.get("status", "unknown")
    if event.get("type") == "invoice.payment_failed":
        status = "past_due_grace"
    if event.get("type") == "customer.subscription.deleted":
        status = "canceled"
    return {
        "stripe_subscription_id": obj.get("subscription") or obj.get("id", ""),
        "stripe_customer_id": obj.get("customer", ""),
        "status": status,
        "current_period_end": str(obj.get("current_period_end", "")),
    }


SUBSCRIPTION_STATE_MACHINE = {
    "checkout.session.completed": "active_or_trialing",
    "customer.subscription.created": "active_or_trialing",
    "customer.subscription.updated": "sync_plan_and_status",
    "customer.subscription.deleted": "canceled_disable_entitlements",
    "invoice.paid": "active_clear_grace",
    "invoice.payment_failed": "past_due_grace_then_downgrade",
}

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
