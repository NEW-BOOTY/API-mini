<!--
Copyright © 2025 Devin B. Royal.
All Rights Reserved.
-->
# RoyalOS

A multi-architecture OS ecosystem with **one consistent userland**, a **multi-kernel strategy**, and a **unified build pipeline** (`m3hlan-build`).

## Quick start (x86_64 ISO)
From the repo root:

```bash
./m3hlan-build build x86_64
```

Outputs:
- `images/x86_64.iso`
- `build/manifests/boot_manifest.json`
- `build/provenance/provenance.ndjson`
- `build/sbom/sbom.cdx.json`

## Run in QEMU (macOS/Linux)
```bash
./tools/run-qemu-x86_64.sh
```

## Tooling
The build tries multiple backends:
- `xorriso` or `genisoimage` (ISO creation)
- `mtools` (FAT ESP creation) or platform fallbacks

### macOS (Homebrew)
```bash
brew install xorriso mtools qemu
```

### Debian/Ubuntu
```bash
sudo apt-get update
sudo apt-get install -y xorriso mtools qemu-system-x86
```

## Notes
- Apple iBoot is treated as **documentation-only** (see `boot/apple-iboot/`).
- Keys are never committed. Put local keys under `build/keys/`.


<!--
Copyright © 2025 Devin B. Royal.
All Rights Reserved.
-->
