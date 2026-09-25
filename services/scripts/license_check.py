# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

import os
import sys
import json

def check_license():
    key = os.getenv("LICENSE_KEY")
    if not key or key != "DEVIN-ROYAL-PRO-2026-VALID":
        print(json.dumps({"error": "Invalid or missing LICENSE_KEY"}), file=sys.stderr)
        sys.exit(1)
    return True

if __name__ == "__main__":
    check_license()
End of file. © 2026 Devin B. Royal. All rights reserved.
