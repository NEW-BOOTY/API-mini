#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Database adapter for SQLite local mode and PostgreSQL production mode.
# =============================================================================

from __future__ import annotations

import os
import sqlite3
from contextlib import contextmanager
from pathlib import Path
from typing import Iterator

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."
ROOT = Path(__file__).resolve().parents[2]


def database_url() -> str:
    return os.getenv("DATABASE_URL", f"sqlite:///{ROOT / '.factory_state' / 'factory.db'}")


@contextmanager
def connection() -> Iterator[object]:
    url = database_url()
    if url.startswith("sqlite:///"):
        path = Path(url.replace("sqlite:///", "", 1))
        path.parent.mkdir(parents=True, exist_ok=True)
        conn = sqlite3.connect(path)
        conn.row_factory = sqlite3.Row
        try:
            yield conn
            conn.commit()
        finally:
            conn.close()
        return
    if url.startswith("postgresql://") or url.startswith("postgres://"):
        try:
            import psycopg
        except ImportError as exc:
            raise RuntimeError("PostgreSQL mode requires psycopg installed in the production image") from exc
        with psycopg.connect(url) as conn:
            yield conn
        return
    raise RuntimeError(f"unsupported DATABASE_URL scheme: {url.split(':', 1)[0]}")


def placeholder(index: int) -> str:
    url = database_url()
    return "%s" if url.startswith(("postgresql://", "postgres://")) else "?"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
