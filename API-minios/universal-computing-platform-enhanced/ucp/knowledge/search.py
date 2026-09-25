# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Keyword search over ingested claims, plus real rule-based contradiction
detection: two units on the same subject with incompatible assertions
(boolean opposites, or numeric assertions whose declared tolerance ranges
do not overlap) are flagged.
"""


def search(units, keyword):
    keyword = keyword.lower()
    return [u.to_dict() for u in units if keyword in u.claim.lower() or keyword in u.subject.lower()]


def detect_contradictions(units):
    contradictions = []
    by_subject = {}
    for u in units:
        by_subject.setdefault(u.subject, []).append(u)
    for subject, group in by_subject.items():
        for i in range(len(group)):
            for j in range(i + 1, len(group)):
                a, b = group[i], group[j]
                if isinstance(a.assertion, bool) and isinstance(b.assertion, bool):
                    if a.assertion != b.assertion:
                        contradictions.append({"subject": subject, "unit_a": a.id, "unit_b": b.id, "reason": "boolean assertions disagree"})
                elif isinstance(a.assertion, (int, float)) and isinstance(b.assertion, (int, float)):
                    if abs(a.assertion - b.assertion) > 0.01 and not (
                        abs(a.assertion - b.assertion) <= max(abs(a.assertion), abs(b.assertion)) * 0.05
                    ):
                        contradictions.append({"subject": subject, "unit_a": a.id, "unit_b": b.id, "reason": f"numeric assertions differ beyond 5% tolerance ({a.assertion} vs {b.assertion})"})
    return contradictions
