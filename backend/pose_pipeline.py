"""Local pose tracking from the live Qt video sink. No camera or storage of its own."""
import os
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from time import monotonic_ns

from PySide6.QtCore import QObject, Property, QTimer, Qt, Signal, Slot
from PySide6.QtGui import QImage, QTransform
from PySide6.QtMultimedia import QVideoFrame, QVideoSink

import numpy as np

from .posture_classifier import PostureClassifier
from .pose_features import PoseFeatures, create_features


@dataclass
class PoseFrame:
    landmarks: list
    world_landmarks: list
    features: PoseFeatures | None
    prediction: tuple[str, float]


def preview_flips(frame):
    # The surface mirror precedes frame rotation; a quarter turn moves
    # that reflection to the vertical axis. The final frame mirror is horizontal.
    mirrored = frame.surfaceFormat().isMirrored()
    quarter_turn = (frame.surfaceFormat().rotation().value + frame.rotation().value) % 180 == 90
    return (mirrored and not quarter_turn) ^ frame.mirrored(), mirrored and quarter_turn


def training_image(frame):
    fmt = frame.surfaceFormat()
    image = frame.toImage()
    if image.isNull():
        return image
    # toImage applies surface orientation. Map the source viewport into that
    # image so that cropping selects the same pixels as the live preview.
    surface_flip_axis = Qt.Vertical if fmt.rotation().value in (90, 270) else Qt.Horizontal
    viewport = fmt.viewport()
    if viewport.isValid() and viewport.size() != fmt.frameSize():
        rotation = QTransform().rotate(fmt.rotation().value)
        matrix = QImage.trueMatrix(rotation, frame.width(), frame.height())
        crop = matrix.mapRect(viewport)
        if fmt.isMirrored():
            if surface_flip_axis == Qt.Horizontal:
                crop.moveLeft(image.width() - crop.x() - crop.width())
            else:
                crop.moveTop(image.height() - crop.y() - crop.height())
        image = image.copy(crop)
    # toImage already applied the surface mirror. Undo it AFTER cropping
    # in display coordinates, then retain only the frame's upright rotation.
    if fmt.isMirrored():
        image = image.flipped(surface_flip_axis)
    if frame.rotation().value:
        image = image.transformed(QTransform().rotate(frame.rotation().value))
    return image


def packed_rgb(image):
    image = image.convertToFormat(QImage.Format_RGB888)
    rows = np.frombuffer(image.constBits(), dtype=np.uint8).reshape(image.height(), image.bytesPerLine())
    return rows[:, :image.width() * 3].reshape(image.height(), image.width(), 3).copy()


class PoseTracker:
    """Owned exclusively by the executor thread, including creation and teardown."""
    def __init__(self, path):
        self.path = path
        self.classifier = None
        self.classifier_error = False
        self.model = None
        self.generation = None

    def detect(self, snapshot, timestamp, generation):
        import mediapipe as mp

        if generation != self.generation:
            self.close()
            vision = mp.tasks.vision
            options = vision.PoseLandmarkerOptions(
                base_options=mp.tasks.BaseOptions(model_asset_path=str(self.path)),
                running_mode=vision.RunningMode.VIDEO, num_poses=1)
            self.model = vision.PoseLandmarker.create_from_options(options)
            self.generation = generation
        image = mp.Image(image_format=mp.ImageFormat.SRGB, data=packed_rgb(snapshot))
        result = self.model.detect_for_video(image, timestamp)
        lm = result.pose_landmarks[0] if result.pose_landmarks else []
        world = result.pose_world_landmarks[0] if result.pose_world_landmarks else []
        features = create_features(lm, world)
        prediction = ("unknown", -1.)
        try:
            if self.classifier is None and not self.classifier_error:
                self.classifier = PostureClassifier(self.path.with_name("posture_rf_raw.joblib"))
            if features is not None and self.classifier is not None:
                prediction = self.classifier.predict(features)
        except Exception as exc:
            print("[PostureFlow] Модель осанки недоступна:", exc)
            self.classifier_error = True
            self.classifier = None
        if self.classifier_error:
            prediction = ("unavailable", -1.)
        return PoseFrame(lm, world, features, prediction)

    def close(self):
        if self.model is not None:
            self.model.close()
            self.model = None
        self.generation = None


