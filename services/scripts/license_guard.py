# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

import os
import pathlib
import re
from typing import Optional

ROOT = pathlib.Path(__file__).resolve().parents[1]
POLICY = ROOT / "config" / "license_policy.yaml"

def _load_keys():
    if not POLICY.exists():
        return set()
    keys = set()
    for line in POLICY.read_text(encoding="utf-8").splitlines():
        text = line.strip()
        if text.startswith("- "):
            keys.add(text[2:].strip())
    return keys

def validate_license(candidate: Optional[str] = None) -> bool:
    key = candidate or os.environ.get("LICENSE_KEY", "")
    if not re.fullmatch(r"[A-Z0-9][A-Z0-9\-]{8,128}", key or ""):
        return False
    return key in _load_keys()

def require_license(candidate: Optional[str] = None):
    if not validate_license(candidate):
        raise PermissionError("missing_or_invalid_license_key")
    return True

# End of file. © 2026 Devin B. Royal. All rights reserved.
