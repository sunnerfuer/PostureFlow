
import os
import sqlite3
from pathlib import Path


def get_database_path():
    if os.name == "nt":
        base = Path(
            os.getenv(
                "LOCALAPPDATA",
                str(Path.home() / "AppData" / "Local")
            )
        )
        return base / "PostureFlow" / "postureflow.db"

    return Path.home() / ".postureflow" / "postureflow.db"


def get_connection():
    database_path = get_database_path()

    database_path.parent.mkdir(
        parents=True,
        exist_ok=True
    )

    connection = sqlite3.connect(
        database_path,
        timeout=10
    )

    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")

    return connection


def init_database():
    connection = get_connection()

    try:
        connection.executescript("""
            CREATE TABLE IF NOT EXISTS monitoring_sessions (
                id TEXT NOT NULL PRIMARY KEY,
                user_id TEXT,
                started_at TEXT NOT NULL,
                ended_at TEXT,

                duration_seconds INTEGER NOT NULL DEFAULT 0
                    CHECK (duration_seconds >= 0),

                paused_seconds INTEGER NOT NULL DEFAULT 0
                    CHECK (paused_seconds >= 0),

                status TEXT NOT NULL DEFAULT 'active'
                    CHECK (
                        status IN (
                            'active',
                            'paused',
                            'completed',
                            'interrupted'
                        )
                    ),

                synced_at TEXT,
                sync_started_at TEXT
            );

            CREATE INDEX IF NOT EXISTS
                idx_monitoring_sessions_user_started
            ON monitoring_sessions(user_id, started_at DESC);

            CREATE TABLE IF NOT EXISTS session_pauses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL,
                started_at TEXT NOT NULL,
                ended_at TEXT,

                FOREIGN KEY (session_id)
                    REFERENCES monitoring_sessions(id)
                    ON DELETE CASCADE
            );

            CREATE INDEX IF NOT EXISTS
                idx_session_pauses_session
            ON session_pauses(session_id);

            CREATE TABLE IF NOT EXISTS pending_session_deletions (
                session_id TEXT NOT NULL PRIMARY KEY,
                user_id TEXT NOT NULL,
                requested_at TEXT NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_pending_deletions_user
            ON pending_session_deletions(user_id, requested_at);
        """)

        # Additive migration for databases created before automatic sync.
        columns = {row["name"] for row in connection.execute(
            "PRAGMA table_info(monitoring_sessions)"
        )}
        if "sync_started_at" not in columns:
            connection.execute(
                "ALTER TABLE monitoring_sessions ADD COLUMN sync_started_at TEXT"
            )
        connection.commit()

    finally:
        connection.close()

    return get_database_path()
