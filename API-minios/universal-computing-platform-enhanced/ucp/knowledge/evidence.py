# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Evidence grading by source type — explicit mapping, not a guess."""
GRADE_MAP = {"peer_reviewed": "A", "official_report": "B", "news": "C", "anecdote": "D", "unknown": "F"}


def grade_evidence(evidence_list):
    graded = []
    for ev in evidence_list:
        grade = GRADE_MAP.get(ev.get("source_type", "unknown"), "F")
        graded.append({**ev, "grade": grade})
    return graded
