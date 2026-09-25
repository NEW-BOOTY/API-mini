# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ucp.trust.scoring import compute_trust_score
from ucp.trust.policy import evaluate


def test_score_is_function_of_inputs_not_fixed():
    low = compute_trust_score(False, None, False, "deny")
    high = compute_trust_score(True, "ed25519", True, "allow")
    assert low < high
    assert high == 100


def test_policy_deny_by_default_on_empty_doc():
    result = evaluate({}, schema_valid=False)
    assert result["decision"] == "deny"