class PosePipeline(QObject):
    changed = Signal()
    predictionChanged = Signal(str, float)

    def __init__(self, path):
        super().__init__()
        self.tracker = PoseTracker(path)
        self.pool = ThreadPoolExecutor(max_workers=1, thread_name_prefix="pose")
        self.sink = None
        self.generation = 0
        self.previous = QVideoFrame()
        self.future = None
        self.timestamp = 0
        self.features = None  # Python only; valid for the current frame.
        self._diagnostics = os.getenv("POSTUREFLOW_FEATURE_DEBUG") == "1"
        self._last_report = -1000
        self._points = []
        self._status = "Камера выключена"
        self.closed = False
        self.timer = QTimer(self)
        self.timer.setInterval(200)
        self.timer.timeout.connect(self._sample)

    points = Property("QVariantList", lambda self: self._points, notify=changed)
    status = Property(str, lambda self: self._status, notify=changed)

    def _clear(self, status):
        self.features = None
        self.predictionChanged.emit("unknown", -1.)
        self._display([], status)

    def _display(self, points, status):
        if self._points != points or self._status != status:
            self._points, self._status = points, status
            self.changed.emit()

    @Slot(QObject)
    def setSink(self, sink):
        if self.closed or sink is self.sink:
            return
        self.generation += 1
        self.sink = sink if isinstance(sink, QVideoSink) else None
        self.previous = QVideoFrame()
        if self.sink is None:
            self.timer.stop()
            self._clear("Камера выключена")
        else:
            self._clear("Поиск позы…")
            self.timer.start()

    @Slot()
    def _sample(self):
        now = monotonic_ns() // 1_000_000
        if self.future is not None and self.future.done():
            future, self.future = self.future, None
            if self.submitted_generation == self.generation:
                try:
                    result = future.result()
                except Exception as exc:
                    print("[Pose] Ошибка обработки:", exc)
                    self._clear("Распознавание недоступно")
                    self.timer.stop()
                    return
                if now - self.timestamp < 1000:
                    self.features = result.features
                    self.predictionChanged.emit(*result.prediction)
                    if self._diagnostics and self.features and now - self._last_report >= 1000:
                        self._last_report = now
                        print("[PoseFeatures]", " ".join(
                            f"{name}={value:.6f}" for name, value in self.features._asdict().items()))
                    flip_x, flip_y = self.submitted_flips
                    points = [
                        {"x": 1 - p.x if flip_x else p.x, "y": 1 - p.y if flip_y else p.y}
                        if (p.visibility or 0) >= .5 and (p.presence or 0) >= .5
                        and 0 <= p.x <= 1 and 0 <= p.y <= 1 else None
                        for p in result.landmarks
                    ]
                    visible = len(points) == 33 and any(
                        points[a] and points[b] for a, b in
                        ((11, 12), (11, 13), (12, 14), (11, 23), (12, 24))
                    )
                    self._display(points if visible else [], "Поза обнаружена" if visible else "Поза не видна")
                else:
                    self._clear("Ожидание кадра")
        if self.future is not None:
            if now - self.timestamp >= 1000:
                self._clear("Ожидание кадра")
            return
        frame = self.sink.videoFrame()
        if not frame.isValid() or frame == self.previous:
            if not frame.isValid() or now - self.timestamp >= 1000:
                self._clear("Ожидание кадра")
            return
        self.previous = frame
        self.timestamp = max(now, self.timestamp + 1)
        self.submitted_generation = self.generation
        # Read Qt multimedia/GPU buffers on the sink's owning thread. The
        # worker receives an owned CPU image, never a mapped camera buffer.
        self.submitted_flips = preview_flips(frame)
        snapshot = training_image(frame).copy()
        if snapshot.isNull():
            self._clear("Ожидание кадра")
            return
        self.future = self.pool.submit(self.tracker.detect, snapshot, self.timestamp, self.generation)

    @Slot()
    def close(self):
        if not self.closed:
            self.setSink(None)
            self.closed = True
            self.pool.submit(self.tracker.close)
            self.pool.shutdown(wait=True)
