# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ucp.core.filesystem import read_json
from ucp.intelligence.node import IntelligenceNode
from ucp.intelligence.graph import topological_order
from ucp.intelligence.router import route
from ucp.intelligence.consensus import confidence_weighted


def _load():
    return read_json("examples/api_factory.ucp.json")


def test_topological_order_respects_dependencies():
    doc = _load()
    order = topological_order(doc["tasks"])
    assert order.index("design-api") < order.index("secure-api") < order.index("deploy-api")


def test_routing_and_consensus():
    doc = _load()
    nodes = [IntelligenceNode.from_dict(n) for n in doc["nodes"]]
    task = doc["tasks"][0]
    matched = route(task, nodes)
    assert len(matched) == 1
    proposals = [n.propose(task) for n in matched]
    result = confidence_weighted(proposals)
    assert result["recommended_action"] in ("proceed", "defer")
