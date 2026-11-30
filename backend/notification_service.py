import sys
import wave
from datetime import datetime

from PySide6.QtCore import QObject, Property, QSettings, QUrl, Signal, Slot
from PySide6.QtMultimedia import QSoundEffect

from .database import get_database_path


ENABLE_TEST_INTERVALS = True
ENABLE_REMINDER_LOG = True
DEFAULT_INTERVAL = 1800
NORMAL_INTERVALS = {0: "Выключено", 900: "15 минут", 1800: "30 минут",
                    2700: "45 минут", 3600: "60 минут"}
MELODIES = {"soft": "Мягкий сигнал", "bell": "Колокольчик", "purr": "Мурчание",
            "meow": "Мяу", "drop": "Капелька"}
TITLE = "PostureFlow — время отдохнуть!"
BODY = "Самое время сделать небольшой перерыв, встать и размяться"


def log(message):
    if ENABLE_REMINDER_LOG:
        print("[Reminder]", message, flush=True)


def playable(path):
    try:
        with wave.open(str(path), "rb") as wav:
            frames = wav.getnframes()
            size = frames * wav.getnchannels() * wav.getsampwidth()
            return (wav.getcomptype() == "NONE" and wav.getnchannels() in (1, 2)
                    and wav.getsampwidth() in (1, 2, 3) and 8000 <= wav.getframerate() <= 96000
                    and 0 < size <= 8_000_000 and len(wav.readframes(frames)) == size)
    except (OSError, EOFError, wave.Error, ValueError):
        return False


