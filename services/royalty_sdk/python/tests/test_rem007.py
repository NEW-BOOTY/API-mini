"""
Copyright © Devin B. Royal. All Rights Reserved.
Regression tests for REM-007 — Sovereign.enforce() Decorator Authentication Bypass.

Verifies that the decorator mode runs the full enforcement pipeline (auth + trust +
policy) and blocks unauthenticated callers instead of letting them through.
"""
from __future__ import annotations

import base64
import json
import os
import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

# Make the SDK importable
_SDK_ROOT = Path(__file__).resolve().parents[1]
if str(_SDK_ROOT) not in sys.path:
    sys.path.insert(0, str(_SDK_ROOT))

from java1kind_royalty.sovereign import Sovereign, _extract_request_context

# ── Helpers ───────────────────────────────────────────────────────────────────

import tempfile, textwrap

_REM007_YAML = textwrap.dedent("""
    royalty: "1.0.0"
    security:
      mode: "hybrid"
      zk-auth:
        enabled: true
        schemes:
          - type: "zk-snark"
            endpoints: ["/test", "/patients", "/secure", "/protected"]
      adaptive-trust:
        enabled: true
        scoring:
          threshold: 0.85
          decay-rate: "exponential-15min"
    governance:
      policies: []
      compliance:
        standards: {}
""").strip()


def _make_sovereign(secret: str = "test-secret-32-bytes-long-enough!") -> Sovereign:
    tmp = tempfile.NamedTemporaryFile(mode="w", suffix=".yaml", delete=False)
    tmp.write(_REM007_YAML)
    tmp.close()
    return Sovereign(tmp.name, secret=secret)


def _valid_zk_header(sovereign: Sovereign, identity: str = "test-user") -> str:
    """Generate a valid ZK-proof bearer token."""
    return "Bearer " + sovereign.generate_zk_proof(identity)


def _build_ctx(headers: dict) -> dict:
    """Build a minimal request context dict with given headers."""
    return {
        "method": "GET",
        "path": "/test",
        "headers": headers,
        "body": b"",
        "query": {},
        "ip": "127.0.0.1",
        "user_agent": "test",
        "timestamp": 0,
    }


# ── Tests ─────────────────────────────────────────────────────────────────────

