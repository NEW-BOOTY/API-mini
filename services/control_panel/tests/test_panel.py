#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Control panel tests: pure-function checks + a live HTTP smoke test.
# Run: python3 -m pytest -q services/control_panel/tests/test_panel.py
#     (or: python3 -m pytest -q services/control_panel/tests/)
# =============================================================================
import json
import os
import sys
import tempfile
import threading
import urllib.request
import urllib.error
from http.server import ThreadingHTTPServer
from pathlib import Path

import pytest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))  # services/control_panel
import panel  # noqa: E402

# Redirect the panel's audit DB to a temp dir so tests never touch real data.
_TMP = Path(tempfile.mkdtemp(prefix="paneltest-"))
panel.PANEL_DB = _TMP / "panel.db"
panel.DATA_DIR = _TMP
panel._audit_init()


# ── pure functions ────────────────────────────────────────────────────────────
def test_constant_time_eq():
    assert panel.constant_time_eq(panel.PANEL_KEY, panel.PANEL_KEY) is True
    assert panel.constant_time_eq(panel.PANEL_KEY, "wrong") is False
    assert panel.constant_time_eq("", "") is False
    assert panel.constant_time_eq("a", "") is False


def test_test_counts_evidence():
    tc = panel.read_test_counts()
    assert "error" not in tc or tc.get("platform"), tc
    p = tc.get("platform")
    assert p, "expected platform test counts in release_evidence"
    assert p["total"] == 622 and p["passed"] == 619 and p["skipped"] == 3, p
    qe = tc.get("qualification_engine") or {}
    assert qe.get("pipeline_steps") == 12


def test_audit_chain_read_only_and_integrity():
    ac = panel.read_audit_chain(limit=5)
    assert ac.get("total", 0) > 0, "expected audit_chain rows in factory.db"
    assert ac["integrity"]["valid"] is True, "audit chain hash verification failed: " + str(ac["integrity"])
    # the reader must never return a write capability — purely structural check
    assert isinstance(ac["recent"], list)


def test_attestations_read():
    a = panel.read_attestations(limit=5)
    assert a.get("total", 0) > 0, "expected attestation files"
    assert "signed" in a and "unsigned" in a
    assert isinstance(a["sample"], list) and len(a["sample"]) <= 5


def test_panel_audit_chain_tamper_evident():
    panel.audit_record("test.action", "target-1", {"k": 1}, "rid-1")
    panel.audit_record("test.action", "target-2", {"k": 2}, "rid-2")
    v = panel.audit_verify()
    assert v["valid"] is True and v["total"] >= 2, v


def test_royalty_python_demo_runs():
    res = panel.run_royalty_python()
    assert "error" not in res, res
    assert res["enforce"]["auth_method"] in ("zk-snark", "api-key")
    assert res["aes"]["roundtrip_ok"] is True, res["aes"]
    assert res["kem"]["shared_secret_match"] is True, res["kem"]
    assert res["zk_verify"]["good_key_valid"] is True
    assert res["zk_verify"]["bad_key_valid"] is False
    assert res["verify_chain"]["valid"] is True


def test_subprocess_allowlists():
    # invalid lifecycle action must not reach the supervisor
    assert "start" in panel.LIFECYCLE_ACTIONS
    assert "explode" not in panel.LIFECYCLE_ACTIONS
    # dir regex rejects shell metacharacters
    assert panel.DIR_RE.match("orion-billing-123")
    assert not panel.DIR_RE.match("x; rm -rf /")
    assert not panel.DIR_RE.match("$(whoami)")
    # identity regex rejects injection
    assert panel.IDENTITY_RE.match("customer-42")
    assert not panel.IDENTITY_RE.match("a; b")


# ── live HTTP smoke test ──────────────────────────────────────────────────────
@pytest.fixture(scope="module")
def server():
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), panel.Handler)
    host, port = httpd.server_address
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    yield f"http://{host}:{port}", panel.PANEL_KEY
    httpd.shutdown()
    httpd.server_close()


def _get(base, path, headers=None):
    req = urllib.request.Request(base + path, headers=headers or {})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            return r.status, dict(r.headers), r.read()
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers or {}), e.read()


def _post(base, path, body, headers=None):
    h = {"Content-Type": "application/json"}
    if headers:
        h.update(headers)
    data = json.dumps(body).encode()
    req = urllib.request.Request(base + path, data=data, headers=h, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            return r.status, dict(r.headers), r.read()
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers or {}), e.read()


def test_health_public(server):
    base, _ = server
    st, hdr, body = _get(base, "/health")
    assert st == 200
    assert json.loads(body)["status"] == "ok"


def test_index_public(server):
    base, _ = server
    st, _, body = _get(base, "/")
    assert st == 200 and b"Operator Control Panel" in body


def test_auth_gates_401(server):
    base, _ = server
    # no key
    st, _, body = _get(base, "/api/session")
    assert st == 401, st
    assert b"unauthorized" in body
    # wrong key
    st, _, _ = _get(base, "/api/session", {"X-Panel-Key": "wrong"})
    assert st == 401


def test_login_and_protected_route(server):
    base, key = server
    st, _, body = _post(base, "/api/login", {}, {"X-Panel-Key": key})
    assert st == 200, (st, body)
    assert json.loads(body)["ok"] is True
    # protected route with correct key
    st, _, body = _get(base, "/api/session", {"X-Panel-Key": key})
    assert st == 200
    assert json.loads(body)["ok"] is True


def test_security_headers(server):
    base, _ = server
    _, hdr, _ = _get(base, "/health")
    assert hdr.get("X-Content-Type-Options") == "nosniff"
    assert hdr.get("X-Frame-Options") == "DENY"
    assert hdr.get("Referrer-Policy") == "no-referrer"
    assert "Permissions-Policy" in hdr
    csp = hdr.get("Content-Security-Policy", "")
    assert "default-src 'self'" in csp and "unsafe-inline" not in csp


def test_error_no_leak(server):
    base, key = server
    # invalid probe kind -> 400 with correlation id, no stack/file path
    st, _, body = _post(base, "/api/gateway/probe", {"kind": "explode"}, {"X-Panel-Key": key})
    assert st == 400, st
    txt = body.decode("utf-8")
    assert "correlation_id" in txt
    assert "Traceback" not in txt and "panel.py" not in txt and "/Volumes/" not in txt


def test_invalid_generate_count_rejected(server):
    base, key = server
    st, _, body = _post(base, "/api/generation/generate", {"count": 99}, {"X-Panel-Key": key})
    assert st == 400
    assert "correlation_id" in body.decode("utf-8")


def test_proof_tests_route(server):
    base, key = server
    st, _, body = _get(base, "/api/proof/tests", {"X-Panel-Key": key})
    assert st == 200
    tc = json.loads(body)
    p = tc.get("platform")
    assert p and p["total"] == 622


@pytest.mark.skipif(os.getenv("PANEL_TEST_LIVE") != "1",
                    reason="live gateway demo test; set PANEL_TEST_LIVE=1 to run")
def test_live_gateway_demo():
    started = panel.gateway_start()
    try:
        assert started.get("ok"), started
        benign = panel.gateway_probe("benign")
        assert benign["status"] == 200, benign
        noauth = panel.gateway_probe("noauth")
        assert noauth["status"] == 401, noauth
        sqli = panel.gateway_probe("sqli")
        assert sqli["status"] == 403, sqli
        xss = panel.gateway_probe("xss")
        assert xss["status"] == 403, xss
    finally:
        panel.gateway_stop()

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
