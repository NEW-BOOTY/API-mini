# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..core.filesystem import read_json
from ..intelligence.node import IntelligenceNode
from ..intelligence.graph import topological_order
from ..intelligence.router import route
from ..intelligence.consensus import confidence_weighted


def run():
    doc = read_json("examples/api_factory.ucp.json")
    nodes = [IntelligenceNode.from_dict(n) for n in doc["nodes"]]
    order = topological_order(doc["tasks"])
    ok = len(order) == len(doc["tasks"])
    all_consensus_ok = True
    for task in doc["tasks"]:
        matched = route(task, nodes)
        proposals = [n.propose(task) for n in matched]
        result = confidence_weighted(proposals)
        if "recommended_action" not in result:
            all_consensus_ok = False
    return {"layer": "intelligence", "passed": ok and all_consensus_ok, "detail": {"task_order": order}}
