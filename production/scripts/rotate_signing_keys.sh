#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Ed25519 signing key rotation helper for SPOS.
# =============================================================================

set -euo pipefail

KEY_DIR="${SPOS_KEY_DIR:-.factory_state/keys/ed25519}"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$KEY_DIR"

umask 077
openssl genpkey -algorithm Ed25519 -out "$KEY_DIR/spos-signing-$STAMP.private.pem"
openssl pkey -in "$KEY_DIR/spos-signing-$STAMP.private.pem" -pubout -out "$KEY_DIR/spos-signing-$STAMP.public.pem"
sha256sum "$KEY_DIR/spos-signing-$STAMP.public.pem" > "$KEY_DIR/spos-signing-$STAMP.public.pem.sha256"

ln -sfn "spos-signing-$STAMP.public.pem" "$KEY_DIR/current.public.pem"
printf 'private_key=%s\npublic_key=%s\n' "$KEY_DIR/spos-signing-$STAMP.private.pem" "$KEY_DIR/spos-signing-$STAMP.public.pem"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
