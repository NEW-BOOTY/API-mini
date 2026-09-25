# Secret Management Model

<!--
  Copyright © Devin B. Royal. All Rights Reserved.
-->

The factory uses tracked templates and untracked concrete secrets.

- Required secrets are injected through environment variables or a deployment secret manager.
- `.env`, `.env.*`, `*.env`, keys, certificates, and token-like files are ignored and quarantined by traversal policy.
- Example files may contain obvious non-production placeholders such as `replace-with-secret-manager-value`.
- Build attestations must not embed secret values.
- Compliance exports report secret posture, not secret material.

Enterprise Provenance requires:

- `DB_URL`
- `JWT_SECRET`
- `POSTGRES_PASSWORD`

Local development can place concrete values in ignored files, but production should use a managed secret store and short-lived deployment credentials.

<!--
  Copyright © Devin B. Royal. All Rights Reserved.
-->
