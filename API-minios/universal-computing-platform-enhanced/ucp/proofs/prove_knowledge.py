# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..core.filesystem import read_json
from ..knowledge.genome import KnowledgeUnit
from ..knowledge.lineage import build_lineage
from ..knowledge.search import detect_contradictions


def run():
    doc = read_json("examples/knowledge_genome.json")
    units = [KnowledgeUnit.from_dict(u) for u in doc["units"]]
    lineage = build_lineage(units)
    contradictions = detect_contradictions(units)
    ok = len(lineage) == len(units)
    return {"layer": "knowledge", "passed": ok, "detail": {"unit_count": len(units), "contradiction_count": len(contradictions)}}
