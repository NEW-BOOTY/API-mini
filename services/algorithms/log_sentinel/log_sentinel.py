#!/usr/bin/env python3
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

"""Log Sentinel: anomaly clustering and incident summarization."""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path
from typing import Dict, Iterable, List, Tuple

SEVERITY_WEIGHT = {"TRACE": 0.1, "DEBUG": 0.2, "INFO": 0.3, "NOTICE": 0.5, "WARN": 1.0, "WARNING": 1.0, "ERROR": 1.8, "CRITICAL": 2.4, "FATAL": 2.7, "ALERT": 3.0}
TOKEN_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_./:-]*")
IP_RE = re.compile(r"\b(?:\d{1,3}\.){3}\d{1,3}\b")
HEX_RE = re.compile(r"\b0x[0-9a-fA-F]+\b|\b[0-9a-fA-F]{12,}\b")
NUM_RE = re.compile(r"\b\d+(?:\.\d+)?\b")
TS_RE = re.compile(r"^\s*(?P<ts>\d{4}-\d{2}-\d{2}[T ][0-9:.+-]+Z?)?\s*(?P<level>TRACE|DEBUG|INFO|NOTICE|WARN|WARNING|ERROR|CRITICAL|FATAL|ALERT)?\s*(?P<msg>.*)$", re.I)


def normalize(message: str) -> str:
    message = IP_RE.sub("<IP>", message)
    message = HEX_RE.sub("<HEX>", message)
    message = NUM_RE.sub("<NUM>", message)
    message = re.sub(r"\s+", " ", message).strip().lower()
    return message


def tokens(text: str) -> set[str]:
    return {t.lower() for t in TOKEN_RE.findall(normalize(text)) if len(t) > 2}


def parse_line(line: str, number: int) -> Dict[str, object]:
    match = TS_RE.match(line.strip())
    level = "INFO"
    msg = line.strip()
    ts = None
    if match:
        if match.group("level"):
            level = match.group("level").upper()
        msg = match.group("msg") or msg
        ts = match.group("ts")
    return {"line": number, "timestamp": ts, "level": level, "message": msg, "norm": normalize(msg), "tokens": tokens(msg)}


def jaccard(a: set[str], b: set[str]) -> float:
    if not a and not b:
        return 1.0
    return len(a & b) / float(len(a | b) or 1)


def cluster(records: List[Dict[str, object]], threshold: float) -> List[List[Dict[str, object]]]:
    clusters: List[List[Dict[str, object]]] = []
    centroids: List[set[str]] = []
    for rec in records:
        best_idx, best_score = -1, -1.0
        rtokens = rec["tokens"]
        assert isinstance(rtokens, set)
        for idx, centroid in enumerate(centroids):
            score = jaccard(rtokens, centroid)
            if score > best_score:
                best_idx, best_score = idx, score
        if best_idx >= 0 and best_score >= threshold:
            clusters[best_idx].append(rec)
            merged = set()
            for item in clusters[best_idx]:
                merged |= item["tokens"]  # type: ignore[operator]
            centroids[best_idx] = merged
        else:
            clusters.append([rec])
            centroids.append(set(rtokens))
    return clusters


def anomaly_score(group: List[Dict[str, object]], total: int) -> float:
    levels = Counter(str(item["level"]).upper() for item in group)
    severity = sum(SEVERITY_WEIGHT.get(level, 0.4) * count for level, count in levels.items()) / max(1, len(group))
    rarity = -math.log(max(len(group) / max(1, total), 0.0001))
    diversity = len({item["norm"] for item in group}) / max(1, len(group))
    return round(severity * 2.5 + rarity + diversity, 3)


def summarize(group: List[Dict[str, object]], total: int) -> Dict[str, object]:
    word_counts: Counter[str] = Counter()
    for item in group:
        word_counts.update(item["tokens"])  # type: ignore[arg-type]
    examples = [str(item["message"]) for item in group[:3]]
    levels = Counter(str(item["level"]).upper() for item in group)
    return {
        "score": anomaly_score(group, total),
        "count": len(group),
        "levels": dict(levels),
        "top_terms": [term for term, _ in word_counts.most_common(8)],
        "first_line": min(int(item["line"]) for item in group),
        "last_line": max(int(item["line"]) for item in group),
        "examples": examples,
    }


def load_records(path: Path) -> List[Dict[str, object]]:
    if not path.exists():
        raise FileNotFoundError(f"input file not found: {path}")
    return [parse_line(line, idx) for idx, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1) if line.strip()]


def main(argv: List[str]) -> int:
    parser = argparse.ArgumentParser(description="Cluster anomalous logs and produce incident summaries.")
    parser.add_argument("--input", "-i", required=True, help="Path to newline-delimited log file.")
    parser.add_argument("--threshold", type=float, default=0.42, help="Jaccard similarity threshold for clustering.")
    parser.add_argument("--top", type=int, default=5, help="Maximum incident groups to print.")
    parser.add_argument("--format", choices=("json", "text"), default="json", help="Output format.")
    args = parser.parse_args(argv)
    if not 0.05 <= args.threshold <= 0.95:
        parser.error("--threshold must be between 0.05 and 0.95")
    records = load_records(Path(args.input))
    groups = sorted((summarize(group, len(records)) for group in cluster(records, args.threshold)), key=lambda item: (-float(item["score"]), -int(item["count"])))[: args.top]
    payload = {"algorithm": "log_sentinel", "generated_at": datetime.utcnow().isoformat(timespec="seconds") + "Z", "clusters": groups}
    if args.format == "json":
        print(json.dumps(payload, indent=2, sort_keys=True))
    else:
        for idx, item in enumerate(groups, 1):
            print(f"{idx}. score={item['score']} count={item['count']} levels={item['levels']} terms={','.join(item['top_terms'])}")
            for example in item["examples"]:
                print(f"   - {example}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

# End of file. © 2026 Devin B. Royal. All rights reserved.