class TestREM007DecoratorAuthBypass(unittest.TestCase):
    """REM-007: decorator must enforce auth before executing the handler."""

    def setUp(self):
        self.sovereign = _make_sovereign()

    # Test 1 — decorator raises PermissionError when no ZK proof provided
    def test_decorator_raises_on_no_auth(self):
        """No credential in context → PermissionError before the handler runs."""
        body_called = []

        @self.sovereign.enforce(auth="zk-snark")
        def protected(req=None):
            body_called.append(True)
            return {"result": "secret"}

        ctx = _build_ctx({})
        # Inject a fake Request-like object so _extract_request_context returns
        # the empty-credential context we built above.
        class FakeRequest:
            method = "GET"
            url = MagicMock(path="/test")
            headers = {}
            query_params = {}
            client = MagicMock(host="127.0.0.1")

        with self.assertRaises(PermissionError):
            protected(FakeRequest())

        self.assertEqual(body_called, [],
                         "Handler must NOT execute when auth fails")

    # Test 2 — decorator allows execution when valid ZK proof provided
    def test_decorator_allows_valid_zk_proof(self):
        """Valid ZK proof token in Authorization header → handler executes."""
        token = self.sovereign.generate_zk_proof("test-user")

        @self.sovereign.enforce(auth="zk-snark")
        def protected(req=None):
            return {"result": "allowed"}

        class FakeRequest:
            method = "GET"
            url = MagicMock(path="/test")
            headers = {"x-royalty-proof": token}
            query_params = {}
            client = MagicMock(host="127.0.0.1")

        # Should not raise
        result = protected(FakeRequest())
        self.assertEqual(result, {"result": "allowed"})

    # Test 3 — decorator raises when wrong secret is used
    def test_decorator_raises_wrong_secret(self):
        """Token generated with a different secret fails authentication."""
        other_sovereign = _make_sovereign(secret="totally-different-secret-32bytes!!")
        token = other_sovereign.generate_zk_proof("attacker")

        @self.sovereign.enforce(auth="zk-snark")
        def protected(req=None):
            return {"result": "should not reach"}

        class FakeRequest:
            method = "GET"
            url = MagicMock(path="/test")
            headers = {"x-royalty-proof": token}
            query_params = {}
            client = MagicMock(host="127.0.0.1")

        with self.assertRaises(PermissionError):
            protected(FakeRequest())

    # Test 4 — decorator does NOT execute wrapped function on auth failure
    def test_handler_not_called_on_failure(self):
        """The wrapped function body must remain unexecuted on auth failure."""
        call_log = []

        @self.sovereign.enforce(auth="zk-snark")
        def sensitive_handler(req=None):
            call_log.append("executed")
            return {"data": "top-secret"}

        class FakeRequest:
            method = "GET"
            url = MagicMock(path="/test")
            headers = {}  # no auth
            query_params = {}
            client = MagicMock(host="127.0.0.1")

        try:
            sensitive_handler(FakeRequest())
        except PermissionError:
            pass

        self.assertEqual(call_log, [],
                         "Handler body executed despite auth failure — REM-007 regression")

    # Test 5 — decorated function executes when auth succeeds
    def test_handler_executes_on_success(self):
        """When auth passes the full handler body executes and returns its value."""
        token = self.sovereign.generate_zk_proof("authorised-user")
        execution_log = []

        @self.sovereign.enforce(auth="zk-snark")
        def handler(req=None):
            execution_log.append("ran")
            return {"status": "ok"}

        class FakeRequest:
            method = "GET"
            url = MagicMock(path="/test")
            headers = {"x-royalty-proof": token}
            query_params = {}
            client = MagicMock(host="127.0.0.1")

        result = handler(FakeRequest())
        self.assertIn("ran", execution_log,
                      "Handler did not execute despite successful auth")
        self.assertEqual(result["status"], "ok")

    # Test 6 — PII fields are encrypted in response when pii_fields specified
    def test_pii_fields_protected_in_response(self):
        """pii_fields option causes sensitive keys to be encrypted in the returned dict."""
        token = self.sovereign.generate_zk_proof("pii-user")

        @self.sovereign.enforce(auth="zk-snark", pii_fields=["diagnosis", "ssn"])
        def handler(req=None):
            return {"name": "Alice", "diagnosis": "confidential", "ssn": "123-45-6789"}

        class FakeRequest:
            method = "GET"
            url = MagicMock(path="/test")
            headers = {"x-royalty-proof": token}
            query_params = {}
            client = MagicMock(host="127.0.0.1")

        result = handler(FakeRequest())
        # The plain-text values must not appear in the output
        self.assertNotEqual(result.get("diagnosis"), "confidential",
                            "PII 'diagnosis' was not protected")
        self.assertNotEqual(result.get("ssn"), "123-45-6789",
                            "PII 'ssn' was not protected")
        # Non-PII field is unchanged
        self.assertEqual(result.get("name"), "Alice")


class TestExtractRequestContext(unittest.TestCase):
    """Unit tests for the _extract_request_context helper."""

    def test_fallback_context_when_no_request(self):
        ctx = _extract_request_context((), {}, "api-key")
        self.assertEqual(ctx["method"], "UNKNOWN")
        self.assertEqual(ctx["headers"], {})

    def test_fastapi_request_extracted(self):
        class Request:
            method = "POST"
            url = MagicMock(path="/api/v1/patients")
            headers = {"authorization": "Bearer token123", "user-agent": "test/1"}
            query_params = {"include": "all"}
            client = MagicMock(host="10.0.0.1")

        ctx = _extract_request_context((Request(),), {}, "zk-snark")
        self.assertEqual(ctx["method"], "POST")
        self.assertEqual(ctx["path"], "/api/v1/patients")
        self.assertEqual(ctx["ip"], "10.0.0.1")


if __name__ == "__main__":
    unittest.main()
