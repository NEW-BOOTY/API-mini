#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
echo "🚀 Starting Royal API Suite..."
docker-compose up -d --build
sleep 5
for i in {1..30}; do
  if curl -f http://localhost:8080/api/health >/dev/null 2>&1; then
    echo "✅ Services operational!"
    echo "🌐 Java API: http://localhost:8080"
    echo "🌐 Gateway: http://localhost:8000"
    echo "📚 Docs: http://localhost:8000/docs"
    break
  fi
  echo "Waiting... ($i/30)"
  sleep 2
done