class NotificationService(QObject):
    settingsChanged = Signal()
    messageChanged = Signal()

    def __init__(self, state, assets):
        super().__init__()
        self.state = state
        self.assets = assets
        self.desktop = None
        self.intervals = dict(NORMAL_INTERVALS)
        if ENABLE_TEST_INTERVALS:
            self.intervals.update({30: "30 секунд (тест)", 60: "1 минута (тест)"})
        self.seconds = sorted(self.intervals)
        self.settings = QSettings(str(get_database_path().parent / "notifications.ini"), QSettings.IniFormat)
        self.effect = QSoundEffect(self)
        self.effect.setVolume(0.55)
        self.effect.playingChanged.connect(self._playing_changed)
        self.effect.statusChanged.connect(self._sound_status)
        self.set_account("")
        state.sessionChanged.connect(self.check_break)
        state.monitoringChanged.connect(self.check_break)

    def _playing_changed(self):
        if self.effect.isPlaying():
            log("Звук: воспроизведение началось")

    def _sound_status(self):
        if self.effect.status() == QSoundEffect.Status.Error:
            log("Звук: устройство или декодер вернули ошибку")

    def attach_window(self, window):
        if sys.platform == "win32":
            from .windows_notifications import WindowsNotifications
            self.desktop = WindowsNotifications(window, self.assets / "icons" / "notification_icon.png")

    def set_account(self, uid):
        self.effect.stop()
        if self.desktop:
            self.desktop.dismiss()
        self.prefix = "accounts/" + uid + "/" if uid else "guest/"
        self._sound = self.settings.value(self.prefix + "sound", True, type=bool)
        self._system = self.settings.value(self.prefix + "system", True, type=bool)
        key = self.prefix + "intervalSeconds"
        legacy = self.settings.value(self.prefix + "interval", 30, type=int)
        value = self.settings.value(key, legacy * 60, type=int)
        self._interval = value if value in self.seconds else DEFAULT_INTERVAL
        self.settings.setValue(key, self._interval)
        self.settings.sync()
        self._load_melodies()
        self.last_event = self.state.activeSeconds
        self._phase = None
        self._last_log = -60
        self._unread = self._pending = False
        self._history = []
        self.messageChanged.emit()
        self.settingsChanged.emit()
        log(f"Загружен интервал {self._interval} с")
        self.check_break()

    def _load_melodies(self):
        directory = self.assets / "sounds"
        self.files = {key: directory / (key + ".wav") for key in MELODIES
                      if playable(directory / (key + ".wav"))}
        if "soft" not in self.files and playable(directory / "notification.wav"):
            self.files = {"soft": directory / "notification.wav", **self.files}
        choice = self.settings.value(self.prefix + "melody", "soft")
        self._melody = choice if choice in self.files else next(iter(self.files), "")
        self.effect.setSource(QUrl.fromLocalFile(str(self.files[self._melody])) if self._melody else QUrl())

    soundEnabled = Property(bool, lambda self: self._sound, notify=settingsChanged)
    systemEnabled = Property(bool, lambda self: self._system, notify=settingsChanged)
    intervalLabels = Property("QStringList", lambda self: [self.intervals[k] for k in self.seconds], constant=True)
    intervalIndex = Property(int, lambda self: self.seconds.index(self._interval), notify=settingsChanged)
    melodyLabels = Property("QStringList", lambda self: [MELODIES[k] for k in self.files], notify=settingsChanged)
    melodyIndex = Property(int, lambda self: list(self.files).index(self._melody) if self._melody else -1, notify=settingsChanged)
    entries = Property("QVariantList", lambda self: self._history, notify=messageChanged)
    pending = Property(bool, lambda self: self._pending, notify=messageChanged)
    unread = Property(bool, lambda self: self._unread, notify=messageChanged)

    @Slot()
    def markRead(self):
        if self._unread:
            self._unread = False
            self.messageChanged.emit()

    @Slot(bool)
    def respond(self, pause):
        if not self._pending:
            return
        self._pending = self._unread = False
        self.messageChanged.emit()
        if pause and self.state.monitoringActive:
            self.state.pauseMonitoring()

    def save(self, key, value):
        self.settings.setValue(self.prefix + key, value)
        self.settings.sync()
        self.settingsChanged.emit()

    @Slot(bool)
    def setSound(self, enabled):
        self._sound = enabled
        if not enabled:
            self.effect.stop()
        self.save("sound", enabled)

    @Slot(bool)
    def setSystem(self, enabled):
        self._system = enabled
        if not enabled and self.desktop:
            self.desktop.dismiss()
        self.save("system", enabled)

    @Slot(int)
    def selectMelody(self, index):
        if 0 <= index < len(self.files):
            self.effect.stop()
            self._melody = list(self.files)[index]
            self.effect.setSource(QUrl.fromLocalFile(str(self.files[self._melody])))
            self.save("melody", self._melody)

    @Slot(int)
    def selectInterval(self, index):
        if 0 <= index < len(self.seconds):
            self._interval = self.seconds[index]
            self.save("intervalSeconds", self._interval)
            log(f"Выбран интервал {self._interval} с")
            if not self._interval:
                log("Напоминания выключены, отсчёт остановлен")
                self.respond(False)
            self.check_break()

    @Slot()
    def check_break(self):
        phase = self.state.monitoringState
        active = self.state.activeSeconds
        if phase == "not_started":
            self.last_event = 0
            self._last_log = -60
        if phase != self._phase:
            log(f"Состояние {phase}, активно {active} с")
            self._phase = phase
            if phase != "active" and self._pending:
                self.respond(False)
        if phase != "active" or not self._interval:
            return
        left = self.last_event + self._interval - active
        if left <= 0:
            self.last_event = active
            log(f"Достигнут интервал {self._interval} с, активно {active} с")
            self.publish()
        elif active - self._last_log >= 60:
            self._last_log = active
            log(f"Активно {active} с, осталось {left} с")

    @Slot()
    def playSound(self):
        if not self._sound or self.effect.isPlaying():
            log("Звук пропущен: выключен или уже воспроизводится")
            return
        if not self._melody or not playable(self.files[self._melody]):
            self._load_melodies()
            self.settingsChanged.emit()
        if self._melody:
            self.effect.play()
        else:
            log("Нет доступного WAV")

    def publish(self):
        duration = self.intervals[self._interval].replace(" (тест)", "")
        self._history = [{"time": datetime.now().strftime("%H:%M"), "title": TITLE,
                          "body": BODY, "interval": duration}] + self._history[:29]
        self._unread = self._pending = True
        self.messageChanged.emit()
        log("Создано внутреннее уведомление")
        try:
            self.playSound()
        except Exception as exc:
            log(f"Ошибка звука: {type(exc).__name__}")
        try:
            if self._system and self.desktop:
                log("Windows: запрос принят" if self.desktop.show(TITLE, BODY) else "Windows: запрос отклонён")
            else:
                log("Windows: канал выключен или недоступен")
        except Exception as exc:
            log(f"Ошибка Windows: {type(exc).__name__}")

    @Slot()
    def close(self):
        self.state.sessionChanged.disconnect(self.check_break)
        self.state.monitoringChanged.disconnect(self.check_break)
        self.effect.stop()
        if self.desktop:
            self.desktop.close()
