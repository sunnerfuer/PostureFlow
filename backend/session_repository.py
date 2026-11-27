"""Local persistence for monitoring sessions (no video or ML data)."""

from __future__ import annotations

import uuid
from contextlib import closing
from datetime import datetime, timedelta, timezone

from .database import get_connection, init_database


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def prepare_storage() -> None:
    """Initialize SQLite and mark sessions left open by a previous run."""
    init_database()
    recover_interrupted_sessions()


def create_session(user_id: str | None = None) -> tuple[str, str]:
    session_id = str(uuid.uuid4())
    started_at = utc_now()
    with closing(get_connection()) as connection, connection:
        connection.execute(
            """INSERT INTO monitoring_sessions
               (id, user_id, started_at, duration_seconds,
                paused_seconds, status, synced_at)
               VALUES (?, ?, ?, 0, 0, 'active', NULL)""",
            (session_id, user_id, started_at),
        )
    return session_id, started_at


def pause_session(session_id: str) -> None:
    timestamp = utc_now()
    with closing(get_connection()) as connection, connection:
        result = connection.execute(
            """UPDATE monitoring_sessions
               SET status = 'paused', synced_at = NULL
               WHERE id = ? AND status = 'active'""",
            (session_id,),
        )
        if result.rowcount != 1:
            raise RuntimeError("Нельзя поставить сеанс на паузу")
        connection.execute(
            """INSERT INTO session_pauses (session_id, started_at)
               VALUES (?, ?)""",
            (session_id, timestamp),
        )


def resume_session(
    session_id: str, duration_seconds: int, paused_seconds: int
) -> None:
    timestamp = utc_now()
    with closing(get_connection()) as connection, connection:
        result = connection.execute(
            """UPDATE monitoring_sessions
               SET status = 'active', duration_seconds = ?,
                   paused_seconds = ?, synced_at = NULL
               WHERE id = ? AND status = 'paused'""",
            (duration_seconds, paused_seconds, session_id),
        )
        if result.rowcount != 1:
            raise RuntimeError("Нельзя продолжить сеанс")
        closed = connection.execute(
            """UPDATE session_pauses SET ended_at = ?
               WHERE id = (
                 SELECT id FROM session_pauses
                 WHERE session_id = ? AND ended_at IS NULL
                 ORDER BY id DESC LIMIT 1
               )""",
            (timestamp, session_id),
        )
        if closed.rowcount != 1:
            raise RuntimeError("Не найдена открытая пауза")


def update_progress(
    session_id: str, duration_seconds: int, paused_seconds: int
) -> None:
    with closing(get_connection()) as connection, connection:
        result = connection.execute(
            """UPDATE monitoring_sessions
               SET duration_seconds = ?, paused_seconds = ?, synced_at = NULL
               WHERE id = ? AND status IN ('active', 'paused')""",
            (duration_seconds, paused_seconds, session_id),
        )
        if result.rowcount != 1:
            raise RuntimeError("Не удалось обновить сеанс")


def finish_session(
    session_id: str,
    duration_seconds: int,
    paused_seconds: int,
    status: str = "completed",
) -> None:
    if status not in ("completed", "interrupted"):
        raise ValueError("Недопустимый статус завершения")
    timestamp = utc_now()
    with closing(get_connection()) as connection, connection:
        result = connection.execute(
            """UPDATE monitoring_sessions
               SET status = ?, ended_at = ?,
                   duration_seconds = ?, paused_seconds = ?, synced_at = NULL
               WHERE id = ? AND status IN ('active', 'paused')""",
            (status, timestamp, duration_seconds, paused_seconds, session_id),
        )
        if result.rowcount != 1:
            raise RuntimeError("Не удалось завершить сеанс")
        # Complete an open pause if the user ended while paused.
        connection.execute(
            """UPDATE session_pauses SET ended_at = ?
               WHERE session_id = ? AND ended_at IS NULL""",
            (timestamp, session_id),
        )


def recover_interrupted_sessions() -> None:
    """Do not mistake a previously crashed session for a completed one.

    Use the last saved duration instead of counting the application's downtime.
    Progress is normally checkpointed every 5 seconds.
    """
    with closing(get_connection()) as connection, connection:
        rows = connection.execute(
            """SELECT id, started_at, duration_seconds
               FROM monitoring_sessions
               WHERE status IN ('active', 'paused')"""
        ).fetchall()
        for row in rows:
            started = datetime.fromisoformat(row["started_at"])
            approximate_end = started + timedelta(
                seconds=max(0, row["duration_seconds"])
            )
            open_pauses = connection.execute(
                """SELECT id, started_at FROM session_pauses
                   WHERE session_id = ? AND ended_at IS NULL""",
                (row["id"],),
            ).fetchall()
            for pause in open_pauses:
                pause_started = datetime.fromisoformat(pause["started_at"])
                approximate_end = max(approximate_end, pause_started)
            ended_at = approximate_end.isoformat(timespec="seconds")
            connection.execute(
                """UPDATE monitoring_sessions
                   SET status = 'interrupted', ended_at = ?
                   WHERE id = ?""",
                (ended_at, row["id"]),
            )
            connection.execute(
                """UPDATE session_pauses SET ended_at = ?
                   WHERE session_id = ? AND ended_at IS NULL""",
                (ended_at, row["id"]),
            )


