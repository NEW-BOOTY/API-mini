"""Commercial billing tiers, quotas, pricing hooks, and Stripe integration."""

from __future__ import annotations

import logging

COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved."

LOGGER = logging.getLogger("royal-unified-platform.billing")

TIERS: dict[str, dict] = {
    "free": {
        "monthly_quota": 100,
        "api_access_tier": "sandbox",
        "unit_price_usd": 0.0,
        "license_mode": "saas",
        "display_name": "Free",
        "description": "Sandbox access for evaluation",
        "features": ["100 monthly units", "Sandbox API access", "Community support"],
    },
    "starter": {
        "monthly_quota": 10_000,
        "api_access_tier": "standard",
        "unit_price_usd": 0.0008,
        "license_mode": "saas",
        "display_name": "Starter",
        "description": "For individual builders and small teams",
        "features": ["10,000 monthly units", "Standard API access", "Email support", "Compliance exports"],
    },
    "growth": {
        "monthly_quota": 100_000,
        "api_access_tier": "premium",
        "unit_price_usd": 0.0005,
        "license_mode": "saas",
        "display_name": "Growth",
        "description": "For production SaaS teams",
        "features": ["100,000 monthly units", "Premium API access", "Priority support", "Audit logs", "Provenance certificates"],
    },
    "enterprise": {
        "monthly_quota": 5_000_000,
        "api_access_tier": "enterprise",
        "unit_price_usd": 0.0002,
        "license_mode": "enterprise",
        "display_name": "Enterprise",
        "description": "Procurement-ready enterprise contracts",
        "features": ["5M monthly units", "Enterprise API access", "Dedicated support", "Full audit trail", "SSO/SAML ready", "Custom SLA"],
    },
    "on_prem": {
        "monthly_quota": 50_000_000,
        "api_access_tier": "private",
        "unit_price_usd": 0.0,
        "license_mode": "on-prem",
        "display_name": "On-Premises",
        "description": "Private deployment with offline licensing",
        "features": ["50M monthly units", "Private API access", "On-prem deployment", "Offline licensing", "Enterprise support"],
    },
}


def tier_config(tier: str) -> dict:
    if tier not in TIERS:
        raise ValueError(f"Unsupported billing tier: {tier!r}. Valid tiers: {list(TIERS)}")
    return dict(TIERS[tier])


def usage_cost(tier: str, units: int) -> float:
    config = tier_config(tier)
    return round(config["unit_price_usd"] * max(0, units), 6)


def checkout_url(email: str, tier: str, success_url: str, cancel_url: str) -> str:
    """Return a Stripe-style checkout URL. In production, replace with real Stripe session creation."""
    tier_config(tier)
    from app.config import get_settings
    settings = get_settings()
    if settings.stripe_secret_key and settings.stripe_secret_key.startswith("sk_"):
        try:
            import stripe  # type: ignore[import]
            stripe.api_key = settings.stripe_secret_key
            price_map = {
                "starter": settings.stripe_price_starter,
                "growth": settings.stripe_price_growth,
                "enterprise": settings.stripe_price_enterprise,
            }
            price_id = price_map.get(tier)
            if price_id:
                session = stripe.checkout.Session.create(
                    customer_email=email,
                    mode="subscription",
                    line_items=[{"price": price_id, "quantity": 1}],
                    success_url=success_url,
                    cancel_url=cancel_url,
                    metadata={"tier": tier},
                )
                return session.url
        except Exception as exc:
            LOGGER.warning("stripe_checkout_fallback", extra={"error": str(exc)})
    return (
        f"https://billing.royalunifiedplatform.example/checkout"
        f"?customer={email}&tier={tier}&success={success_url}&cancel={cancel_url}"
    )


def all_tiers() -> list[dict]:
    """Return public-facing tier catalog."""
    return [
        {
            "tier": key,
            "display_name": val["display_name"],
            "description": val["description"],
            "monthly_quota": val["monthly_quota"],
            "unit_price_usd": val["unit_price_usd"],
            "api_access_tier": val["api_access_tier"],
            "license_mode": val["license_mode"],
            "features": val["features"],
        }
        for key, val in TIERS.items()
    ]


COPYRIGHT_FOOTER = "Copyright © 2026 Devin B. Royal. All Rights Reserved."
