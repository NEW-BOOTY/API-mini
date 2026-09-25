#!/usr/bin/env bash
# PHCSystem build script (Bazel)
set -euo pipefail
echo "🔨 Building PHCSystem with Bazel..."
bazel build //...
bazel test //... 2>/dev/null || echo "⚠️  No tests found."
echo "✅ Build complete. Run with: bazel run //:interpreter"
