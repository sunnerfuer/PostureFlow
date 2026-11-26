
import os
from pathlib import Path
from urllib.parse import urlparse, parse_qs

from dotenv import load_dotenv
from PySide6.QtCore import QObject, QThread, Signal, Slot, Property
from supabase import create_client

load_dotenv(Path(__file__).resolve().parents[1] / ".env")


class RecoveryWorker(QThread):
    resultReady = Signal(str, str)

    def __init__(self, action, value, password, url, key):
        super().__init__()
        self.action = action
        self.value = value
        self.password = password
        self.url = url
        self.key = key

    def run(self):
        try:
            client = create_client(self.url, self.key)

            if self.action == "request":
                client.auth.reset_password_for_email(
                    self.value.strip()
                )
                self.resultReady.emit("sent", "")

            elif self.action == "change":
                link = urlparse(self.value.strip())
                project = urlparse(self.url)

                if (
                    link.scheme != "https"
                    or link.netloc != project.netloc
                    or link.path.rstrip("/") != "/auth/v1/verify"
                ):
                    raise ValueError("Неверный адрес ссылки восстановления.")

                params = parse_qs(link.query)

                if params.get("type", [""])[0] != "recovery":
                    raise ValueError("Эта ссылка не предназначена для сброса пароля.")

                token = (
                    params.get("token_hash", [""])[0]
                    or params.get("token", [""])[0]
                )

                if not token:
                    raise ValueError("В ссылке отсутствует токен восстановления.")

                verification = client.auth.verify_otp({
                    "token_hash": token,
                    "type": "recovery"
                })

                if verification.session is None:
                    raise ValueError("Ссылка недействительна или устарела.")

                client.auth.update_user({
                    "password": self.password
                })

                self.resultReady.emit("changed", "")

        except Exception as exc:
            message = str(exc).lower()

            if isinstance(exc, ValueError):
                error = str(exc)
            elif "rate limit" in message:
                error = "Слишком много запросов. Попробуйте позже."
            elif "expired" in message or "invalid" in message:
                error = "Ссылка недействительна или устарела. Запросите новую."
            elif "password" in message:
                error = "Новый пароль не соответствует требованиям Supabase."
            else:
                error = "Не удалось выполнить операцию. Проверьте интернет."

            self.resultReady.emit("error", error)

        finally:
            self.password = ""
            self.value = ""


class RecoveryService(QObject):
    mailSent = Signal()
    passwordChanged = Signal()
    errorOccurred = Signal(str)
    busyChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)

        self._busy = False
        self._worker = None
        self._url = os.getenv("SUPABASE_URL", "")
        self._key = os.getenv("SUPABASE_KEY", "")

    @Property(bool, notify=busyChanged)
    def busy(self):
        return self._busy

    @Slot(str)
    def requestReset(self, email):
        self._start("request", email, "")

    @Slot(str, str)
    def changePassword(self, link, password):
        self._start("change", link, password)

    def _start(self, action, value, password):
        if self._busy:
            return

        if not self._url or not self._key:
            self.errorOccurred.emit("Не найдены настройки Supabase.")
            return

        self._worker = RecoveryWorker(
            action, value, password, self._url, self._key
        )

        self._worker.resultReady.connect(self._handle_result)
        self._worker.finished.connect(self._finish_request)

        self._busy = True
        self.busyChanged.emit()
        self._worker.start()

    @Slot(str, str)
    def _handle_result(self, status, message):
        if status == "sent":
            self.mailSent.emit()
        elif status == "changed":
            self.passwordChanged.emit()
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
        if self._worker is not None and self._worker.isRunning():
            self._worker.wait()
