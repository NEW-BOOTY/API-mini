# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
mkdir -p reports/final

cat << 'HTML' > reports/final/report.html
<!DOCTYPE html>
<html>
<head>
    <title>SentinelForge Audit Report</title>
    <style>
        body { font-family: sans-serif; background: #1a1a1a; color: #eee; padding: 40px; }
        .card { background: #2d2d2d; border-left: 5px solid #e74c3c; padding: 15px; margin-bottom: 10px; }
        .header { border-bottom: 2px solid #3498db; padding-bottom: 10px; }
    </style>
</head>
<body>
    <div class="header"><h1>SentinelForge Security Review</h1></div>
    <h2>Target: $TARGET_URL</h2>
    <div class="card"><h3>Critical Vulnerabilities</h3><p>Detailed analysis in raw_data/</p></div>
</body>
</html>
HTML

log_info "Report generated at reports/final/report.html"

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
