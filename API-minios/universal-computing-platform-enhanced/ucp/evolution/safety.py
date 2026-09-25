# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Hard-coded safety rules for evolution mutations — not suggestions.
Any mutation targeting ucp/core/filesystem.py (path-safety logic) or any
file matching a "never touch" pattern is rejected outright, regardless of
--apply.
"""
NEVER_TOUCH_DIRS = ("ucp/core/",)
NEVER_TOUCH_FILES = ()  # reserved for any future file-level exception outside core/


def is_mutation_safe(file_path):
    normalized = file_path.replace("\\", "/")
    for blocked_dir in NEVER_TOUCH_DIRS:
        if blocked_dir in normalized:
            return False, f"mutations anywhere under {blocked_dir} are permanently disallowed"
    for blocked_file in NEVER_TOUCH_FILES:
        if normalized.endswith(blocked_file):
            return False, f"mutations to {blocked_file} are permanently disallowed"
    return True, "ok"
