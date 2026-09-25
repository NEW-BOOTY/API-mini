# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Trust score: a real function of concrete inputs, 0-100. Never hardcoded.
Weights:
  hash_present        +20
  signature_method     +30 if ed25519, +10 if hash_only_simulated, +0 if none
  schema_valid         +30
  policy_allow         +20
"""


def compute_trust_score(hash_present, signature_method, schema_valid, policy_decision):
    score = 0
    score += 20 if hash_present else 0
    if signature_method == "ed25519":
        score += 30
    elif signature_method == "hash_only_simulated":
        score += 10
    score += 30 if schema_valid else 0
    score += 20 if policy_decision == "allow" else 0
    return score
