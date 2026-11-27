"""Prepare finalized sessions and queued deletions for cloud sync."""
from __future__ import annotations

from contextlib import closing
from uuid import UUID, uuid5

from .database import get_connection


def pending_sessions(user_id: str, limit: int | None = None) -> list[dict]:
    """Return upload payloads for one registered user, never guest data."""
    owner = str(UUID(user_id))
    with closing(get_connection()) as connection:
        connection.execute("BEGIN")
        sql = """SELECT id, user_id, started_at, ended_at, duration_seconds,
                      paused_seconds, status
               FROM monitoring_sessions
               WHERE user_id = ? AND synced_at IS NULL
                 AND status IN ('completed', 'interrupted')
                 AND ended_at IS NOT NULL
               ORDER BY started_at, id"""
        params = (owner,)
        if limit is not None:
            sql += " LIMIT ?"
            params += (max(1, int(limit)),)
        rows = connection.execute(sql, params).fetchall()
        payloads = []
        for row in rows:
            session = dict(row)
            pauses = connection.execute(
                """SELECT id, session_id, started_at, ended_at
                   FROM session_pauses WHERE session_id = ? ORDER BY id""",
                (session['id'],),
            ).fetchall()
            if any(p['ended_at'] is None for p in pauses):
                raise ValueError('Завершённый сеанс содержит незакрытую паузу')
            prepared = []
            for pause in pauses:
                item = dict(pause)
                item['id'] = str(uuid5(UUID(session['id']), f"pause:{pause['id']}"))
                prepared.append(item)
            payloads.append({'session': session, 'pauses': prepared})
        return payloads


def pending_deletions(user_id: str, limit: int | None = None) -> list[str]:
    owner = str(UUID(user_id))
    with closing(get_connection()) as connection:
        sql = """SELECT session_id FROM pending_session_deletions
                 WHERE user_id = ? ORDER BY requested_at, session_id"""
        params = (owner,)
        if limit is not None:
            sql += " LIMIT ?"
            params += (max(1, int(limit)),)
        return [row["session_id"] for row in connection.execute(sql, params)]


def confirm_deletion(session_id: str, user_id: str) -> None:
    with closing(get_connection()) as connection, connection:
        connection.execute(
            "DELETE FROM pending_session_deletions WHERE session_id = ? AND user_id = ?",
            (str(UUID(session_id)), str(UUID(user_id))),
        )


def has_pending(user_id: str) -> bool:
    owner = str(UUID(user_id))
    with closing(get_connection()) as connection:
        return connection.execute(
            """SELECT 1 FROM pending_session_deletions WHERE user_id = ?
               UNION ALL
               SELECT 1 FROM monitoring_sessions
               WHERE user_id = ? AND synced_at IS NULL
                 AND status IN ('completed', 'interrupted')
                 AND ended_at IS NOT NULL LIMIT 1""", (owner, owner)
        ).fetchone() is not None
