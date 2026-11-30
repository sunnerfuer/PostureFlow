import os
import sys
from pathlib import Path

from PySide6.QtQuickControls2 import QQuickStyle
from backend.recovery_service import RecoveryService
from backend.auth_service import AuthService
from PySide6.QtCore import QCoreApplication, QEvent, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

from backend.pose_pipeline import PosePipeline
from backend.notification_service import NotificationService
from backend import AppState, BackendBridge


def main() -> int:
    app = QGuiApplication(sys.argv)
    app.setApplicationName("PostureFlow")
    app.setOrganizationName("PostureFlow")

    root = Path(__file__).resolve().parent
    qml_file = root / "qml" / "main.qml"

    state = AppState()
    bridge = BackendBridge(state)
    pose = PosePipeline(root / 'models' / 'pose_landmarker_full.task')
    pose.predictionChanged.connect(bridge.push_posture)
    app.aboutToQuit.connect(pose.close)
    auth_service = AuthService()
    auth_service.userIdChanged.connect(lambda: state.setCurrentUserId(auth_service.userId))
    notifications = NotificationService(state, root / "assets")
    auth_service.userIdChanged.connect(lambda: notifications.set_account(auth_service.userId))
    app.aboutToQuit.connect(notifications.close)
    recovery_service = RecoveryService()
    app.aboutToQuit.connect(recovery_service.shutdown)
    app.aboutToQuit.connect(auth_service.shutdown)
    app.aboutToQuit.connect(state.shutdown)
    state.sessionFinalized.connect(auth_service.requestSync)
    state.sessionDeleted.connect(auth_service.requestSync)
    app._postureflow_bridge = bridge  # keep the future backend adapter alive
    QQuickStyle.setStyle("Basic")
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("appState", state)
    engine.rootContext().setContextProperty("authService", auth_service)
    engine.rootContext().setContextProperty("recoveryService", recovery_service)
    engine.rootContext().setContextProperty("notificationService", notifications)
    engine.rootContext().setContextProperty("posePipeline", pose)
    engine.addImportPath(str(root / "qml"))

    engine.load(QUrl.fromLocalFile(str(qml_file)))

    if not engine.rootObjects():
        return 1
    notifications.attach_window(engine.rootObjects()[0])
    result = app.exec()
    # Destroy the QML camera and its sink while their Python context objects
    # still exist (Python local variables are not destroyed in dependency order).
    engine.deleteLater()
    QCoreApplication.sendPostedEvents(engine, QEvent.Type.DeferredDelete)
    return result


if __name__ == "__main__":
    raise SystemExit(main())
