"""Preview the local upload queue without network or database changes."""
from contextlib import closing
from backend.database import get_connection, get_database_path
from backend.sync_repository import pending_sessions


def main():
    if not get_database_path().is_file():
        print('Локальная база не найдена. Сначала запустите приложение')
        return
    with closing(get_connection()) as connection:
        guests = connection.execute(
            'SELECT COUNT(*) FROM monitoring_sessions WHERE user_id IS NULL'
        ).fetchone()[0]
        owners = connection.execute(
            'SELECT DISTINCT user_id FROM monitoring_sessions WHERE user_id IS NOT NULL ORDER BY user_id'
        ).fetchall()
    print('Гостевые сеансы (не отправляются):', guests)
    print('Аккаунтов с локальными записями:', len(owners))
    for number, row in enumerate(owners, start=1):
        queue = pending_sessions(row['user_id'])
        print(f'\nАккаунт {number}: готово к отправке {len(queue)}')
        for entry in queue:
            session = entry['session']
            print(f"  Сеанс: {session['id']} | {session['status']} | пауз: {len(entry['pauses'])}")
    print('\nПроверка завершена. Данные не отправлялись и не изменялись')


if __name__ == '__main__':
    main()
