# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ucp.core.filesystem import read_json
from ucp.knowledge.genome import KnowledgeUnit
from ucp.knowledge.search import detect_contradictions
from ucp.knowledge.lineage import build_lineage


def test_contradiction_detection_finds_boolean_conflict():
    doc = read_json("examples/knowledge_genome.json")
    units = [KnowledgeUnit.from_dict(u) for u in doc["units"]]
    contradictions = detect_contradictions(units)
    subjects = {c["subject"] for c in contradictions}
    assert "oxygen-supply-adequate" in subjects


def test_lineage_covers_all_units():
    doc = read_json("examples/knowledge_genome.json")
    units = [KnowledgeUnit.from_dict(u) for u in doc["units"]]
    lineage = build_lineage(units)
    assert len(lineage) == len(units)
