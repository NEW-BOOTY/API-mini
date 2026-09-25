# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Production asset tests for SPOS.
# =============================================================================

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."


class ProductionAssetTests(unittest.TestCase):
    def test_required_production_assets_exist(self) -> None:
        required = [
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
            "production/helm/spos/templates/deployment.yaml",
            "production/terraform/vps/main.tf",
            "production/security/compliance-packs/soc2.yaml",
            "production/security/compliance-packs/owasp-api-top-10.yaml",
            "production/openapi/spos-control-plane.openapi.yaml",
            "production/portal/customer/index.html",
            "production/portal/admin/index.html",
            "production/portal/marketplace/index.html",
            ".github/workflows/production.yml",
        ]
        missing = [item for item in required if not (ROOT / item).exists()]
        self.assertEqual([], missing)

    def test_production_assets_have_copyright(self) -> None:
        files = [
            path for path in (ROOT / "production").rglob("*")
            if path.is_file() and path.suffix in {".py", ".sh", ".yml", ".yaml", ".md", ".html", ".tf"}
        ]
        self.assertTrue(files)
        missing = [str(path.relative_to(ROOT)) for path in files if COPYRIGHT_TEXT not in path.read_text(encoding="utf-8", errors="ignore")]
        self.assertEqual([], missing)

    def test_no_live_secret_tokens_in_production_assets(self) -> None:
        banned = ["sk" + "_live_", "wh" + "sec_", "BEGIN RSA " + "PRIVATE KEY", "BEGIN OPENSSH " + "PRIVATE KEY", "AK" + "IA"]
        findings = []
        for path in (ROOT / "production").rglob("*"):
            if path.is_file() and "__pycache__" not in path.parts:
                text = path.read_text(encoding="utf-8", errors="ignore")
                for token in banned:
                    if token in text:
                        findings.append((str(path.relative_to(ROOT)), token))
        self.assertEqual([], findings)


if __name__ == "__main__":
    unittest.main()

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
