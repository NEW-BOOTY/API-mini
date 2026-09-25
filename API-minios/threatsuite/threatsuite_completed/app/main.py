""" 
Copyright © 2024 Devin B. Royal.
All Rights reserved.
"""
import importlib
import inspect
import logging
import json
import traceback
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from typing import Any, Dict, Optional
from app.utils.runner import safe_call_detector, list_detector_modules

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("threatsuite_api")

app = FastAPI(title="ThreatSuite API", version="0.1.0")


class RunRequest(BaseModel):
    module: str
    function: Optional[str] = None
    params: Optional[Dict[str, Any]] = None
    timeout_seconds: Optional[int] = 10


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/detectors")
def detectors():
    try:
        modules = list_detector_modules()
        return {"count": len(modules), "modules": modules}
    except Exception as e:
        logger.exception("Failed to list detectors")
        raise HTTPException(status_code=500, detail=str(e))


@app.post("/run")
def run(req: RunRequest):
    """
    Run a detector module safely.
    module: module path relative to project root, e.g. 'threatsuite.models.nlp.phish_classifier'
    function: optional function to call (defaults to 'run' or 'main' if present)
    params: dict to pass as kwargs to the function
    timeout_seconds: execution timeout (best-effort)
    """
    try:
        result = safe_call_detector(req.module, req.function, req.params or {}, req.timeout_seconds)
        return {"success": True, "result": result}
    except ValueError as ve:
        logger.warning("Validation error: %s", ve)
        raise HTTPException(status_code=400, detail=str(ve))
    except TimeoutError as te:
        logger.warning("Timeout: %s", te)
        raise HTTPException(status_code=504, detail=str(te))
    except Exception as e:
        logger.exception("Execution failed")
        raise HTTPException(status_code=500, detail="internal execution error")
