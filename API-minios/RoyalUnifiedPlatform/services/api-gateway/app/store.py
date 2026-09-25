"""Persistence layer for the unified SaaS platform."""

from __future__ import annotations

import json
import uuid
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator, Protocol
import sqlite3

from app.config import get_settings

COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved."


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


class DbCursor(Protocol):
    rowcount: int

    def fetchone(self) -> Any: ...

    def fetchall(self) -> list[Any]: ...


class DbConnection(Protocol):
    def execute(self, query: str, params: tuple[Any, ...] = ()) -> DbCursor: ...

    def executescript(self, script: str) -> None: ...

    def commit(self) -> None: ...

    def rollback(self) -> None: ...

    def close(self) -> None: ...


class PostgresConnection:
    def __init__(self, raw: Any):
        self.raw = raw

    def execute(self, query: str, params: tuple[Any, ...] = ()) -> Any:
        translated = query.replace("?", "%s")
        return self.raw.execute(translated, params)

    def executescript(self, script: str) -> None:
        for statement in script.split(";"):
            cleaned = statement.strip()
            if cleaned:
                self.raw.execute(cleaned)

    def commit(self) -> None:
        self.raw.commit()

    def rollback(self) -> None:
        self.raw.rollback()

    def close(self) -> None:
        self.raw.close()


def _sqlite_path(url: str) -> str:
    path = url.replace("sqlite:///", "", 1)
    Path(path).parent.mkdir(parents=True, exist_ok=True) if "/" in path else None
    return path


@contextmanager
def connect() -> Iterator[DbConnection]:
    url = get_settings().database_url
    if url.startswith("sqlite:///"):
        conn: DbConnection = sqlite3.connect(_sqlite_path(url))
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON")
    elif url.startswith("postgresql://") or url.startswith("postgres://"):
        try:
            import psycopg
            from psycopg.rows import dict_row
        except ImportError as exc:
            raise RuntimeError("psycopg is required for PostgreSQL DATABASE_URL values") from exc
        conn = PostgresConnection(psycopg.connect(url, row_factory=dict_row))
    else:
        raise RuntimeError("DATABASE_URL must start with sqlite:/// or postgresql://")
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def initialize_database() -> None:
    with connect() as conn:
        conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS organizations (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                plan TEXT NOT NULL DEFAULT 'free',
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS users (
                id TEXT PRIMARY KEY,
                tenant_id TEXT NOT NULL REFERENCES organizations(id),
                email TEXT NOT NULL UNIQUE,
                password_hash TEXT NOT NULL,
                role TEXT NOT NULL DEFAULT 'customer',
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS subscriptions (
                user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
                tier TEXT NOT NULL,
                status TEXT NOT NULL,
                monthly_quota INTEGER NOT NULL,
                used_units INTEGER NOT NULL DEFAULT 0,
                api_access_tier TEXT NOT NULL,
                license_mode TEXT NOT NULL DEFAULT 'saas',
                updated_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS api_keys (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                name TEXT NOT NULL,
                prefix TEXT NOT NULL,
                key_hash TEXT NOT NULL UNIQUE,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL,
                revoked_at TEXT
            );
            CREATE TABLE IF NOT EXISTS usage_events (
                id TEXT PRIMARY KEY,
                tenant_id TEXT NOT NULL,
                user_id TEXT NOT NULL,
                api_key_id TEXT,
                endpoint TEXT NOT NULL,
                units INTEGER NOT NULL,
                cost_usd REAL NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS audit_events (
                id TEXT PRIMARY KEY,
                tenant_id TEXT,
                actor_user_id TEXT,
                action TEXT NOT NULL,
                target TEXT NOT NULL,
                metadata TEXT NOT NULL,
                request_id TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS provenance_records (
                artifact_id TEXT NOT NULL,
                tenant_id TEXT NOT NULL,
                token TEXT NOT NULL,
                certificate TEXT NOT NULL,
                metadata TEXT NOT NULL,
                created_at TEXT NOT NULL,
                PRIMARY KEY (tenant_id, artifact_id)
            );
            CREATE TABLE IF NOT EXISTS compliance_exports (
                id TEXT PRIMARY KEY,
                tenant_id TEXT NOT NULL,
                user_id TEXT NOT NULL,
                export_type TEXT NOT NULL,
                payload TEXT NOT NULL,
                signature TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            """
        )


def row_to_dict(row: sqlite3.Row | None) -> dict[str, Any] | None:
    return dict(row) if row else None


def new_id() -> str:
    return str(uuid.uuid4())


def dumps(value: Any) -> str:
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


COPYRIGHT_FOOTER = "Copyright © 2026 Devin B. Royal. All Rights Reserved."
