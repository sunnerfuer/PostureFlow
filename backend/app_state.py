from __future__ import annotations

from datetime import date, datetime, timezone
import time

from . import session_repository as sessions
from . import analytics_repository as analytics
from PySide6.QtCore import QObject, Property, Signal, Slot, QTimer

POSTURES = {
    "unknown": ("Поза не определена", "Расположитесь так, чтобы камера видела лицо и плечи."),
    "unavailable": ("Модель недоступна", "Проверьте файл models/posture_rf_raw.joblib и перезапустите приложение."),
    "acceptable": ("Допустимая осанка", "Расслабьте плечи и сохраняйте удобное положение."),
    "forward": ("Наклон вперёд", "Слегка отведите корпус назад и расслабьте шею."),
    "left_lean": ("Наклон влево", "Мягко верните корпус из левого наклона к центру."),
    "right_lean": ("Наклон вправо", "Мягко верните корпус из правого наклона к центру."),
}


class AppState(QObject):
    """UI-facing state boundary.

    Real MediaPipe / ML code can later push posture classes, confidence,
    correction events and calibration results into this object without any
    visual component importing or knowing about the model implementation.
    """

    currentPageChanged = Signal()
    postureChanged = Signal()
    monitoringChanged = Signal()
    cameraStartRequested = Signal()
    cameraResumeRequested = Signal()
    sessionChanged = Signal()
    cameraMirrorChanged = Signal()
    skeletonChanged = Signal()
    recentEventsChanged = Signal()
    selectedSessionChanged = Signal()
    historySessionsChanged = Signal()
    dashboardChanged = Signal()
    sessionFinalized = Signal()
    sessionDeleted = Signal()
    historyErrorChanged = Signal()
    settingsCategoryChanged = Signal()
    calibrationChanged = Signal()

    def __init__(self) -> None:
        super().__init__()
        self._current_page = "dashboard"
        self._posture_key = "unknown"
        self._confidence = -1
        # The original UI was initialized with a fictional active session.
        # A real session starts only after the user presses Start.
        self._monitoring_state = "not_started"  # not_started | active | paused
        self._camera_ready = False
        self._elapsed_seconds = 0
        self._good_minutes = 0
        self._correction_count = 0
        self._session_id = None
        self._started_at_local = None
        self._started_monotonic = None
        self._pause_started_monotonic = None
        self._total_paused = 0.0
        self._last_checkpoint_second = -1
        self._current_user_id = None  # None marks a local guest session.
        sessions.prepare_storage()
        self._camera_mirrored = True
        self._skeleton_visible = True
        self._settings_category = "camera"
        self._selected_session = {}
        self._history_sessions = []
        self._history_error = ""
        self._dashboard_date = date.today()
        self._dashboard_summary = analytics.empty_dashboard(self._dashboard_date)
        self.refreshHistory()

        self._dashboard_timer = QTimer(self)
        self._dashboard_timer.setInterval(60000)
        self._dashboard_timer.timeout.connect(self._check_dashboard_date)
        self._dashboard_timer.start()
        self._calibration_active = False
        self._calibration_step = 1
        self._calibration_countdown = 3
        self._calibration_progress = 0.0
        self._calibrated = True
        self._last_calibration = "10 сентября 2026"

        self._session_timer = QTimer(self)
        self._session_timer.setInterval(1000)
        self._session_timer.timeout.connect(self._tick_session)


        self._calibration_timer = QTimer(self)
        self._calibration_timer.setInterval(1000)
        self._calibration_timer.timeout.connect(self._tick_calibration)

    # ---------- current local history owner ----------
    @Slot(str)
    def setCurrentUserId(self, user_id: str):
        new_user_id = (user_id or "").strip() or None
        if self._current_user_id == new_user_id:
            return

        # Never carry an active session into a different account.
        if self._session_id is not None:
            self.shutdown()
            if self._session_id is not None:
                # The database will recover its last checkpoint on next launch.
                # In this rare error case, never keep an old user's session active.
                print("[SQLite] Сеанс не удалось завершить при смене аккаунта")
                self._session_id = None
                self._monitoring_state = "not_started"
                self._camera_ready = False
                self._started_monotonic = None
                self._pause_started_monotonic = None
                self._started_at_local = None
                self._session_timer.stop()
                self._elapsed_seconds = 0
                self.monitoringChanged.emit()
                self.sessionChanged.emit()

        self._current_user_id = new_user_id
        self._selected_session = {}
        self.selectedSessionChanged.emit()
        self.refreshHistory()

        if self._current_page in ("historyDetail", "live"):
            self.navigate("dashboard")

    # ---------- navigation ----------
    @Property(str, notify=currentPageChanged)
    def currentPage(self):
        return self._current_page

    @Slot(str)
    def navigate(self, page: str):
        if page == self._current_page:
            return
        self._current_page = page
        if page == "history":
            self.refreshHistory()
        elif page in ("dashboard", "statistics"):
            self.refreshDashboard()
        self.currentPageChanged.emit()

    # ---------- posture / monitoring ----------
    @Property(str, notify=postureChanged)
    def postureKey(self):
        return self._posture_key

    @Property(str, notify=postureChanged)
    def postureLabel(self):
        return POSTURES[self._posture_key][0]

    @Property(str, notify=postureChanged)
    def postureMessage(self):
        return POSTURES[self._posture_key][1]

    @Property(str, notify=postureChanged)
    def postureTip(self):
        return self.postureMessage

    @Property(int, notify=postureChanged)
    def confidence(self):
        return self._confidence

    @Slot(str, float)
    def applyBackendPosture(self, key: str, confidence: float):
        if key not in POSTURES:
            return
        if not self.monitoringActive:
            key = "unknown"
        percentage = -1 if key in ("unknown", "unavailable") else max(0, min(100, round(confidence)))
        if (key, percentage) != (self._posture_key, self._confidence):
            self._posture_key, self._confidence = key, percentage
            self.postureChanged.emit()

    @Slot(str)
    def applyBackendMonitoringState(self, state: str):
        # Keep backend-initiated changes consistent with database transitions.
        if state == "active":
            if self._monitoring_state == "paused":
                self.resumeMonitoring()
            elif self._monitoring_state == "not_started":
                self.startMonitoring()
        elif state == "paused":
            self.pauseMonitoring()
        elif state == "not_started":
            self.endMonitoring()

    @Slot(bool, str)
    def applyBackendCalibration(self, ok: bool, display_date: str):
        self._calibrated = bool(ok)
        if ok and display_date:
            self._last_calibration = display_date
        self.calibrationChanged.emit()

    @Property(str, notify=monitoringChanged)
    def monitoringState(self):
        return self._monitoring_state

    @Property(bool, notify=monitoringChanged)
    def monitoringActive(self):
        return self._monitoring_state == "active"

    @Property(str, notify=sessionChanged)
    def sessionStartedAtText(self):
        if self._started_at_local is None:
            return "Сеанс не начат"
        return "Начат в " + self._started_at_local.strftime("%H:%M")

    def _timing_values(self):
        if self._started_monotonic is None:
            return 0, 0
        now = time.monotonic()
        duration = max(0.0, now - self._started_monotonic)
        paused = self._total_paused
        if self._pause_started_monotonic is not None:
            paused += now - self._pause_started_monotonic
        # Duration is total wall time, paused is a subset of duration.
        return int(duration), min(int(duration), int(paused))

    def _update_elapsed(self):
        duration, paused = self._timing_values()
        # Keep the UI and reminders on the same active clock. Subtract the
        # fractional pause before rounding; independently rounded totals can
        # otherwise alternate by one second while the session is paused.
        until = self._pause_started_monotonic if self._pause_started_monotonic is not None else time.monotonic()
        value = (max(0, int(until - self._started_monotonic - self._total_paused))
                 if self._started_monotonic is not None else 0)
        if value != self._elapsed_seconds:
            self._elapsed_seconds = value
            self.sessionChanged.emit()
        return duration, paused

    def _report_storage_error(self, exc):
        print("[SQLite] Не удалось сохранить сеанс:", type(exc).__name__, str(exc))

    @Slot(bool)
    def setCameraReady(self, ready: bool):
        ready = bool(ready)
        if ready == self._camera_ready:
            return
        self._camera_ready = ready
        # An unexpected camera stop must not count as monitoring time.
        if not ready and self._monitoring_state == "active":
            self.pauseMonitoring()

    @Slot()
    def startMonitoring(self):
        if self._monitoring_state != "not_started":
            return
        if not self._camera_ready:
            self.cameraStartRequested.emit()
            return
        try:
            session_id, _ = sessions.create_session(self._current_user_id)
        except Exception as exc:
            self._report_storage_error(exc)
            return
        self._session_id = session_id
        self._started_at_local = datetime.now()
        self._started_monotonic = time.monotonic()
        self._pause_started_monotonic = None
        self._total_paused = 0.0
        self._last_checkpoint_second = -1
        self._elapsed_seconds = 0
        self._good_minutes = 0
        self._correction_count = 0
        self._monitoring_state = "active"
        self._session_timer.start()
        self.monitoringChanged.emit()
        self.sessionChanged.emit()

    @Slot()
    def pauseMonitoring(self):
        if self._monitoring_state != "active" or not self._session_id:
            return
        try:
            duration, paused = self._update_elapsed()
            sessions.update_progress(self._session_id, duration, paused)
            sessions.pause_session(self._session_id)
        except Exception as exc:
            self._report_storage_error(exc)
            return
        self._pause_started_monotonic = time.monotonic()
        self._monitoring_state = "paused"
        self._camera_ready = False
        self.monitoringChanged.emit()

    @Slot()
    def resumeMonitoring(self):
        if self._monitoring_state != "paused" or not self._session_id:
            return
        if not self._camera_ready:
            self.cameraResumeRequested.emit()
            return
        now = time.monotonic()
        paused_after = self._total_paused + (
            now - self._pause_started_monotonic
        )
        duration = int(now - self._started_monotonic)
        try:
            sessions.resume_session(
                self._session_id, duration, min(duration, int(paused_after))
            )
        except Exception as exc:
            self._report_storage_error(exc)
            return
        self._total_paused = paused_after
        self._pause_started_monotonic = None
        self._monitoring_state = "active"
        self._update_elapsed()
        self.monitoringChanged.emit()

    def _stop_session(self, status):
        if self._monitoring_state == "not_started" or not self._session_id:
            return
        duration, paused = self._update_elapsed()
        try:
            sessions.finish_session(self._session_id, duration, paused, status)
        except Exception as exc:
            self._report_storage_error(exc)
            return
        self._monitoring_state = "not_started"
        self._camera_ready = False
        self._session_id = None
        self._started_monotonic = None
        self._pause_started_monotonic = None
        self._started_at_local = None
        self._session_timer.stop()
        self._elapsed_seconds = 0
        self.monitoringChanged.emit()
        self.sessionChanged.emit()
        self.refreshHistory()
        self.sessionFinalized.emit()

    @Slot()
    def endMonitoring(self):
        self._stop_session("completed")

    @Slot()
    def shutdown(self):
        # Called when the window closes. Unexpected crashes are recovered
        # as interrupted during the next application startup.
        self._stop_session("interrupted")

    @Property(int, notify=sessionChanged)
    def activeSeconds(self):
        return self._elapsed_seconds

    @Property(str, notify=sessionChanged)
    def elapsedText(self):
        h = self._elapsed_seconds // 3600
        m = (self._elapsed_seconds % 3600) // 60
        s = self._elapsed_seconds % 60
        return f"{h:02d}:{m:02d}:{s:02d}"

    @Property(int, notify=sessionChanged)
    def goodMinutes(self):
        return self._good_minutes

    @Property(int, notify=sessionChanged)
    def correctionCount(self):
        return self._correction_count

    def _tick_session(self):
        if self._monitoring_state not in ("active", "paused"):
            return
        duration, paused = self._update_elapsed()
        # Checkpoint the active or paused session approximately every 5 s,
        # limiting data loss if the application closes unexpectedly.
        if duration // 5 != self._last_checkpoint_second // 5:
            try:
                sessions.update_progress(self._session_id, duration, paused)
                self._last_checkpoint_second = duration
            except Exception as exc:
                self._report_storage_error(exc)

    @Property(bool, notify=cameraMirrorChanged)
    def cameraMirrored(self):
        return self._camera_mirrored

    @cameraMirrored.setter
    def cameraMirrored(self, value):
        if self._camera_mirrored != value:
            self._camera_mirrored = value
            self.cameraMirrorChanged.emit()

    @Property(bool, notify=skeletonChanged)
    def skeletonVisible(self):
        return self._skeleton_visible

    @Slot(bool)
    def setSkeletonVisible(self, value: bool):
        if value != self._skeleton_visible:
            self._skeleton_visible = value
            self.skeletonChanged.emit()

    # ---------- real dashboard analytics ----------
    @Property("QVariantMap", notify=dashboardChanged)
    def dashboardSummary(self):
        return self._dashboard_summary

    @Slot()
    def refreshDashboard(self):
        self._dashboard_date = date.today()
        try:
            self._dashboard_summary = analytics.dashboard_summary(
                self._current_user_id, self._dashboard_date
            )
        except Exception as exc:
            print("[SQLite] Не удалось загрузить главную:", type(exc).__name__, str(exc))
            self._dashboard_summary = analytics.empty_dashboard(self._dashboard_date)
        self.dashboardChanged.emit()

    def _check_dashboard_date(self):
        if self._dashboard_date != date.today():
            self.refreshDashboard()

    # ---------- real statistics (same SQLite snapshot as dashboard) ----------
    @Property("QVariantMap", notify=dashboardChanged)
    def statisticsSummary(self):
        return self._dashboard_summary["statistics"]

    @Property("QVariantList", notify=recentEventsChanged)
    def recentEvents(self):
        return []

    @Property("QVariantList", notify=historySessionsChanged)
    def historySessions(self):
        return self._history_sessions

    @Property(str, notify=historyErrorChanged)
    def historyError(self):
        return self._history_error

    # ---------- real SQLite history ----------
    @Slot()
    def refreshHistory(self):
        try:
            records = sessions.list_sessions(user_id=self._current_user_id)
            error = ""
        except Exception as exc:
            self._report_storage_error(exc)
            records = []
            error = "Не удалось загрузить историю из SQLite"
        self._history_sessions = records
        self._history_error = error
        self.historySessionsChanged.emit()
        self.historyErrorChanged.emit()
        self.refreshDashboard()

    @Property("QVariantMap", notify=selectedSessionChanged)
    def selectedSession(self):
        return self._selected_session

    @Slot(int)
    def openSession(self, index: int):
        if not 0 <= index < len(self._history_sessions):
            return
        session_id = self._history_sessions[index]["id"]
        try:
            record = sessions.get_session_detail(session_id, user_id=self._current_user_id)
        except Exception as exc:
            self._report_storage_error(exc)
            return
        if record is None:
            self.refreshHistory()
            return
        self._selected_session = record
        self.selectedSessionChanged.emit()
        self.navigate("historyDetail")

    @Slot(str, result=str)
    def deleteSession(self, session_id: str):
        if not session_id or self._selected_session.get("id") != session_id:
            return "Сеанс больше не выбран"
        try:
            deleted = sessions.delete_session(session_id, user_id=self._current_user_id)
        except Exception as exc:
            self._report_storage_error(exc)
            return "Не удалось удалить сеанс. Попробуйте ещё раз"
        if not deleted:
            return "Сеанс недоступен для удаления"
        self._selected_session = {}
        self.selectedSessionChanged.emit()
        self.refreshHistory()
        self.sessionDeleted.emit()
        return ""

    @Slot()
    def backToHistory(self):
        self.navigate("history")

    # ---------- settings ----------
    @Property(str, notify=settingsCategoryChanged)
    def settingsCategory(self):
        return self._settings_category

    @Slot(str)
    def setSettingsCategory(self, category: str):
        if category in ("camera", "notifications", "detection", "appearance", "profile"):
            self._settings_category = category
            self._calibration_active = False
            self.settingsCategoryChanged.emit()
            self.calibrationChanged.emit()

    # ---------- calibration ----------
    @Property(bool, notify=calibrationChanged)
    def calibrationActive(self):
        return self._calibration_active

    @Property(int, notify=calibrationChanged)
    def calibrationStep(self):
        return self._calibration_step

    @Property(int, notify=calibrationChanged)
    def calibrationCountdown(self):
        return self._calibration_countdown

    @Property(float, notify=calibrationChanged)
    def calibrationProgress(self):
        return self._calibration_progress

    @Property(bool, notify=calibrationChanged)
    def calibrated(self):
        return self._calibrated

    @Property(str, notify=calibrationChanged)
    def lastCalibration(self):
        return self._last_calibration

    @Slot()
    def startCalibration(self):
        self._settings_category = "detection"
        self._calibration_active = True
        self._calibration_step = 1
        self._calibration_countdown = 3
        self._calibration_progress = 0.0
        self.settingsCategoryChanged.emit()
        self.calibrationChanged.emit()

    @Slot()
    def nextCalibration(self):
        if not self._calibration_active:
            return
        if self._calibration_step == 1:
            self._calibration_step = 2
        elif self._calibration_step == 2:
            self._calibration_step = 3
            self._calibration_countdown = 3
            self._calibration_progress = 0.0
            self._calibration_timer.start()
        self.calibrationChanged.emit()

    @Slot()
    def previousCalibration(self):
        if self._calibration_step > 1 and self._calibration_step < 4:
            self._calibration_timer.stop()
            self._calibration_step -= 1
            self._calibration_countdown = 3
            self._calibration_progress = 0.0
            self.calibrationChanged.emit()

    @Slot()
    def cancelCalibration(self):
        self._calibration_timer.stop()
        self._calibration_active = False
        self._calibration_step = 1
        self.calibrationChanged.emit()

    @Slot()
    def finishCalibration(self):
        self._calibration_active = False
        self._calibration_step = 1
        self._settings_category = "detection"
        self.settingsCategoryChanged.emit()
        self.calibrationChanged.emit()

    @Slot()
    def finishCalibrationAndMonitor(self):
        self.finishCalibration()
        self.navigate("live")
        # Wait until the Live Monitoring Loader has created WebcamPreview.
        QTimer.singleShot(0, self.startMonitoring)

    def _tick_calibration(self):
        if self._calibration_step != 3:
            self._calibration_timer.stop()
            return
        self._calibration_countdown -= 1
        self._calibration_progress = min(1.0, (3 - self._calibration_countdown) / 3.0)
        if self._calibration_countdown <= 0:
            self._calibration_timer.stop()
            self._calibration_step = 4
            self._calibration_countdown = 0
            self._calibration_progress = 1.0
            self._calibrated = True
            self._last_calibration = "10 сентября 2026"
        self.calibrationChanged.emit()
