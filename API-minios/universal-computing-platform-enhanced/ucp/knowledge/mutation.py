# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Records the textual delta between a parent claim and a child claim."""
import difflib


def claim_diff(parent_claim, child_claim):
    return list(difflib.unified_diff(
        parent_claim.splitlines(), child_claim.splitlines(), lineterm=""
    ))