def delete_session(session_id: str, user_id: str | None = None) -> bool:
    """Atomically remove a finalized owned session and queue cloud deletion if needed."""
    owner_clause = "user_id IS NULL" if user_id is None else "user_id = ?"
    params = (session_id,) if user_id is None else (session_id, user_id)
    with closing(get_connection()) as connection, connection:
        # Serialize with claim_upload: either no upload can start, or the
        # marker has been written and a cloud deletion must be queued.
        connection.execute("BEGIN IMMEDIATE")
        row = connection.execute(
            f"""SELECT id, user_id, synced_at, sync_started_at
                FROM monitoring_sessions
                WHERE id = ? AND {owner_clause}
                  AND status IN ('completed', 'interrupted')""", params
        ).fetchone()
        if row is None:
            return False
        if row["user_id"] is not None and (
            row["synced_at"] is not None or row["sync_started_at"] is not None
        ):
            connection.execute(
                """INSERT INTO pending_session_deletions
                   (session_id, user_id, requested_at) VALUES (?, ?, ?)""",
                (row["id"], row["user_id"], utc_now()),
            )
        result = connection.execute(
            f"DELETE FROM monitoring_sessions WHERE id = ? AND {owner_clause}",
            params,
        )
        if result.rowcount != 1:
            raise RuntimeError("Local session changed during deletion")
        return True


# -------- Read-only queries for the real History pages --------

_RU_MONTHS = (
    "января", "февраля", "марта", "апреля", "мая", "июня",
    "июля", "августа", "сентября", "октября", "ноября", "декабря",
)

_STATUS_LABELS = {
    "active": "Идёт",
    "paused": "На паузе",
    "completed": "Завершён",
    "interrupted": "Прерван",
}


def _local_time(value):
    """Interpret stored ISO timestamps as timezone-aware UTC and display locally."""
    if not value:
        return None
    stamp = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if stamp.tzinfo is None:
        stamp = stamp.replace(tzinfo=timezone.utc)
    return stamp.astimezone()


def _clock(seconds: int) -> str:
    seconds = max(0, int(seconds))
    hours, remainder = divmod(seconds, 3600)
    minutes, seconds = divmod(remainder, 60)
    return f"{hours:02d}:{minutes:02d}:{seconds:02d}"


def _display_session(row):
    started = _local_time(row["started_at"])
    ended = _local_time(row["ended_at"])
    total = max(0, int(row["duration_seconds"]))
    paused = min(total, max(0, int(row["paused_seconds"])))
    return {
        "id": row["id"],
        "userId": row["user_id"] or "",
        "startedIso": row["started_at"],
        "endedIso": row["ended_at"] or "",
        "date": f"{started.day} {_RU_MONTHS[started.month - 1]} {started.year}",
        "time": started.strftime("%H:%M:%S"),
        "end": ended.strftime("%H:%M:%S") if ended else "—",
        "duration": _clock(total - paused),
        "durationSeconds": total - paused,
        "totalDuration": _clock(total),
        "totalSeconds": total,
        "pausedDuration": _clock(paused),
        "pausedSeconds": paused,
        "pauseCount": int(row["pause_count"]),
        "status": row["status"],
        "statusLabel": _STATUS_LABELS.get(row["status"], row["status"]),
    }


def list_sessions(user_id: str | None = None, limit: int = 500) -> list[dict]:
    """Read only this account's local history (or guest rows if user_id is None)."""
    owner_clause = "s.user_id IS NULL" if user_id is None else "s.user_id = ?"
    params = [] if user_id is None else [user_id]
    params.append(max(1, min(int(limit), 2000)))

    with closing(get_connection()) as connection:
        rows = connection.execute(
            f"""SELECT s.id, s.user_id, s.started_at, s.ended_at,
                       s.duration_seconds, s.paused_seconds, s.status,
                       (SELECT COUNT(*) FROM session_pauses p
                        WHERE p.session_id = s.id) AS pause_count
                FROM monitoring_sessions s
                WHERE {owner_clause}
                ORDER BY s.started_at DESC, s.id DESC
                LIMIT ?""",
            tuple(params),
        ).fetchall()
    return [_display_session(row) for row in rows]


def get_session_detail(session_id: str, user_id: str | None = None) -> dict | None:
    """Read a session only when its owner matches the current account."""
    owner_clause = "s.user_id IS NULL" if user_id is None else "s.user_id = ?"
    params = (session_id,) if user_id is None else (session_id, user_id)
    with closing(get_connection()) as connection:
        row = connection.execute(
            f"""SELECT s.id, s.user_id, s.started_at, s.ended_at,
                       s.duration_seconds, s.paused_seconds, s.status,
                       (SELECT COUNT(*) FROM session_pauses p
                        WHERE p.session_id = s.id) AS pause_count
                FROM monitoring_sessions s
                WHERE s.id = ? AND {owner_clause}""",
            params,
        ).fetchone()
        if row is None:
            return None
        pauses = connection.execute(
            """SELECT started_at, ended_at FROM session_pauses
               WHERE session_id = ? ORDER BY started_at ASC, id ASC""",
            (session_id,),
        ).fetchall()

    data = _display_session(row)
    start = _local_time(row["started_at"])
    total = max(0, int(row["duration_seconds"]))
    result_pauses = []
    for pause in pauses:
        paused_from = _local_time(pause["started_at"])
        paused_to = _local_time(pause["ended_at"])
        # A still-open pause is not a completed interval.
        if paused_to is not None:
            seconds = max(0, int((paused_to - paused_from).total_seconds()))
        else:
            seconds = 0
        offset = max(0, int((paused_from - start).total_seconds()))
        result_pauses.append({
            "time": paused_from.strftime("%H:%M:%S"),
            "endTime": paused_to.strftime("%H:%M:%S") if paused_to else "—",
            "duration": _clock(seconds) if paused_to else "Не завершена",
            "offsetRatio": min(1.0, offset / total) if total else 0.0,
            "widthRatio": min(1.0, seconds / total) if total else 0.0,
        })
    data["pauses"] = result_pauses
    return data
