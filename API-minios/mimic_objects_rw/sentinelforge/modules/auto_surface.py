# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

import sys, os, re
sys.path.append(os.path.expanduser('~/sentinelforge'))
from lib.state_db import log_event

def normalize_url(url: str) -> str:
    return re.sub(r'#.*$', '', url)

def mine_parameters(data: dict) -> list:
    params = []
    stack = [data]
    while stack:
        obj = stack.pop()
        if isinstance(obj, dict):
            for k, v in obj.items():
                params.append(k)
                stack.append(v)
        elif isinstance(obj, list):
            stack.extend(obj)
    return list(set(params))

if __name__ == "__main__":
    log_event("SURFACE_AUTO", "Attack surface intelligence module online")

# /* End Copyright */
