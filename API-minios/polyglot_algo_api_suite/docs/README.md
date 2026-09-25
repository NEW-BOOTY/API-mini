# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
# Polyglot Algorithm + API Suite

See Makefile and scripts/run_all.sh. All APIs require X-License-Key header.
License keys: see config/license.env

## Examples
1. Anomaly: curl -H "X-License-Key: dev-key-12345" -X POST localhost:8001/anomaly/score -d @examples/anomaly_input.json
2. Priority: curl -H "X-License-Key: dev-key-12345" -X POST localhost:8002/prioritize -d @examples/tasks.json
3. Meta: curl -H "X-License-Key: dev-key-12345" -X POST localhost:8000/meta/generate

# End of file. © 2026 Devin B. Royal. All rights reserved.
