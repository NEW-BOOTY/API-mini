#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Redis durable worker for SPOS production queues.
# =============================================================================

from __future__ import annotations

import json
import os
import subprocess
import time
from pathlib import Path

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
ROOT = Path(__file__).resolve().parents[2]
QUEUES = ["api-generation", "build", "test", "security-scan", "attestation", "productization", "deployment", "billing-events", "compliance-export"]
MAX_ATTEMPTS = int(os.getenv("SPOS_WORKER_MAX_ATTEMPTS", "3"))


def redis_client():
    try:
        import redis
    except ImportError as exc:
        raise RuntimeError("Redis worker requires redis Python package in production image") from exc
    return redis.Redis.from_url(os.environ["REDIS_URL"], decode_responses=True)


def run_factory(args: list[str]) -> dict:
    proc = subprocess.run([str(ROOT / "factory"), "--json", *args], cwd=ROOT, text=True, capture_output=True)
    return {"returncode": proc.returncode, "stdout": proc.stdout, "stderr": proc.stderr}


def execute(job: dict) -> dict:
    kind = job["type"]
    module = job.get("module", "")
    if kind == "api-generation":
        return run_factory(["generate", "api", job["name"], "--language", job.get("language", "python"), "--tenant", job.get("tenant", "platform")])
    if kind == "build":
        return run_factory(["build", "module", module])
    if kind == "test":
        return run_factory(["test", "module", module])
    if kind == "security-scan":
        return run_factory(["security", "scan", module])
    if kind == "attestation":
        return run_factory(["attest", "module", module])
    if kind == "productization":
        return run_factory(["productize", module])
    if kind == "deployment":
        return run_factory(["deploy", job.get("target", "demo")])
    if kind == "billing-events":
        return run_factory(["billing", "invoice", job.get("tenant", "platform")])
    if kind == "compliance-export":
        return run_factory(["compliance", "export", module])
    return {"returncode": 2, "stderr": f"unknown job type: {kind}", "stdout": ""}


def work_once() -> bool:
    client = redis_client()
    item = client.blpop([f"spos:queue:{name}" for name in QUEUES], timeout=5)
    if not item:
        return False
    queue_name, payload = item
    job = json.loads(payload)
    job["attempts"] = int(job.get("attempts", 0)) + 1
    result = execute(job)
    if result["returncode"] == 0:
        client.rpush("spos:queue:completed", json.dumps({"job": job, "result": result, "completed_at": int(time.time())}, sort_keys=True))
        return True
    if job["attempts"] >= MAX_ATTEMPTS:
        client.rpush("spos:queue:dead-letter", json.dumps({"job": job, "result": result, "failed_at": int(time.time())}, sort_keys=True))
        return True
    time.sleep(min(30, job["attempts"] * 5))
    client.rpush(queue_name, json.dumps(job, sort_keys=True))
    return True


def main() -> int:
    while True:
        work_once()


if __name__ == "__main__":
    raise SystemExit(main())

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
