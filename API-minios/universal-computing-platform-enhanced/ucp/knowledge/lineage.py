# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Lineage hashing and graph construction over knowledge units."""
from ..core.hashing import sha256_hex


def lineage_hash(unit):
    return sha256_hex({"id": unit.id, "claim": unit.claim, "parents": sorted(unit.parents)})


def build_lineage(units):
    by_id = {u.id: u for u in units}
    children_of = {u.id: [] for u in units}
    for u in units:
        for p in u.parents:
            if p in children_of:
                children_of[p].append(u.id)
    return {
        u.id: {"lineage_hash": lineage_hash(u), "parents": u.parents, "children": children_of.get(u.id, [])}
        for u in units
    }
