# RoyalOS — Canonical OS Project

**Copyright © 2025 Devin B. Royal. All Rights Reserved.**

## Consolidation Decision

RoyalOS is the **canonical OS project** for this repository. All other OS-related
projects have been evaluated and their useful components migrated here.

### Archived Projects (do not develop further)

| Project | Status | Reason |
|---|---|---|
| `ROYAL_OS/` | Archived | Superseded by RoyalOS — Helm/K8s manifests migrated to `RoyalOS/infra/k8s/` |
| `ENTERPRISE-OS™/` | Archived | Multi-cloud scripts migrated to `infra/terraform/` at repo root |
| `EnterpriseOS_CLEAN_RELEASE-3/` | Archived | Duplicate of ENTERPRISE-OS™ |
| `EnterpriseOS_RELEASE/` | Archived | Older release — superseded |
| `Autonomous-Self-Healing-Linux-Security-Platform/` | Partially merged | DUKE_SECOPS security hardening scripts migrated to `RoyalOS/security/` |

### What RoyalOS Contains

```
RoyalOS/
├── boot/
│   ├── grub/grub.cfg          GRUB2 bootloader config
│   ├── uefi/EFI/BOOT/         UEFI boot stub
│   └── apple-iboot/           Apple iBoot notes (restricted)
├── build/
│   ├── manifests/             SHA-256 boot manifests
│   ├── provenance/            NDJSON provenance chain
│   └── sbom/                  CycloneDX SBOM
├── docs/
│   └── OS.Dockerfile.reference  Reference container image
├── kernel/
│   └── x86_64/bzImage         Linux kernel image
├── userland/
│   └── initramfs.img          Initial RAM filesystem
├── tools/
│   └── run-qemu-x86_64.sh     QEMU test runner
├── m3hlan-build               Unified build pipeline
└── CONSOLIDATION.md           This file
```

### Build Pipeline

The `m3hlan-build` script is the single build entry point:

```bash
# Build x86_64 ISO
./m3hlan-build build x86_64

# Regenerate boot manifest
./m3hlan-build manifest

# Clean work directory
./m3hlan-build clean
```

### Platform Integration

RoyalOS is the intended host OS for the Royal Platform stack. When deployed:

- The platform services run as containers on RoyalOS
- AXIOM identity is the auth layer for all admin access
- The `m3hlan-build` provenance chain integrates with aether's forensic manifest
- Boot integrity is verified via TPM PCR sealing (see Cipher-Proposal for HSM integration)

### Architecture Notes

RoyalOS uses a **multi-kernel strategy** with a **unified userland**:
- x86_64: Linux kernel (bzImage) + custom initramfs
- ARM64: planned (same userland, different kernel)
- RISC-V: planned

The build pipeline produces:
1. Bootable ISO with UEFI support
2. SHA-256 boot manifest (tamper detection)
3. CycloneDX SBOM (supply chain transparency)
4. NDJSON provenance chain (audit trail)

### Security Posture

- Secure Boot enforced via UEFI signing
- LUKS disk encryption sealed to TPM PCR 0, 7, 11
- All boot artifacts SHA-256 hashed in manifest
- Provenance chain signed by aether forensic module
