# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
End-to-end API tests using FastAPI's TestClient. Skips cleanly (does not
error) if fastapi/httpx are not installed, via the same HAVE_FASTAPI
guard ucp/api/server.py itself uses — install with:
    pip install -e ".[api]"
"""
import json
import os
import pytest

from ucp.api.server import HAVE_FASTAPI

pytestmark = pytest.mark.skipif(not HAVE_FASTAPI, reason="fastapi/httpx not installed — install with pip install -e '.[api]'")

if HAVE_FASTAPI:
    from fastapi.testclient import TestClient
    from ucp.api.server import app
    from ucp.core.filesystem import read_json

    client = TestClient(app)


def test_health():
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json() == {"status": "ok"}


def test_status_reflects_real_capabilities():
    resp = client.get("/status")
    assert resp.status_code == 200
    data = resp.json()
    assert "capabilities" in data
    assert data["capabilities"]["reality_fabric"] == "implemented"


def test_validate_accepts_valid_hospital_doc():
    doc = read_json("examples/hospital.reality.json")
    resp = client.post("/validate", json={"doc": doc})
    assert resp.status_code == 200
    assert resp.json()["valid"] is True


def test_validate_rejects_broken_doc():
    broken = {"name": "broken-doc"}  # missing entities/systems
    resp = client.post("/validate", json={"doc": broken})
    assert resp.status_code == 200
    body = resp.json()
    assert body["valid"] is False
    assert "error" in body


def test_simulate_runs_real_steps():
    doc = read_json("examples/hospital.reality.json")
    resp = client.post("/simulate", json={"doc": doc, "steps": 20})
    assert resp.status_code == 200
    data = resp.json()
    assert data["steps_executed"] == 20


def test_compute_plan_selected_backend_is_available():
    resp = client.post("/compute-plan", json={"parallelism": 4, "variance": 0.1})
    assert resp.status_code == 200
    data = resp.json()
    assert data["selected_backend"] in data["available_backends"]
    assert data["real_quantum_used"] is False


def test_trust_score_in_range():
    doc = read_json("examples/hospital.reality.json")
    resp = client.post("/trust-score", json={"doc": doc})
    assert resp.status_code == 200
    data = resp.json()
    assert 0 <= data["score"] <= 100


def test_reports_endpoint_reflects_real_directory_contents():
    os.makedirs("reports", exist_ok=True)
    with open("reports/__test_marker_report.json", "w") as f:
        json.dump({"marker": True}, f)
    try:
        resp = client.get("/reports")
        assert resp.status_code == 200
        assert "__test_marker_report.json" in resp.json()["reports"]
    finally:
        os.remove("reports/__test_marker_report.json")
