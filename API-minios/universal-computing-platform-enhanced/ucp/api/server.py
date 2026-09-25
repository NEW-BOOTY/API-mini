# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Optional FastAPI server. Only defines a real app if fastapi+uvicorn are
importable. Otherwise HAVE_FASTAPI is False and the CLI reports
requires_optional_dependency instead of pretending the server exists.
"""
try:
    from fastapi import FastAPI
    from pydantic import BaseModel

    HAVE_FASTAPI = True
except ImportError:
    HAVE_FASTAPI = False

if HAVE_FASTAPI:
    from ..core.filesystem import read_json
    from ..reality.compiler import compile_reality
    from ..reality.simulator import simulate
    from ..compute.planner import plan as compute_plan
    from ..trust.scoring import compute_trust_score
    from ..trust.policy import evaluate as trust_policy_evaluate
    from ..core.validation import validate_reality_doc
    from ..core.errors import ValidationError
    import os

    app = FastAPI(title="Universal Computing Platform API")

    @app.get("/health")
    def health():
        return {"status": "ok"}

    @app.get("/status")
    def status():
        from ..core.registry import CAPABILITIES
        return {"capabilities": CAPABILITIES}

    class DocIn(BaseModel):
        doc: dict

    @app.post("/validate")
    def validate_endpoint(body: DocIn):
        try:
            validate_reality_doc(body.doc)
            return {"valid": True}
        except ValidationError as e:
            return {"valid": False, "error": e.message}

    class SimulateIn(BaseModel):
        doc: dict
        steps: int = 10

    @app.post("/simulate")
    def simulate_endpoint(body: SimulateIn):
        if body.steps < 1 or body.steps > 100000:
            return {"error": True, "code": "validation_failed", "message": "steps must be between 1 and 100000"}
        model, _ = compile_reality(body.doc)
        return simulate(model, body.steps)

    @app.post("/compute-plan")
    def compute_plan_endpoint(body: dict):
        return compute_plan(body)

    @app.post("/trust-score")
    def trust_score_endpoint(body: DocIn):
        try:
            validate_reality_doc(body.doc)
            schema_valid = True
        except ValidationError:
            schema_valid = False
        policy_result = trust_policy_evaluate(body.doc, schema_valid)
        score = compute_trust_score(True, "ed25519", schema_valid, policy_result["decision"])
        return {"score": score, "policy": policy_result}

    @app.get("/reports")
    def list_reports():
        if not os.path.isdir("reports"):
            return {"reports": []}
        return {"reports": [f for f in os.listdir("reports") if f.endswith(".json")]}
