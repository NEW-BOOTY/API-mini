# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""SHA-256 hashing helpers over canonical JSON."""
import hashlib
import json


def canonical_json_bytes(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":")).encode("utf-8")


def sha256_hex(obj):
    return hashlib.sha256(canonical_json_bytes(obj)).hexdigest()
