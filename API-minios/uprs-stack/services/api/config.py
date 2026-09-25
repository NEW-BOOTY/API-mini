# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
import os

API_PORT = int(os.getenv("API_PORT", "8080"))
API_HOST = os.getenv("API_HOST", "0.0.0.0")
POSTGRES_DSN = os.getenv("POSTGRES_DSN", "postgresql://uprs_user:uprs_pass@postgres:5432/uprs_db")
REDIS_URL = os.getenv("REDIS_URL", "redis://redis:6379/0")
PROVENANCE_PRIV_KEY_PATH = os.getenv("PROVENANCE_PRIV_KEY_PATH", "/app/provenance/keys/attestation_ed25519_private.pem")
PROVENANCE_PUB_KEY_PATH = os.getenv("PROVENANCE_PUB_KEY_PATH", "/app/provenance/keys/attestation_ed25519_public.pem")
