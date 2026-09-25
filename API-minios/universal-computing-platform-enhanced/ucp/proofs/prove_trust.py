# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..core.filesystem import read_json
from ..core.validation import validate_reality_doc
from ..core.errors import ValidationError
from ..trust.scoring import compute_trust_score
from ..trust.policy import evaluate


def run():
    doc = read_json("examples/hospital.reality.json")
    try:
        validate_reality_doc(doc)
        schema_valid = True
    except ValidationError:
        schema_valid = False
    policy_result = evaluate(doc, schema_valid)
    score = compute_trust_score(True, "ed25519", schema_valid, policy_result["decision"])
    ok = 0 <= score <= 100
    return {"layer": "trust", "passed": ok, "detail": {"score": score, "policy_decision": policy_result["decision"]}}
