"""Startup guard against running the code on an out-of-date database.

The failure this exists to prevent: the models select a column no applied
migration has created, so *every* request — register, login, browse, bid,
accept — fails with a 500 and an `UndefinedColumn` buried in the server log.
Nothing about that points at the actual cause, which is simply that
`alembic upgrade head` was never run.

Checking once at startup turns a day of baffling 500s into one line that
says what to do.
"""

from __future__ import annotations

import logging

from alembic.config import Config
from alembic.script import ScriptDirectory
from sqlalchemy import Engine, inspect, text

logger = logging.getLogger(__name__)


class DatabaseOutOfDateError(RuntimeError):
    """The database schema is older than the code expects."""


def _head_revision() -> str | None:
    """The revision this checkout expects, or None if Alembic's config isn't
    reachable from the working directory (in which case there is nothing to
    compare against and the check quietly does nothing)."""
    try:
        heads = ScriptDirectory.from_config(Config("alembic.ini")).get_heads()
    except Exception:  # noqa: BLE001 — a missing/unreadable config is not an error here
        return None
    return heads[0] if len(heads) == 1 else None


def _applied_revision(engine: Engine) -> str | None:
    """The revision the database is actually at.

    None means the schema wasn't built by Alembic at all — which is the
    normal case for the test suite, where `Base.metadata.create_all()`
    creates everything and no `alembic_version` table exists. There is
    nothing meaningful to compare in that case.
    """
    try:
        if "alembic_version" not in inspect(engine).get_table_names():
            return None
        with engine.connect() as conn:
            return conn.scalar(text("SELECT version_num FROM alembic_version"))
    except Exception:  # noqa: BLE001 — never let a diagnostic break startup
        return None


def verify_schema_is_current(engine: Engine, *, strict: bool) -> None:
    """Compare the database's revision to this checkout's head.

    `strict` refuses to start: in production, serving 500s to every user is
    worse than not coming up at all. In development it logs loudly instead,
    so someone mid-migration isn't locked out of their own server.
    """
    expected = _head_revision()
    actual = _applied_revision(engine)
    if expected is None or actual is None or expected == actual:
        return

    message = (
        f"Database schema is out of date: it is at revision {actual}, but this "
        f"code expects {expected}. Requests will fail until you run: "
        f"alembic upgrade head"
    )
    if strict:
        raise DatabaseOutOfDateError(message)
    logger.error(message)
