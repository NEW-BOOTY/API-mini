# Copyright © Devin B. Royal. All Rights Reserved.

# Commercial SPOS Operating Model

The API Factory now operates as a Software Production Operating System: a CLI, dashboard, registry, policy engine, security scanner, endpoint discovery system, signing suite, marketplace, queue runner, billing core, and productization pipeline sharing the same SQLite control plane.

## Productization

Run `factory productize MODULE` to create a customer package under `releases/products/`. The package includes source, deployment scripts, docs, client handoff material, proposal template, support model, pricing metadata, demo data, license activation metadata, SBOM, signed attestation, compliance report, security report, endpoint discovery report, checksums, invoice record, and a verification command.

## Security and Shadow APIs

Run `factory security scan MODULE` for defense-in-depth checks covering secret patterns, forbidden dependencies, tenant-boundary indicators, endpoint authentication, SBOM/attestation readiness through policy, and shadow API evidence. Run `factory endpoints discover MODULE` to inventory active FastAPI and Spring-style routes. FastAPI routes are treated as documented when generated OpenAPI is active; undocumented discovered routes are stored as high-severity shadow API findings.

## Verification Portal

Run `factory verify artifact PATH` to verify a package or attestation. The dashboard exposes verification history under the Verification Events section. Customer packages are considered valid only when checksum, SBOM, attestation, compliance report, and license evidence are present.

## Tenant, Billing, and Marketplace

Use `factory tenant create NAME --plan starter`, `factory apikey create TENANT NAME`, and `factory billing invoice TENANT` to create commercial tenant records, one-time API keys, and invoice artifacts. Use `factory marketplace publish MODULE --price "Contact sales"` to list a module in the local marketplace.

## Queues and Deployment

Use `factory queue submit security MODULE`, `factory queue submit productize MODULE`, and `factory queue run-once` for hosted-worker style execution. Use `factory deploy demo`, `factory deploy staging`, or `factory deploy production` to produce governed deployment manifests containing container names, module manifests, and required proof artifacts.

## Dashboard

Run `factory start` and open `http://127.0.0.1:8765/`. The dashboard includes health, modules, policy, security findings, endpoint discovery, marketplace, queues, releases/products, invoices, verification events, quarantine, and buttons for build, test, deploy, attest, compliance export, release, security scan, endpoint discovery, productize, publish, invoice, and verify.

## Zero Trust And Legal Compliance

Run `factory gateway policy` to generate the default zero-trust gateway policy, `factory mesh generate` to generate strict mTLS and service-mesh enforcement manifests, `factory legal generate` to create versioned commercial legal templates, and `factory audit verify` to prove the tamper-evident audit chain. Run `factory zero-trust check MODULE` before productization or deployment to combine policy, security, endpoint, gateway, mTLS, legal, and audit evidence into one report.

The supervised `api_gateway` service listens on `http://127.0.0.1:8787` and proxies to the governance API while enforcing authentication, JSON validation, WAF-style request blocking, per-tenant/IP throttling, generic error masking, and append-only audit-chain logging. Production deployments should set `GATEWAY_BOOTSTRAP_KEY` or an external OIDC verifier and put the gateway in front of every public service.

# Copyright © Devin B. Royal. All Rights Reserved.
