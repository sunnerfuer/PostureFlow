import sys

from PySide6.QtCore import QObject, Property, QSettings, QUrl, Signal, Slot
from PySide6.QtMultimedia import QSoundEffect

from .database import get_database_path


class NotificationService(QObject):
    settingsChanged = Signal()
    messageChanged = Signal()
    intervals = (0, 15, 30, 45, 60)

    def __init__(self, state, assets):
        super().__init__()
        self.state = state
        self.assets = assets
        self.desktop = None
        directory = get_database_path().parent
        self.settings = QSettings(str(directory / "notifications.ini"), QSettings.IniFormat)
        self.effect = QSoundEffect(self)
        self.effect.setVolume(0.55)
        self.effect.setSource(QUrl.fromLocalFile(str(assets / "sounds" / "notification.wav")))
        self.set_account("")
        state.sessionChanged.connect(self.check_break)
        state.monitoringChanged.connect(self.check_break)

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
        minutes = self.settings.value(self.prefix + "interval", 30, type=int)
        self._interval = minutes if minutes in self.intervals else 30
        self.next_break = self.state.activeSeconds + self._interval * 60
        self._unread = False
        self._title = self._body = ""
        self.messageChanged.emit()
        self.settingsChanged.emit()

    soundEnabled = Property(bool, lambda self: self._sound, notify=settingsChanged)
    systemEnabled = Property(bool, lambda self: self._system, notify=settingsChanged)
    intervalMinutes = Property(int, lambda self: self._interval, notify=settingsChanged)
    title = Property(str, lambda self: self._title, notify=messageChanged)
    body = Property(str, lambda self: self._body, notify=messageChanged)

    unread = Property(bool, lambda self: self._unread, notify=messageChanged)

    @Slot()
    def markRead(self):
        if self._unread:
            self._unread = False
            self.messageChanged.emit()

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
    def setInterval(self, minutes):
        if minutes in self.intervals and minutes != self._interval:
            self._interval = minutes
            self.next_break = self.state.activeSeconds + minutes * 60
            self.save("interval", minutes)

    @Slot()
    def check_break(self):
        if self.state.monitoringState == "not_started":
            self.next_break = self._interval * 60
        elif self._interval and self.state.monitoringActive and self.state.activeSeconds >= self.next_break:
            self.next_break = self.state.activeSeconds + self._interval * 60
            self.publish("PostureFlow — время отдохнуть!",
                         "Самое время сделать небольшой перерыв, встать и размяться")

    @Slot()
    def playSound(self):
        if self._sound and not self.effect.isPlaying():
            self.effect.play()

    def publish(self, title, body):
        self._unread = True
        self._title, self._body = title, body
        self.messageChanged.emit()
        self.playSound()
        if self._system and self.desktop and not self.desktop.show(title, body):
            print("[Notifications] Windows не приняла уведомление")

    @Slot()
    def close(self):
        self.state.sessionChanged.disconnect(self.check_break)
        self.state.monitoringChanged.disconnect(self.check_break)
        self.effect.stop()
        if self.desktop:
            self.desktop.close()
