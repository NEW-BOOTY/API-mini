# API Factory Architecture

<!--
  Copyright © Devin B. Royal. All Rights Reserved.
-->

The API Factory is now governed as a commercial software factory: root scripts manage lifecycle, manifests describe products, scans are policy-driven, generated products are registered, and build outputs can be attested.

## Operation

- Start all core services: `bash API_SUPERVISOR.SH start`
- Stop services: `bash API_SUPERVISOR.SH stop`
- Restart services: `bash API_SUPERVISOR.SH restart`
- Check status: `bash API_SUPERVISOR.SH status`
- Self-heal stale or stopped services: `bash API_SUPERVISOR.SH heal`
- Run one generation pass: `bash API_SUPERVISOR.SH run-once`
- Enable scheduled generation: `bash API_SUPERVISOR.SH enable-regeneration`
- Disable scheduled generation: `bash API_SUPERVISOR.SH disable-regeneration`
- Dashboard/API service: `bash governance_api.sh` or the supervised `governance_api` process

The supervisor validates PID files against the expected service command before trusting them. Stale PID files are removed automatically, graceful shutdown is attempted first, and stopped components are restarted by `heal`.

`api_regenerator` is a healthy daemon by default, but scheduled generation is idle unless explicitly enabled. This keeps production health checks from continuously dirtying the repository. `run-once` is the safest command for intentional generation; `enable-regeneration` creates `.factory_state/controls/regenerator.enabled` for continuous scheduled generation.

## Traversal And Quarantine

Traversal policy lives in `.factory_traversal.yml`. Normal scans use `code-only`, which includes active source and generated products while excluding archives, keys, environment files, logs, rootfs outputs, kernel trees, build caches, and dependency vendors.

Use:

- `bash factory_scan.sh --code-only`
- `bash factory_scan.sh --products-only`
- `bash factory_scan.sh --full-but-quiet`
- `bash factory_scan.sh --diagnostics`

The scanner permits the seven-level `polyglot_algorithm_suite` model, then treats deeper repeated suite paths as logical boundaries. Archive and OS/rootfs material is metadata-only unless explicitly handled by specialist tooling.

## Registry

`.factory_state/polyglot_registry.json` is the central uniqueness registry. It records generated APIs and suite algorithms with global ID, kind, name, namespace, owning path, language, and status.

Use:

- `bash polyglot_registry_check.sh --bootstrap`
- `bash polyglot_registry_check.sh`

Generators update the registry after processing specs. New suites must register before publishing names to avoid collisions with sibling, ancestor, or descendant suites.

## Signing And Attestation

Attestations are stored under `.factory_state/attestations`. A record includes source commit, build time, builder identity, module identity, file hashes, and an artifact digest. If `FACTORY_ATTESTATION_KEY` is present, the record includes an HMAC-SHA256 signature. Without it, the record is marked `unsigned-local` and remains useful as verifiable build metadata.

Use:

- `bash factory_attest.sh --module generated-apis --path generated_apis`
- `bash factory_attest.sh --module api-factory-core --path .`

Verification is deterministic: recompute the file hashes using the same governed scanner and compare the attestation digest. For signed records, verify the HMAC with the deployment-controlled `FACTORY_ATTESTATION_KEY`.

## Tenant, Metering, Billing, Admin, Compliance

The factory control plane exposes an operations CLI:

- `./factory status`
- `./factory generate api "Example API"`
- `./factory policy check MODULE`
- `./factory release MODULE`
- `bash factory_admin.sh status`
- `bash factory_admin.sh meter --tenant TENANT --subject SUBJECT --units 1`
- `bash factory_admin.sh bill --tenant TENANT --subject SUBJECT --units 1`
- `bash factory_admin.sh compliance-export --tenant TENANT --format json`

Metering and billing events are JSONL records under `.factory_state/metering` and `.factory_state/billing`. Compliance exports include registry count, attestation posture, traversal policy, module manifest reference, license model, and secret-management posture.

Generated APIs keep tenant readiness through API-key protected routes, structured logs, health endpoints, and deployment-time environment variables. Production deployments should replace local API-key defaults with tenant-scoped auth middleware and a secret manager-backed identity provider.

The SPOS dashboard is available from the governance API, defaulting to `http://127.0.0.1:8765` for local browsers and binding on `0.0.0.0:8765` for web preview/proxy compatibility. It reads the SQLite marketplace at `.factory_state/factory.db`, exposes REST endpoints under `/api/*`, and gives operators buttons for heal, build, test, deploy, attest, compliance export, release, and API generation.

## Commercial Productization Layer

The CLI now includes the commercial surface needed to sell, prove, and operate generated modules:

- `./factory productize MODULE`
- `./factory security scan MODULE`
- `./factory endpoints discover MODULE`
- `./factory verify artifact PATH`
- `./factory tenant create TENANT --plan starter`
- `./factory apikey create TENANT NAME`
- `./factory billing invoice TENANT`
- `./factory queue submit productize MODULE`
- `./factory queue run-once`
- `./factory marketplace publish MODULE --price "Contact sales"`
- `./factory deploy demo`
- `./factory deploy staging`
- `./factory deploy production`
- `./factory gateway policy`
- `./factory mesh generate`
- `./factory legal generate`
- `./factory audit verify`
- `./factory zero-trust check MODULE`

Productization writes customer-ready packages under `releases/products/` with source, deployment assets, documentation, SDK/source content, license activation metadata, pricing, demo data, support and proposal documents, SBOM, signed attestation, compliance report, endpoint inventory, security report, checksums, and verification instructions. The dashboard exposes these records through Productization, Security, Endpoint Discovery, Marketplace, Billing, Queues, Releases, and Verification sections.

The `api_gateway` service is supervised with the rest of the factory and listens on port `8787`. It is the local zero-trust ingress layer: authentication, WAF checks, JSON validation, throttling, generic error masking, and tamper-evident audit-chain records happen before requests are proxied to the governance API. Mesh manifests under `.factory_state/mesh` describe strict mTLS and deny-by-default authorization for Kubernetes/Istio deployments.

## Secrets

Tracked configs must not contain real passwords, JWT secrets, private keys, or tokens. Enterprise Provenance deployment now requires `DB_URL`, `JWT_SECRET`, and `POSTGRES_PASSWORD` from the environment. Local concrete values belong in ignored env files or an external secret manager. Example-only templates may use `replace-with-secret-manager-value`.

## Adding Products Safely

1. Add or generate the product under a managed root.
2. Add it to `.factory_modules.yml` with owner, purpose, build, test, deploy, and license fields.
3. Register APIs or algorithms with `bash polyglot_registry_check.sh --bootstrap`.
4. Run `bash factory_scan.sh --code-only`.
5. Run product tests.
6. Create an attestation with `bash factory_attest.sh --module NAME --path PATH`.
7. Export compliance evidence with `bash factory_admin.sh compliance-export --tenant TENANT --format json`.

<!--
  Copyright © Devin B. Royal. All Rights Reserved.
-->
