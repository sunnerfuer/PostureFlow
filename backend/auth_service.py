
import base64
import json
import os
from pathlib import Path

import keyring
from dotenv import load_dotenv
from PySide6.QtCore import QObject, Property, QThread, QTimer, QUrl, Signal, Slot
from supabase import create_client
from supabase.client import ClientOptions

from . import avatars
from .cloud_sync import upload_pending
from .sync_repository import has_pending


load_dotenv(Path(__file__).resolve().parents[1] / ".env")


SERVICE_NAME = "PostureFlow.Supabase"
CREDENTIAL_NAME = "current_session"


def save_session(session):
    if (
        session is None
        or not session.access_token
        or not session.refresh_token
    ):
        raise ValueError(
            "Сервер не вернул данные сессии"
        )

    keyring.set_password(
        SERVICE_NAME,
        CREDENTIAL_NAME,
        json.dumps({
            "access_token": session.access_token,
            "refresh_token": session.refresh_token
        })
    )


def delete_session():
    stored = keyring.get_password(
        SERVICE_NAME,
        CREDENTIAL_NAME
    )

    if stored is not None:
        keyring.delete_password(
            SERVICE_NAME,
            CREDENTIAL_NAME
        )


class AuthWorker(QThread):

    resultReady = Signal(str, str)
    profileReady = Signal(str, str, str)
    avatarReady = Signal(str, str, str)

    def __init__(
        self,
        action,
        name,
        email,
        password,
        url,
        key
    ):
        super().__init__()

        self.action = action
        self.name = name
        self.email = email
        self.password = password
        self.url = url
        self.key = key

    def run(self):
        try:
            if self.action in ("avatar_load", "avatar_upload", "avatar_remove"):
                self._avatar()
                return

            if self.action == "sync":
                self._sync_sessions()
                return

            if self.action == "restore":
                self._restore()
                return

            if self.action == "signout":
                self._signout()
                return

            if self.action == "update_name":
                self._update_name()
                return

            client = create_client(
                self.url,
                self.key
            )

            if self.action == "signup":
                response = client.auth.sign_up({
                    "email": self.email,
                    "password": self.password,
                    "options": {
                        "data": {
                            "name": self.name
                        }
                    }
                })

                if response.session is not None:
                    save_session(response.session)
                    self._emit_profile(response.user)

                    self.resultReady.emit(
                        "signed_in",
                        ""
                    )

                elif response.user is not None:
                    self.resultReady.emit(
                        "confirmation",
                        ""
                    )

                else:
                    self.resultReady.emit(
                        "error",
                        "Не удалось создать аккаунт"
                    )

            elif self.action == "signin":
                response = client.auth.sign_in_with_password({
                    "email": self.email,
                    "password": self.password
                })

                if (
                    response.user is not None
                    and response.session is not None
                ):
                    save_session(response.session)
                    self._emit_profile(response.user)

                    self.resultReady.emit(
                        "signed_in",
                        ""
                    )

                else:
                    self.resultReady.emit(
                        "error",
                        "Не удалось выполнить вход"
                    )

        except Exception as exc:
            if self.action.startswith("avatar_"):
                detail = str(exc).lower()
                if isinstance(exc, avatars.AvatarError):
                    message = str(exc)
                elif any(term in detail for term in ("policy", "403", "bucket", "unauthorized", "row-level")):
                    message = "Нет доступа к хранилищу фото. Проверьте bucket avatars и его политики."
                elif any(term in detail for term in ("jwt", "refresh token", "session", "401")):
                    message = "Сессия истекла. Войдите в аккаунт заново."
                else:
                    message = "Сервер не подтвердил операцию с фото. Проверьте подключение и повторите попытку."
                self.resultReady.emit("avatar_error", message)
                return
            status = (
                "profile_error"
                if self.action == "update_name"
                else "error"
            )
            self.resultReady.emit(status, self._human_error(exc))

        finally:
            self.password = ""

    def _avatar(self):
        data = avatars.prepare(self.email) if self.action == "avatar_upload" else None
        stored = keyring.get_password(SERVICE_NAME, CREDENTIAL_NAME)
        if not stored:
            raise avatars.AvatarError("Для управления фото войдите в аккаунт заново.")
        public_key = self.key.startswith("sb_publishable_")
        if not public_key:
            try:
                payload = self.key.split(".")[1]
                claims = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
                public_key = claims.get("role") == "anon"
            except (IndexError, ValueError, AttributeError):
                pass
        if not public_key:
            raise avatars.AvatarError("Для фотографий нужен клиентский ключ Supabase publishable или anon.")
        tokens = json.loads(stored)
        client = create_client(self.url, self.key, options=ClientOptions(
            auto_refresh_token=False, persist_session=False, storage_client_timeout=15))
        session = client.auth.set_session(tokens["access_token"], tokens["refresh_token"]).session
        if not session or str(session.user.id) != self.name:
            raise avatars.AvatarError("Аккаунт изменился. Откройте профиль заново.")
        save_session(session)
        user = client.auth.get_user(session.access_token).user
        if not user or str(user.id) != self.name:
            raise avatars.AvatarError("Сервер не подтвердил аккаунт.")
        if self.action == "avatar_load":
            path = avatars.owned_path(self.name, (user.user_metadata or {}).get("avatar_path"))
            url = avatars.cached_url(path)
            self.avatarReady.emit(self.name, path, url)
            if path and not url:
                data = client.storage.from_("avatars").download(path)
                url = avatars.write_cache(path, data)
                self.avatarReady.emit(self.name, path, url)
            self.resultReady.emit("avatar_done", "")
        else:
            warning = avatars.change(client, user, data, self.avatarReady.emit)
            self.resultReady.emit("avatar_done", warning)

    def _sync_sessions(self):
        # This action runs in the same serialized worker slot as all auth
        # actions. Never refresh a token independently in another thread.
        expected_user = self.name
        try:
            if not has_pending(expected_user):
                return
            if self.key.startswith("sb_secret_"):
                raise ValueError("Publishable key required")
            stored = keyring.get_password(SERVICE_NAME, CREDENTIAL_NAME)
            if not stored:
                return
            tokens = json.loads(stored)
            client = create_client(self.url, self.key, options=ClientOptions(
                auto_refresh_token=False,
                persist_session=False,
                postgrest_client_timeout=10,
            ))
            response = client.auth.set_session(
                tokens["access_token"], tokens["refresh_token"]
            )
            if response.session is None:
                raise RuntimeError("Session unavailable")
            if str(response.session.user.id) != expected_user:
                raise RuntimeError("Account mismatch")
            save_session(response.session)
            user = client.auth.get_user(response.session.access_token).user
            if user is None or str(user.id) != expected_user:
                raise RuntimeError("Account mismatch")
            client.postgrest.auth(response.session.access_token)
            sent, failed = upload_pending(client, expected_user,
                                          report=lambda text: print("[Sync]", text),
                                          limit=1)
            print(f"[Sync] Синхронизировано: {sent}, ошибок: {failed}")
        except Exception as exc:
            print("[Sync] Повтор позже:", type(exc).__name__)

    def _emit_profile(self, user):
        if user is None:
            return

        metadata = user.user_metadata or {}
        name = str(metadata.get("name") or "").strip()
        email = str(user.email or "").strip()
        user_id = str(user.id or "").strip()
        self.profileReady.emit(name, email, user_id)
        path = avatars.owned_path(user_id, metadata.get("avatar_path"))
        self.avatarReady.emit(user_id, path, avatars.cached_url(path))

    def _update_name(self):
        stored = keyring.get_password(SERVICE_NAME, CREDENTIAL_NAME)
        if not stored:
            self.resultReady.emit(
                "profile_error",
                "Для изменения имени необходимо войти в аккаунт"
            )
            return

        tokens = json.loads(stored)
        client = create_client(self.url, self.key)

        response = client.auth.set_session(
            tokens["access_token"],
            tokens["refresh_token"]
        )
        if response.session is None:
            self.resultReady.emit(
                "profile_error",
                "Сессия истекла. Войдите в аккаунт заново"
            )
            return

        # Сохраняем обновлённую пару токенов перед изменением профиля.
        save_session(response.session)
        updated = client.auth.update_user({
            "data": {"name": self.name}
        })

        if updated.user is None:
            self.resultReady.emit(
                "profile_error",
                "Не удалось сохранить имя в Supabase"
            )
            return

        self._emit_profile(updated.user)
        self.resultReady.emit("profile_updated", "")

    def _restore(self):
        try:
            stored = keyring.get_password(
                SERVICE_NAME,
                CREDENTIAL_NAME
            )

            if not stored:
                self.resultReady.emit(
                    "restore_missing",
                    ""
                )
                return

            try:
                tokens = json.loads(stored)

                access_token = tokens["access_token"]
                refresh_token = tokens["refresh_token"]

            except (ValueError, KeyError, TypeError):
                delete_session()

                self.resultReady.emit(
                    "restore_missing",
                    ""
                )
                return

            client = create_client(
                self.url,
                self.key
            )

            try:
                response = client.auth.set_session(
                    access_token,
                    refresh_token
                )

                if response.session is None:
                    delete_session()

                    self.resultReady.emit(
                        "restore_missing",
                        ""
                    )
                    return

                save_session(response.session)

                user_response = client.auth.get_user(
                    response.session.access_token
                )

                if user_response.user is None:
                    delete_session()

                    self.resultReady.emit(
                        "restore_missing",
                        ""
                    )
                    return

                self._emit_profile(user_response.user)
                self.resultReady.emit(
                    "restore_ok",
                    ""
                )

            except Exception as exc:
                message = str(exc).lower()

                invalid = any(
                    phrase in message
                    for phrase in (
                        "invalid refresh token",
                        "refresh token not found",
                        "session not found",
                        "invalid jwt",
                        "invalid token",
                        "user not found"
                    )
                )

                if invalid:
                    delete_session()

                    self.resultReady.emit(
                        "restore_missing",
                        ""
                    )

                else:
                    self.resultReady.emit(
                        "restore_error",
                        "Не удалось проверить сохранённый вход. "
                        "Проверьте подключение к интернету"
                    )

        except Exception as exc:
            print(
                "[Auth] Ошибка восстановления:",
                type(exc).__name__
            )

            self.resultReady.emit(
                "restore_error",
                "Не удалось прочитать сохранённую сессию Windows"
            )

    def _signout(self):
        try:
            stored = keyring.get_password(
                SERVICE_NAME,
                CREDENTIAL_NAME
            )

        except Exception as exc:
            print(
                "[Auth] Ошибка Windows Credential Manager:",
                type(exc).__name__
            )

            self.resultReady.emit(
                "error",
                "Не удалось получить сохранённую сессию Windows"
            )
            return

        warning = ""

        if stored:
            try:
                tokens = json.loads(stored)

                access_token = tokens["access_token"]
                refresh_token = tokens["refresh_token"]

                if not self.url or not self.key:
                    raise ValueError(
                        "Отсутствуют настройки Supabase"
                    )

                client = create_client(
                    self.url,
                    self.key
                )

                client.auth.set_session(
                    access_token,
                    refresh_token
                )

                client.auth.sign_out({
                    "scope": "local"
                })

            except Exception as exc:
                print(
                    "[Auth] Ошибка серверного выхода:",
                    type(exc).__name__
                )

                warning = (
                    "Вы вышли из приложения, "
                    "но завершение сессии на сервере "
                    "не удалось подтвердить"
                )

        try:
            delete_session()

        except Exception as exc:
            print(
                "[Auth] Ошибка удаления сессии:",
                type(exc).__name__
            )

            self.resultReady.emit(
                "error",
                "Не удалось удалить сохранённую "
                "авторизацию Windows"
            )
            return

        self.resultReady.emit(
            "signed_out",
            warning
        )

    @staticmethod
    def _human_error(exc):
        message = str(exc).lower()

        if "email not confirmed" in message:
            return (
                "Подтвердите электронную почту "
                "по ссылке из письма"
            )

        if "invalid login credentials" in message:
            return "Неверная почта или пароль"

        if "already registered" in message:
            return "Этот адрес уже зарегистрирован"

        if (
            "rate limit" in message
            or "too many requests" in message
        ):
            return (
                "Слишком много попыток. "
                "Попробуйте позже"
            )

        if (
            "password" in message
            and (
                "weak" in message
                or "short" in message
            )
        ):
            return (
                "Пароль не соответствует "
                "требованиям безопасности"
            )

        if (
            "keyring" in type(exc).__module__
            or "credential" in message
        ):
            return (
                "Не удалось сохранить вход "
                "в хранилище Windows"
            )

        return (
            "Не удалось выполнить запрос к Supabase. "
            "Проверьте подключение и повторите попытку"
        )


