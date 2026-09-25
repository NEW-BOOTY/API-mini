# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Structured error types. CLI never surfaces raw tracebacks in normal use."""


class UCPError(Exception):
    """Base error with a machine-readable code and safe message."""

    code = "ucp_error"

    def __init__(self, message, details=None):
        super().__init__(message)
        self.message = message
        self.details = details or {}

    def to_dict(self):
        return {"error": True, "code": self.code, "message": self.message, "details": self.details}


class FileNotFoundUCPError(UCPError):
    code = "file_not_found"


class MalformedJSONError(UCPError):
    code = "malformed_json"


class ValidationError(UCPError):
    code = "validation_failed"


class PathTraversalError(UCPError):
    code = "path_traversal_denied"


class NotAvailableError(UCPError):
    code = "not_available"
