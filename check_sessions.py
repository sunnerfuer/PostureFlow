"""Read-only check of saved monitoring sessions."""

from backend.database import get_connection, get_database_path

print("SQLite:", get_database_path())
connection = get_connection()
try:
    rows = connection.execute("""
        SELECT id, started_at, ended_at, status,
               duration_seconds, paused_seconds, user_id
        FROM monitoring_sessions
        ORDER BY started_at DESC
        LIMIT 10
    """).fetchall()
    if not rows:
        print("Сеансов пока нет. Запустите мониторинг и завершите сеанс.")
    for row in rows:
        print("\nСеанс:", row["id"])
        print("Начало:", row["started_at"])
        print("Конец:", row["ended_at"])
        print("Статус:", row["status"])
        print("Общее время (сек):", row["duration_seconds"])
        print("Паузы (сек):", row["paused_seconds"])
        print("Время мониторинга (сек):",
              row["duration_seconds"] - row["paused_seconds"])
        print("Пользователь:", row["user_id"] or "пока не привязан")
        pauses = connection.execute("""
            SELECT started_at, ended_at
            FROM session_pauses
            WHERE session_id = ? ORDER BY id
        """, (row["id"],)).fetchall()
        print("Количество пауз:", len(pauses))
finally:
    connection.close()
