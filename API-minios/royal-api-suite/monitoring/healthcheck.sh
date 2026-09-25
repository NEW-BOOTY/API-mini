#!/usr/bin/env bash
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
curl -f http://localhost/health || exit 1
curl -f http://localhost/status || exit 1
echo "All services healthy"
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
