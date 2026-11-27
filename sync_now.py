"""Manual sync test. Close PostureFlow before running this command."""
import json
import os
import sys

import keyring
from supabase import create_client
from supabase.client import ClientOptions

from backend.auth_service import SERVICE_NAME, CREDENTIAL_NAME, save_session
from backend.cloud_sync import upload_pending
from backend.database import get_database_path, init_database


def main():
    if not get_database_path().is_file():
        print('Локальная база не найдена. Сначала запустите PostureFlow')
        return 1
    url = os.getenv('SUPABASE_URL', '').strip()
    key = os.getenv('SUPABASE_KEY', '').strip()
    if not url or not key:
        print('Не найдены настройки Supabase в .env')
        return 1
    if key.startswith('sb_secret_'):
        print('Требуется publishable key, а не секретный ключ')
        return 1
    stage = 'чтение сохранённой авторизации'
    try:
        init_database()
        stored = keyring.get_password(SERVICE_NAME, CREDENTIAL_NAME)
        if not stored:
            print('Сначала войдите в аккаунт в PostureFlow и закройте приложение без выхода из аккаунта')
            return 1
        tokens = json.loads(stored)
        stage = 'восстановление авторизации'
        client = create_client(url, key, options=ClientOptions(
            auto_refresh_token=False,
            persist_session=False,
            postgrest_client_timeout=15,
        ))
        response = client.auth.set_session(tokens['access_token'], tokens['refresh_token'])
        if response.session is None:
            print('Не удалось восстановить сессию. Войдите в аккаунт заново')
            return 1
        # Preserve rotated refresh tokens in the existing Windows credential store.
        save_session(response.session)
        stage = 'проверка пользователя'
        user_response = client.auth.get_user(response.session.access_token)
        if user_response.user is None or not user_response.user.id:
            print('Не удалось подтвердить пользователя на сервере')
            return 1
        # Explicitly set the user's JWT for all Data API calls.
        client.postgrest.auth(response.session.access_token)
        print('Авторизация подтверждена. Отправляются только записи текущего аккаунта')
        stage = 'синхронизация сеансов и удалений'
        sent, failed = upload_pending(client, str(user_response.user.id))
        print(f'Синхронизировано: {sent}')
        print(f'Ошибок: {failed}')
        if failed:
            print('Не завершённые задания будут повторены при следующей синхронизации')
        return 1 if failed else 0
    except Exception as exc:
        print(f'Синхронизация остановлена | этап: {stage} | {type(exc).__name__}')
        return 1


if __name__ == '__main__':
    sys.exit(main())
