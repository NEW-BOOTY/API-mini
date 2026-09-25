# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
from __future__ import annotations
import os
import json
import asyncio
from typing import Dict, Any
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
import psycopg
import redis
from . import scoring, policies, provenance
from .config import API_PORT, API_HOST, POSTGRES_DSN, REDIS_URL, PROVENANCE_PRIV_KEY_PATH

app = FastAPI(title="UPRS Compliance API", version="1.0")

class ScoreInput(BaseModel):
  asset: Dict[str, Any]
  context: Dict[str, Any]

def get_pg_conn():
  return psycopg.connect(POSTGRES_DSN)

def init_redis():
  return redis.Redis.from_url(REDIS_URL, decode_responses=True)

@app.get("/healthz")
def healthz():
  return {"status": "ok"}

@app.get("/readiness")
def readiness():
  try:
    with get_pg_conn() as conn:
      with conn.cursor() as cur:
        cur.execute("SELECT 1")
    r = init_redis()
    r.ping()
    return {"status": "ready"}
  except Exception as e:
    raise HTTPException(status_code=500, detail=str(e))

@app.get("/metrics")
def metrics():
  return {"metrics": {"uptime": "N/A"}}

@app.post("/risk/score-and-enforce")
def score_and_enforce(inp: ScoreInput):
  asset = inp.asset
  context = inp.context

  c = scoring.score_copyright(asset)
  p = scoring.score_privacy(asset, context)
  s = scoring.score_safety(asset)
  g = scoring.score_governance(context)
  o = scoring.score_operational(context)
  components = {"C": c, "P": p, "S": s, "G": g, "O": o}
  registry = policies.load_registry("/app/policies/registry.json")
  violations, actions = policies.evaluate(asset, context, registry)
  r = scoring.composite_score(c, p, s, g, o)
  decision = scoring.decision_from_score(r, components, violations)

  attestation = provenance.sign_attestation(
    PROVENANCE_PRIV_KEY_PATH,
    {
      "provenance": {
        "project": "UPRS Compliance API",
        "note": "Signed response attestation",
      },
      "input_digest": provenance.sha256_json({"asset": asset, "context": context}),
      "score": r,
      "components": components,
      "decision": decision,
      "actions": actions,
      "violations": violations,
    }
  )

  # persist attestation
  try:
    with get_pg_conn() as conn:
      with conn.cursor() as cur:
        cur.execute(
          "INSERT INTO attestations (created, asset_id, decision, score, components, actions, violations, attestation) VALUES (NOW(), %s, %s, %s, %s, %s, %s, %s) RETURNING id",
          (
            asset.get("id", "unknown"),
            decision,
            r,
            json.dumps(components),
            json.dumps(actions),
            json.dumps(violations),
            json.dumps(attestation),
          )
        )
        att_id = cur.fetchone()[0]
        conn.commit()
  except Exception as e:
    raise HTTPException(status_code=500, detail=f"DB error: {e}")

  return {
    "risk": r,
    "components": components,
    "decision": decision,
    "actions": actions,
    "attestation": attestation,
  }
