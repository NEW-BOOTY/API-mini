# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Identity record for an artifact: content hash + declared source path."""
from ..core.hashing import sha256_hex


def identity_for(doc, source_path):
    return {"content_hash": sha256_hex(doc), "source_path": source_path}
