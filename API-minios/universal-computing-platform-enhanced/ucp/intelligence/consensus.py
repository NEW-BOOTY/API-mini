# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Combines multiple node proposals for the same task into one result.
Default strategy: confidence-weighted vote over recommended_action.
Rationale for default: majority vote alone ignores how confident each node
was; weighting by confidence means a single high-confidence node can
outweigh several low-confidence dissenters, which better reflects the
intent of "composition" over plain voting.
"""
from collections import defaultdict


def confidence_weighted(proposals):
    if not proposals:
        return {"recommended_action": "no_proposals", "confidence": 0.0, "votes": {}}
    weights = defaultdict(float)
    for p in proposals:
        weights[p["recommended_action"]] += p["confidence"]
    winner = max(weights, key=weights.get)
    total = sum(weights.values()) or 1.0
    return {
        "recommended_action": winner,
        "confidence": round(weights[winner] / total, 4),
        "votes": dict(weights),
        "strategy": "confidence_weighted",
    }


def majority_vote(proposals):
    if not proposals:
        return {"recommended_action": "no_proposals", "confidence": 0.0, "votes": {}}
    counts = defaultdict(int)
    for p in proposals:
        counts[p["recommended_action"]] += 1
    winner = max(counts, key=counts.get)
    return {
        "recommended_action": winner,
        "confidence": round(counts[winner] / len(proposals), 4),
        "votes": dict(counts),
        "strategy": "majority_vote",
    }
