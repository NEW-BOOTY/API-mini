# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Provenance chain: this run's identity plus any prior receipt referenced."""
import os
from ..core.filesystem import read_json


def build_provenance(identity, prior_receipt_path=None):
    chain = [identity]
    if prior_receipt_path and os.path.exists(prior_receipt_path):
        prior = read_json(prior_receipt_path)
        chain.append({"prior_receipt_id": prior.get("receipt_id"), "prior_hash": prior.get("report_sha256")})
    return {"chain": chain, "chain_length": len(chain)}
