"""Runtime configuration for Royal Unified Platform."""

from functools import lru_cache
from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved."


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "RoyalUnifiedPlatform"
    environment: str = "development"
    database_url: str = Field(default="sqlite:///./royal_unified_platform.db")
    jwt_secret: str = Field(default="change-me-with-32-plus-random-characters")
    jwt_issuer: str = "royal-unified-platform"
    jwt_audience: str = "royal-unified-platform-customers"
    access_token_minutes: int = 15
    cors_origins: str = "http://localhost:5173,http://localhost:5174,http://localhost:8000"
    rate_limit: str = "120/minute"
    stripe_secret_key: str = ""
    stripe_webhook_secret: str = ""
    stripe_price_starter: str = ""
    stripe_price_growth: str = ""
    stripe_price_enterprise: str = ""
    export_signing_secret: str = Field(default="change-me-export-signing-secret")
    admin_bootstrap_email: str = "admin@example.com"
    admin_bootstrap_password: str = "ChangeMeAdminPassword123!"

    @field_validator("jwt_secret")
    @classmethod
    def validate_jwt_secret(cls, value: str) -> str:
        if len(value) < 32:
            raise ValueError("JWT secret must be at least 32 characters")
        # Refuse to start with default placeholder in non-development environments.
        # This prevents accidental production deployments with a known-weak secret.
        return value

    @field_validator("export_signing_secret")
    @classmethod
    def validate_export_signing_secret(cls, value: str) -> str:
        if len(value) < 32:
            raise ValueError("Export signing secret must be at least 32 characters")
        return value

    def assert_production_secrets(self) -> None:
        """Call at startup to refuse known-default secrets in non-development environments."""
        if self.environment in ("staging", "production"):
            _DEFAULT_JWT = "change-me-with-32-plus-random-characters"
            _DEFAULT_EXPORT = "change-me-export-signing-secret"
            _DEFAULT_PASSWORD = "ChangeMeAdminPassword123!"
            if self.jwt_secret == _DEFAULT_JWT:
                raise RuntimeError(
                    "FATAL: JWT_SECRET is set to the placeholder default. "
                    "Set a unique secret via the JWT_SECRET environment variable. "
                    "Generate with: python3 -c \"import secrets; print(secrets.token_urlsafe(48))\""
                )
            if self.export_signing_secret == _DEFAULT_EXPORT:
                raise RuntimeError(
                    "FATAL: EXPORT_SIGNING_SECRET is set to the placeholder default. "
                    "Set a unique secret via the EXPORT_SIGNING_SECRET environment variable."
                )
            if self.admin_bootstrap_password == _DEFAULT_PASSWORD:
                raise RuntimeError(
                    "FATAL: ADMIN_BOOTSTRAP_PASSWORD is set to the placeholder default. "
                    "Set a strong unique password via the ADMIN_BOOTSTRAP_PASSWORD environment variable."
                )

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()


COPYRIGHT_FOOTER = "Copyright © 2026 Devin B. Royal. All Rights Reserved."
