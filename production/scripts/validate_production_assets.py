#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Production asset validator for SPOS.
# =============================================================================

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."

REQUIRED = [
    "Dockerfile.production",
    "production/docker-compose.production.yml",
    "production/env/common.schema",
    "production/env/vps.schema",
    "production/env/kubernetes.schema",
    "production/env/saas.schema",
    "production/scripts/validate_target.sh",
    "production/scripts/deploy_kubernetes.sh",
    "production/scripts/deploy_saas.sh",
    "production/targets/vps-docker/docker-compose.yml",
    "production/targets/kubernetes-helm/Chart.yaml",
    "production/targets/saas-cloud/terraform/main.tf",
    "production/runtime/oidc.py",
    "production/runtime/stripe_lifecycle.py",
    "production/runtime/db.py",
    "production/workers/redis_worker.py",
    "production/signing/ed25519_sign.py",
    "production/secrets/secret_loader.py",
    "production/db/migrations/001_saas_runtime.sql",
    "production/gateway/kong-oidc-example.yaml",
    "production/gateway/envoy-jwt-example.yaml",
    "production/gateway/nginx-oidc-example.conf",
    "production/env.schema",
    "production/helm/spos/Chart.yaml",
    "production/helm/spos/values.yaml",
    "production/terraform/vps/main.tf",
    "production/openapi/spos-control-plane.openapi.yaml",
    "production/security/policies/zero-trust-gateway-policy.yaml",
    "production/security/compliance-packs/soc2.yaml",
    "production/portal/customer/index.html",
    "production/portal/admin/index.html",
    "production/portal/marketplace/index.html",
    ".github/workflows/production.yml",
]


def main() -> int:
    failures: list[str] = []
    for item in REQUIRED:
        path = ROOT / item
        if not path.exists():
            failures.append(f"missing: {item}")
            continue
        if path.suffix.lower() in {".py", ".sh", ".yml", ".yaml", ".md", ".html", ".tf", ".json"} or path.name.startswith("Dockerfile"):
            text = path.read_text(encoding="utf-8", errors="ignore")
            if COPYRIGHT_TEXT not in text:
                failures.append(f"copyright missing: {item}")
            banned = ["BEGIN RSA " + "PRIVATE KEY", "BEGIN OPENSSH " + "PRIVATE KEY", "sk" + "_live_", "wh" + "sec_", "AK" + "IA"]
            for token in banned:
                if token in text:
                    failures.append(f"secret-like token in {item}: {token}")
    report = {"status": "pass" if not failures else "fail", "failures": failures, "checked": len(REQUIRED), "copyright": COPYRIGHT_TEXT}
    print(json.dumps(report, indent=2, sort_keys=True))
    return 0 if not failures else 1


if __name__ == "__main__":
    raise SystemExit(main())

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
