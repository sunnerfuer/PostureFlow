
import sqlite3

from backend.database import init_database


database_path = init_database()

print("База данных успешно создана!")
print("Путь:", database_path)

connection = sqlite3.connect(database_path)

try:
    cursor = connection.execute("""
        SELECT name
        FROM sqlite_master
        WHERE type = 'table'
          AND name NOT LIKE 'sqlite_%'
        ORDER BY name
    """)

    tables = [row[0] for row in cursor.fetchall()]

    print("\nСозданные таблицы:")

    for table in tables:
        print("-", table)

    assert "monitoring_sessions" in tables
    assert "session_pauses" in tables

    print("\nПроверка пройдена!")

finally:
    connection.close()
