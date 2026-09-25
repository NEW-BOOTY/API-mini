#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Stripe catalog bootstrapper for SPOS.
# =============================================================================

from __future__ import annotations

import json
import os
import urllib.parse
import urllib.request

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."


def stripe_request(path: str, payload: dict[str, str]) -> dict:
    key = os.environ["STRIPE_SECRET_KEY"]
    data = urllib.parse.urlencode(payload).encode("utf-8")
    request = urllib.request.Request(f"https://api.stripe.com/v1/{path}", data=data, method="POST")
    request.add_header("Authorization", f"Bearer {key}")
    request.add_header("Content-Type", "application/x-www-form-urlencoded")
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.loads(response.read().decode("utf-8"))


def main() -> int:
    product = stripe_request("products", {"name": "SPOS Enterprise API Factory", "description": "Governed API generation, productization, signing, compliance, and marketplace platform."})
    starter = stripe_request("prices", {"product": product["id"], "currency": "usd", "unit_amount": "29900", "recurring[interval]": "month", "nickname": "Starter"})
    enterprise = stripe_request("prices", {"product": product["id"], "currency": "usd", "unit_amount": "250000", "recurring[interval]": "month", "nickname": "Enterprise"})
    print(json.dumps({"product": product["id"], "starter_price": starter["id"], "enterprise_price": enterprise["id"], "copyright": COPYRIGHT_TEXT}, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
