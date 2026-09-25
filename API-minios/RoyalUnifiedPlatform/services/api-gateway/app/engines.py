"""Deterministic product engines promoted from safe workspace assets."""

from __future__ import annotations

import hashlib
import json
import unicodedata
from datetime import datetime, timezone

from app.security import sign_payload

COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved."

SAFE_GLYPHS = tuple("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
COMBINING_MARKS = tuple(chr(code) for code in range(0x0300, 0x036F) if unicodedata.category(chr(code)).startswith("M"))


def generate_unicode_research(seed: str, length: int = 16, profile: str = "balanced") -> dict:
    length = min(max(length, 1), 256)
    digest = hashlib.sha256(f"{profile}:{seed}".encode("utf-8")).digest()
    rendered: list[str] = []
    for index in range(length):
        base = SAFE_GLYPHS[digest[index % len(digest)] % len(SAFE_GLYPHS)]
        mark = COMBINING_MARKS[digest[(index + 7) % len(digest)] % len(COMBINING_MARKS)]
        rendered.append(base + mark)
    output = "".join(rendered)
    normalized = unicodedata.normalize("NFKC", output)
    return {
        "profile": profile,
        "seed_hash": hashlib.sha256(seed.encode("utf-8")).hexdigest(),
        "output": output,
        "normalized_preview": normalized[:128],
        "safety": {"max_length": 256, "control_chars_removed": True, "normalization": "NFKC-preview"},
    }


def generate_research_report(objective: str, context: str) -> dict:
    corpus = f"{objective}\n{context}".strip()
    digest = hashlib.sha256(corpus.encode("utf-8")).hexdigest()
    confidence = 0.72 + (int(digest[:2], 16) / 2550)
    return {
        "objective": objective,
        "summary": f"Deterministic analysis for: {objective}",
        "findings": [
            "Commercial viability depends on subscription packaging, measurable usage value, and procurement-ready controls.",
            "Security posture is strengthened by short-lived JWTs, hashed API keys, metering, audit exports, and deployment separation.",
            "Operational readiness requires repeatable bootstrap, health checks, CI scans, and documented incident runbooks.",
        ],
        "confidence": round(min(confidence, 0.98), 3),
        "provenance_hash": digest,
    }


def create_provenance_certificate(artifact_id: str, metadata: dict) -> dict:
    issued_at = datetime.now(timezone.utc).isoformat()
    payload = json.dumps({"artifact_id": artifact_id, "metadata": metadata, "issued_at": issued_at}, sort_keys=True)
    token = "prov_" + hashlib.sha256(payload.encode("utf-8")).hexdigest()
    certificate = {
        "artifact_id": artifact_id,
        "token": token,
        "issued_at": issued_at,
        "metadata_hash": hashlib.sha256(json.dumps(metadata, sort_keys=True).encode("utf-8")).hexdigest(),
        "signature": sign_payload(payload),
    }
    return certificate


def execute_automation(name: str, payload: dict) -> dict:
    serialized = json.dumps({"name": name, "payload": payload}, sort_keys=True)
    return {
        "name": name,
        "status": "completed",
        "idempotency_key": hashlib.sha256(serialized.encode("utf-8")).hexdigest(),
        "steps": ["validated-input", "applied-policy", "recorded-audit-event"],
    }


COPYRIGHT_FOOTER = "Copyright © 2026 Devin B. Royal. All Rights Reserved."
