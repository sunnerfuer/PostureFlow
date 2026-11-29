"""Silent Windows Shell notifications associated with the existing Qt window."""
import ctypes
from ctypes import wintypes as w

from PySide6.QtCore import QAbstractNativeEventFilter, QTimer, Qt
from PySide6.QtGui import QGuiApplication, QImage


class NotifyIconData(ctypes.Structure):
    _fields_ = [
        ("cbSize", w.DWORD), ("hWnd", w.HWND), ("uID", w.UINT),
        ("uFlags", w.UINT), ("uCallbackMessage", w.UINT), ("hIcon", w.HICON),
        ("szTip", w.WCHAR * 128), ("dwState", w.DWORD), ("dwStateMask", w.DWORD),
        ("szInfo", w.WCHAR * 256), ("uTimeout", w.UINT), ("szInfoTitle", w.WCHAR * 64),
        ("dwInfoFlags", w.DWORD), ("guidItem", ctypes.c_byte * 16), ("hBalloonIcon", w.HICON),
    ]


class WindowsNotifications(QAbstractNativeEventFilter):
    def __init__(self, window, logo):
        super().__init__()
        self.window = window
        self.notify = ctypes.windll.shell32.Shell_NotifyIconW
        self.notify.argtypes = [w.DWORD, ctypes.POINTER(NotifyIconData)]
        self.notify.restype = w.BOOL
        self.callback = ctypes.windll.user32.RegisterWindowMessageW("PostureFlow.BreakNotification")
        size = ctypes.windll.user32.GetSystemMetrics(11)  # SM_CXICON
        self.icon = QImage(str(logo)).scaled(size, size, Qt.KeepAspectRatio, Qt.SmoothTransformation).toHICON()
        self.data = NotifyIconData()
        self.data.cbSize = ctypes.sizeof(self.data)
        self.data.hWnd = int(window.winId())
        self.data.uID = 1
        self.data.uCallbackMessage = self.callback
        self.data.hIcon = self.icon
        self.data.hBalloonIcon = self.icon
        self.data.szTip = "PostureFlow"
        self.registered = False
        QGuiApplication.instance().installNativeEventFilter(self)

    def show(self, title, body):
        # An Explorer restart removes tray registrations. Re-register on demand.
        self.data.szInfoTitle = title
        self.data.szInfo = body
        self.data.dwInfoFlags = 0x04 | 0x10 | 0x20 | 0x80  # USER, NOSOUND, LARGE_ICON, RESPECT_QUIET_TIME
        self.data.uFlags = 0x10  # NIF_INFO
        if self.registered and self.notify(1, ctypes.byref(self.data)):
            return True
        self.data.uFlags = 0x01 | 0x02 | 0x04  # MESSAGE, ICON, TIP
        self.registered = bool(self.notify(0, ctypes.byref(self.data)))
        self.data.uFlags = 0x10
        return self.registered and bool(self.notify(1, ctypes.byref(self.data)))

    def nativeEventFilter(self, event_type, address):
        if bytes(event_type) == b"windows_generic_MSG":
            msg = w.MSG.from_address(int(address))
            if (msg.message == self.callback and msg.hWnd == self.data.hWnd
                    and msg.wParam == self.data.uID and msg.lParam == 0x405):  # NIN_BALLOONUSERCLICK
                QTimer.singleShot(0, self.restore)
        return False, 0

    def restore(self):
        if self.window.windowStates() & Qt.WindowMinimized:
            self.window.setWindowStates(self.window.windowStates() & ~Qt.WindowMinimized)
        self.window.raise_()
        self.window.requestActivate()

    def dismiss(self):
        if self.registered:
            self.notify(2, ctypes.byref(self.data))  # NIM_DELETE
            self.registered = False

    def close(self):
        self.dismiss()
        QGuiApplication.instance().removeNativeEventFilter(self)
        ctypes.windll.user32.DestroyIcon(w.HICON(self.icon))
