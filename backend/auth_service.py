
import json
import os
from pathlib import Path

import keyring
from dotenv import load_dotenv
from PySide6.QtCore import QObject, Property, QThread, Signal, Slot
from supabase import create_client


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
            "Сервер не вернул данные сессии."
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
            if self.action == "restore":
                self._restore()
                return

            if self.action == "signout":
                self._signout()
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
                        "Не удалось создать аккаунт."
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

                    self.resultReady.emit(
                        "signed_in",
                        ""
                    )

                else:
                    self.resultReady.emit(
                        "error",
                        "Не удалось выполнить вход."
                    )

        except Exception as exc:
            self.resultReady.emit(
                "error",
                self._human_error(exc)
            )

        finally:
            self.password = ""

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
                        "Проверьте подключение к интернету."
                    )

        except Exception as exc:
            print(
                "[Auth] Ошибка восстановления:",
                type(exc).__name__
            )

            self.resultReady.emit(
                "restore_error",
                "Не удалось прочитать сохранённую сессию Windows."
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
                "Не удалось получить сохранённую сессию Windows."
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
                        "Отсутствуют настройки Supabase."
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
                    "не удалось подтвердить."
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
                "авторизацию Windows."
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
                "по ссылке из письма."
            )

        if "invalid login credentials" in message:
            return "Неверная почта или пароль."

        if "already registered" in message:
            return "Этот адрес уже зарегистрирован."

        if (
            "rate limit" in message
            or "too many requests" in message
        ):
            return (
                "Слишком много попыток. "
                "Попробуйте позже."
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
                "требованиям безопасности."
            )

        if (
            "keyring" in type(exc).__module__
            or "credential" in message
        ):
            return (
                "Не удалось сохранить вход "
                "в хранилище Windows."
            )

        return (
            "Не удалось выполнить запрос к Supabase. "
            "Проверьте подключение и повторите попытку."
        )


class AuthService(QObject):

    signedIn = Signal()
    signedOut = Signal(str)
    confirmationRequired = Signal()
    restoreFinished = Signal(bool)
    errorOccurred = Signal(str)
    busyChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)

        self._busy = False
        self._worker = None

        self._url = os.getenv(
            "SUPABASE_URL",
            ""
        )

        self._key = os.getenv(
            "SUPABASE_KEY",
            ""
        )

    @Property(bool, notify=busyChanged)
    def busy(self):
        return self._busy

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
        self._start(
            "signout",
            "",
            "",
            ""
        )

    def _start(
        self,
        action,
        name,
        email,
        password
    ):
        if self._busy:
            return

        if (
            action != "signout"
            and (
                not self._url
                or not self._key
            )
        ):
            self.errorOccurred.emit(
                "Не найдены SUPABASE_URL "
                "и SUPABASE_KEY в файле .env."
            )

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
        if status == "signed_in":
            self.signedIn.emit()

        elif status == "signed_out":
            self.signedOut.emit(message)

        elif status == "confirmation":
            self.confirmationRequired.emit()

        elif status == "restore_ok":
            self.restoreFinished.emit(True)

        elif status == "restore_missing":
            self.restoreFinished.emit(False)

        elif status == "restore_error":
            self.errorOccurred.emit(message)
            self.restoreFinished.emit(False)

        else:
            self.errorOccurred.emit(message)

    @Slot()
    def _finish_request(self):
        self._busy = False
        self.busyChanged.emit()

        if self._worker is not None:
            self._worker.deleteLater()
            self._worker = None

    @Slot()
    def shutdown(self):
        if (
            self._worker is not None
            and self._worker.isRunning()
        ):
            self._worker.wait()
