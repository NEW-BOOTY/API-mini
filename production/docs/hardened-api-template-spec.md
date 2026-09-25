# Copyright © Devin B. Royal. All Rights Reserved.

# Hardened Generated API Template Specification

Every generated API must include:

- OAuth2/OIDC JWT middleware with issuer, audience, expiry, and role validation.
- Tenant model and tenant-scoped database queries.
- BOLA protection helper that verifies tenant/resource ownership before returning or mutating data.
- PostgreSQL migration files and a database abstraction.
- Strict request/response schemas with unknown field rejection.
- Per-tenant, per-token, and per-endpoint rate limits.
- Health, readiness, compliance, metrics, and attestation endpoints.
- OpenAPI metadata covering every route.
- Royalty specification metadata.
- SDK output directories for Python, JavaScript, and Java.
- Helm chart and Terraform module output.
- SBOM and provenance hooks.

Release is blocked when any generated API lacks these controls.

# Copyright © Devin B. Royal. All Rights Reserved.
