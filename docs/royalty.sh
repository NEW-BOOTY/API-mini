# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

# Royalty CLI - the universal orchestrator
npm install -g @royalty/cli @royalty/sovereign-engine

# Language-specific SDKs
npm install @royalty/node-sdk        # Node.js
pip install royalty-python           # Python
go get github.com/royalty/go-sdk     # Go
composer require royalty/php-sdk     # PHP

# Gateway (Envoy-based with Royalty plugins)
kubectl apply -f https://royalty.sh/gateway/sovereign-gateway.yaml
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
