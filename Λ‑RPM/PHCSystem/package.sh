#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="PHCSystem"
VERSION="2.0.0"
DIST="$ROOT/dist"
PKG="$ROOT/packages"
mkdir -p "$PKG"
"$ROOT/build.sh"
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"
BUNDLE="$PKG/${APP}-${VERSION}-${OS}-${ARCH}"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/bin" "$BUNDLE/lib" "$BUNDLE/docs" "$BUNDLE/webgl"
cp "$DIST/phcsystem.jar" "$BUNDLE/lib/"
cp "$ROOT/scripts/phc" "$BUNDLE/bin/phc"
cp -a "$ROOT/docs"/* "$BUNDLE/docs/" 2>/dev/null || true
cp -a "$ROOT/webgl"/* "$BUNDLE/webgl/" 2>/dev/null || true
cat > "$BUNDLE/README-FIRST.txt" <<TXT
PHCSystem ${VERSION}
Run: ./bin/phc --help
Benchmark: ./bin/phc benchmark
WebGL: ./bin/phc webgl --no-open, then open webgl/index.html
TXT
( cd "$PKG" && tar -czf "${APP}-${VERSION}-${OS}-${ARCH}.tar.gz" "$(basename "$BUNDLE")" )
if command -v jpackage >/dev/null 2>&1; then
  mkdir -p "$PKG/native"
  jpackage --type app-image --name "$APP" --input "$DIST" --main-jar phcsystem.jar --main-class com.devinroyal.phc.cli.PHCMain --dest "$PKG/native" || true
fi
printf 'Packaged: %s\n' "$PKG/${APP}-${VERSION}-${OS}-${ARCH}.tar.gz"
# Copyright © 2026, Devin B. Royal. All rights reserved.
