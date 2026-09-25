#!/usr/bin/env bash
BASE_URL="${1:-http://localhost:8080}"
API_KEY="sk_royal_test_local_dev_12345"
echo "🏥 Health Check"
curl -s -X POST "$BASE_URL/api/ghost-link/trap" -H "X-API-Key: $API_KEY" | grep -q trapId && echo "✅ Ghost-Link operational" || echo "❌ Ghost-Link failed"
curl -s -X POST "$BASE_URL/api/context-cutter/optimize" -H "X-API-Key: $API_KEY" -d "test" | grep -q optimized && echo "✅ Context-Cutter operational" || echo "❌ Context-Cutter failed"
curl -s -X POST "$BASE_URL/api/nano-cert/seal" -H "X-API-Key: $API_KEY" -d "test" | grep -q sealId && echo "✅ Nano-Cert operational" || echo "❌ Nano-Cert failed"
