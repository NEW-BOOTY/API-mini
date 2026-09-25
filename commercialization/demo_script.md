# Copyright © Devin B. Royal. All Rights Reserved.

# API Factory Demo Script

## Goal

Show that API Factory is a real production-oriented platform, not a concept.

## 3-Minute Demo Flow

### 1. Opening

Say:

> This is API Factory. It helps turn API ideas into secure, deployable, customer-ready software products. The goal is to reduce the time between idea, implementation, validation, deployment, and commercial packaging.

### 2. Show The Platform Proof Command

Run:

```bash
cd /Volumes/IAmCdRom/API-FACTORY
./ultimate_factory_command.sh
```

Say:

> This command checks the platform end to end. It validates scripts, compiles Python modules, scans the workspace, heals services, verifies the live gateway, runs security checks, validates deployment targets, and tests generated APIs.

### 3. Show Gateway Health

Run:

```bash
curl -i http://127.0.0.1:8787/health
```

Say:

> This shows the live zero-trust gateway is running.

### 4. Show Unauthorized Access Protection

Run:

```bash
curl -i http://127.0.0.1:8787/api/factory/status
```

Say:

> This shows protected routes reject unauthenticated requests.

### 5. Show WAF/Traversal Protection

Run:

```bash
curl --path-as-is -i 'http://127.0.0.1:8787/../../etc/passwd'
```

Say:

> This shows malicious traversal-style requests are blocked.

### 6. Show Endpoint Discovery

Run:

```bash
./factory --json endpoints discover spos-reference-api-1778036056
```

Say:

> API Factory inventories endpoints so teams can see what exists and detect undocumented or risky routes.

### 7. Show Security And Policy Checks

Run:

```bash
./factory --json security scan spos-reference-api-1778036056
./factory --json policy check spos-reference-api-1778036056
./factory --json zero-trust check spos-reference-api-1778036056
```

Say:

> This validates security posture, policy requirements, and zero-trust controls.

### 8. Show Package Verification

Run:

```bash
pkg="$(find releases/products -maxdepth 1 -type f -name '*customer-package*.tar.gz' | sort | tail -1)"
./factory --json verify artifact "$pkg"
```

Say:

> This verifies the customer package contains the expected commercial handoff artifacts.

### 9. Close

Say:

> The business value is speed and discipline. API Factory helps teams build APIs faster while keeping deployment, security, compliance, and packaging in the workflow.

## Sales Close

Ask:

> Do you have one API project where speed, security, and deployment readiness matter enough to run a paid pilot?

# Copyright © Devin B. Royal. All Rights Reserved.
