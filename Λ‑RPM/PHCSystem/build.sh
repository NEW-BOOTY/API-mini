#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$ROOT/build/classes"
TEST_DIR="$ROOT/build/test-classes"
DIST_DIR="$ROOT/dist"
rm -rf "$ROOT/build" "$DIST_DIR"
mkdir -p "$BUILD_DIR" "$TEST_DIR" "$DIST_DIR"
find "$ROOT/src/main/java" -name '*.java' | sort > "$ROOT/build/sources.txt"
javac -encoding UTF-8 -Xlint:all -Werror -d "$BUILD_DIR" @"$ROOT/build/sources.txt"
jar --create --file "$DIST_DIR/phcsystem.jar" --main-class com.devinroyal.phc.cli.PHCMain -C "$BUILD_DIR" .
find "$ROOT/src/test/java" -name '*.java' | sort > "$ROOT/build/test-sources.txt"
javac -encoding UTF-8 -Xlint:all -Werror -cp "$BUILD_DIR" -d "$TEST_DIR" @"$ROOT/build/test-sources.txt"
java -cp "$BUILD_DIR:$TEST_DIR" com.devinroyal.phc.tests.PHCTestSuite
java -jar "$DIST_DIR/phcsystem.jar" benchmark >/dev/null
printf 'Built %s\n' "$DIST_DIR/phcsystem.jar"
# Copyright © 2026, Devin B. Royal. All rights reserved.