class AuthService(QObject):

    signedIn = Signal()
    signedOut = Signal(str)
    confirmationRequired = Signal()
    restoreFinished = Signal(bool)
    errorOccurred = Signal(str)
    profileChanged = Signal()
    userIdChanged = Signal()
    profileSaved = Signal()
    profileErrorOccurred = Signal(str)
    busyChanged = Signal()
    avatarChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)

        self._busy = False
        self._worker = None
        self._signout_after_avatar = False
        self._avatar_path = ""
        self._avatar_url = ""
        self._avatar_message = ""
        self._avatar_retry = QTimer(self)
        self._avatar_retry.setSingleShot(True)
        self._avatar_retry.timeout.connect(self._load_avatar)
        self._user_name = ""
        self._user_email = ""
        self._user_id = ""
        self._closing = False
        self._sync_requested = False
        self._sync_timer = QTimer(self)
        self._sync_timer.setInterval(30_000)
        self._sync_timer.timeout.connect(self.requestSync)
        self._sync_timer.start()

        self._url = os.getenv(
            "SUPABASE_URL",
            ""
        )

        self._key = os.getenv(
            "SUPABASE_KEY",
            ""
        )

    @Property(str, notify=avatarChanged)
    def avatarUrl(self):
        return self._avatar_url

    @Property(bool, notify=avatarChanged)
    def hasAvatar(self):
        return bool(self._avatar_path)

    @Property(str, notify=avatarChanged)
    def avatarMessage(self):
        return self._avatar_message

    @Property(bool, notify=busyChanged)
    def avatarBusy(self):
        return bool(self._worker and self._worker.action.startswith("avatar_"))

    @Slot(str, str, str)
    def _avatar_ready(self, uid, path, url):
        if uid != self._user_id or self._closing or self._signout_after_avatar:
            return
        self._avatar_path, self._avatar_url = path, url
        self.avatarChanged.emit()
        if path and not url:
            self._avatar_retry.start(100 if not self.avatarBusy else 30000)
        else:
            self._avatar_retry.stop()

    def _load_avatar(self):
        if self._closing or not self._user_id or not self._avatar_path or self._avatar_url:
            return
        if self._busy:
            self._avatar_retry.start(1000)
        else:
            self._start("avatar_load", self._user_id, "", "")

    @Slot(QUrl)
    def uploadAvatar(self, file):
        if self._user_id and file.isLocalFile():
            self._start("avatar_upload", self._user_id, file.toLocalFile(), "")

    @Slot()
    def removeAvatar(self):
        if self._user_id and self._avatar_path:
            self._start("avatar_remove", self._user_id, "", "")

    @Property(bool, notify=busyChanged)
    def busy(self):
        return self._busy

    @Property(str, notify=profileChanged)
    def userName(self):
        return self._user_name

    @Property(str, notify=profileChanged)
    def userEmail(self):
        return self._user_email

    @Property(str, notify=userIdChanged)
    def userId(self):
        return self._user_id

    @Slot(str, str, str)
    def _handle_profile_ready(self, name, email, user_id):
        self._user_name = name
        self._user_email = email
        if self._user_id != user_id:
            self._reset_avatar()
            self._user_id = user_id
            self.userIdChanged.emit()
        self.profileChanged.emit()

    def _reset_avatar(self):
        self._avatar_retry.stop()
        self._avatar_path = self._avatar_url = self._avatar_message = ""
        self.avatarChanged.emit()

    def _clear_profile(self):
        self._reset_avatar()
        self._user_name = ""
        self._user_email = ""
        if self._user_id:
            self._user_id = ""
            self.userIdChanged.emit()
        self.profileChanged.emit()

    @Slot()
    def requestSync(self):
        if self._closing or not self._user_id:
            return
        if self._busy:
            self._sync_requested = True
            return
        self._sync_requested = False
        self._start("sync", self._user_id, "", "")

    @Slot()
    def restoreSession(self):
        self._start(
            "restore",
            "",
            "",
            ""
        )

    @Slot(str, str, str)
    def signUp(self, name, email, password):
        self._start(
            "signup",
            name,
            email,
            password
        )

    @Slot(str, str)
    def signIn(self, email, password):
        self._start(
            "signin",
            "",
            email,
            password
        )

    @Slot()
    def signOut(self):
        if self.avatarBusy:
            self._signout_after_avatar = True
            self._avatar_retry.stop()
            return
        self._start(
            "signout",
            "",
            "",
            ""
        )

    @Slot(str)
    def updateProfileName(self, name):
        cleaned = name.strip()
        if len(cleaned) < 2 or len(cleaned) > 60:
            self.profileErrorOccurred.emit(
                "Имя должно содержать от 2 до 60 символов"
            )
            return
        self._start("update_name", cleaned, "", "")

    def _start(
        self,
        action,
        name,
        email,
        password
    ):
        if self._busy or self._closing:
            return

        if (
            action != "signout"
            and (
                not self._url
                or not self._key
            )
        ):
            message = (
                "Не найдены SUPABASE_URL "
                "и SUPABASE_KEY в файле .env"
            )
            if action == "update_name":
                self.profileErrorOccurred.emit(message)
            else:
                self.errorOccurred.emit(message)

            if action == "restore":
                self.restoreFinished.emit(False)

            return

        self._worker = AuthWorker(
            action,
            name,
            email,
            password,
            self._url,
            self._key
        )

        self._worker.avatarReady.connect(self._avatar_ready)
        if action.startswith("avatar_"):
            self._avatar_message = ""
            self.avatarChanged.emit()
        self._worker.profileReady.connect(
            self._handle_profile_ready
        )
        self._worker.resultReady.connect(
            self._handle_result
        )

        self._worker.finished.connect(
            self._finish_request
        )

        self._busy = True
        self.busyChanged.emit()

        self._worker.start()

    @Slot(str, str)
    def _handle_result(self, status, message):
        if status in ("avatar_done", "avatar_error"):
            if self._worker and self._worker.name == self._user_id:
                self._avatar_message = message
                self.avatarChanged.emit()
                if self._worker.action == "avatar_load" and self._avatar_path and not self._avatar_url:
                    self._avatar_retry.start(30000)
        elif status == "signed_in":
            self._sync_requested = True
            self.signedIn.emit()

        elif status == "signed_out":
            self._sync_requested = False
            self._clear_profile()
            self.signedOut.emit(message)

        elif status == "confirmation":
            self.confirmationRequired.emit()

        elif status == "restore_ok":
            self._sync_requested = True
            self.restoreFinished.emit(True)

        elif status == "restore_missing":
            self._clear_profile()
            self.restoreFinished.emit(False)

        elif status == "restore_error":
            self.errorOccurred.emit(message)
            self.restoreFinished.emit(False)

        elif status == "profile_updated":
            self.profileSaved.emit()

        elif status == "profile_error":
            self.profileErrorOccurred.emit(message)

        else:
            self.errorOccurred.emit(message)

    @Slot()
    def _finish_request(self):
        if self._worker is not None:
            self._worker.deleteLater()
            self._worker = None
        self._busy = False
        self.busyChanged.emit()
        if self._signout_after_avatar and not self._closing:
            self._signout_after_avatar = False
            self.signOut()
            return
        if self._sync_requested and not self._closing:
            self._sync_requested = False
            QTimer.singleShot(0, self.requestSync)

    @Slot()
    def shutdown(self):
        self._closing = True
        self._sync_timer.stop()
        self._sync_requested = False
        if (
            self._worker is not None
            and self._worker.isRunning()
        ):
            self._worker.wait()
