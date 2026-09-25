# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Safe filesystem operations: path-traversal protection, atomic writes."""
import json
import os
from .errors import FileNotFoundUCPError, MalformedJSONError, PathTraversalError


def safe_resolve(base_dir, user_path):
    """Resolve user_path relative to base_dir; refuse to escape base_dir."""
    base_abs = os.path.abspath(base_dir)
    target_abs = os.path.abspath(os.path.join(base_dir, user_path))
    if not (target_abs == base_abs or target_abs.startswith(base_abs + os.sep)):
        raise PathTraversalError(f"Refusing to access path outside project root: {user_path}")
    return target_abs


def read_json(path):
    if not os.path.exists(path):
        raise FileNotFoundUCPError(f"File not found: {path}")
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except json.JSONDecodeError as e:
        raise MalformedJSONError(f"Malformed JSON in {path}: {e}")


def write_json_atomic(path, data):
    """Write JSON via temp file + rename so a crash never leaves a partial file."""
    directory = os.path.dirname(path) or "."
    os.makedirs(directory, exist_ok=True)
    tmp_path = path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, sort_keys=True)
        f.write("\n")
    os.replace(tmp_path, path)
    return path
