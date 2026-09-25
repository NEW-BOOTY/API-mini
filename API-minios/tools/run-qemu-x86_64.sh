# Copyright © 2025 Devin B. Royal.
# All Rights Reserved.
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${ROOT_DIR}/images/x86_64.iso"

if [[ ! -f "${ISO}" ]]; then
  echo "[ERR] ISO not found: ${ISO}"
  echo "      Run: ./m3hlan-build build x86_64"
  exit 1
fi

QEMU_BIN="${QEMU_BIN:-qemu-system-x86_64}"
if ! command -v "${QEMU_BIN}" >/dev/null 2>&1; then
  echo "[ERR] qemu-system-x86_64 not found. Install QEMU."
  exit 1
fi

exec "${QEMU_BIN}" \
  -machine q35 \
  -m 2048 \
  -cpu max \
  -serial stdio \
  -display none \
  -cdrom "${ISO}" \
  -boot d

# Copyright © 2025 Devin B. Royal.
# All Rights Reserved.
