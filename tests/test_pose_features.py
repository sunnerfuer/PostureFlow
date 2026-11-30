import unittest
from itertools import product
from types import SimpleNamespace

import numpy as np
from PySide6.QtCore import QSize, Qt
from PySide6.QtMultimedia import QtVideo, QVideoFrame, QVideoFrameFormat

from backend.pose_features import create_features
from backend.pose_pipeline import preview_flips, training_image


class FeatureTests(unittest.TestCase):
    def setUp(self):
        def points():
            return [SimpleNamespace(x=0., y=0., z=0., visibility=1.) for _ in range(33)]
        self.lm, self.world = points(), points()
        self.lm[11].x, self.lm[11].y = .8, .6
        self.lm[12].x, self.lm[12].y = .4, .3
        self.lm[0].x, self.lm[0].y = .5, .25
        self.lm[7].x, self.lm[8].x = .3, .4
        self.world[11].z, self.world[12].z, self.world[0].z = .2, -.1, -.3

    def test_values_order_and_signed_angle(self):
        actual = create_features(self.lm, self.world)
        np.testing.assert_allclose(actual, [-.2, -.4, 36.869897645844, .2, -.3, -.35])
        self.lm[0].z = 50
        self.assertEqual(actual, create_features(self.lm, self.world))
        self.lm[12].y = .9
        self.assertAlmostEqual(create_features(self.lm, self.world).shoulder_tilt_deg, -actual.shoulder_tilt_deg)

    def test_missing_sets(self):
        for a, b in [(None, self.world), (self.lm, None), ([], []), (self.lm, self.world[:-1])]:
            self.assertIsNone(create_features(a, b))

    def test_unreliable_required_points(self):
        for points, indices in [(self.lm, (0, 7, 8, 11, 12)), (self.world, (0, 11, 12))]:
            for i in indices:
                for v in (None, .49, float("nan"), float("inf")):
                    points[i].visibility = v
                    self.assertIsNone(create_features(self.lm, self.world))
                points[i].visibility = .5
                self.assertIsNotNone(create_features(self.lm, self.world))

    def test_degenerate_width(self):
        self.lm[12].y = self.lm[11].y
        for offset in (0, 1e-9):
            self.lm[12].x = self.lm[11].x + offset
            self.assertIsNone(create_features(self.lm, self.world))

    def test_nonfinite_coordinates(self):
        for p in (self.lm[8], self.world[12]):
            for axis in ("x", "y", "z"):
                old = getattr(p, axis)
                for bad in (float("nan"), float("inf"), -float("inf")):
                    setattr(p, axis, bad)
                    self.assertIsNone(create_features(self.lm, self.world))
                setattr(p, axis, old)


class OrientationTests(unittest.TestCase):
    def frame(self, angle, surface_mirror, frame_mirror, surface_angle):
        fmt = QVideoFrameFormat(QSize(4, 3), QVideoFrameFormat.PixelFormat.Format_RGBA8888)
        fmt.setRotation(QtVideo.Rotation(surface_angle))
        fmt.setMirrored(surface_mirror)
        f = QVideoFrame(fmt)
        self.assertTrue(f.map(QVideoFrame.MapMode.WriteOnly))
        for y, x in product(range(3), range(4)):
            offset = y * f.bytesPerLine(0) + 4 * x
            f.bits(0)[offset:offset + 4] = bytes([40*x, 50*y, 5, 255])
        f.unmap()
        f.setRotation(QtVideo.Rotation(angle))
        f.setMirrored(frame_mirror)
        return f

    def test_mirror_flags_only_affect_display(self):
        from PySide6.QtGui import QTransform
        for angle, surface_angle in product((0, 90, 180, 270), repeat=2):
            expected = training_image(self.frame(angle, False, False, surface_angle))
            for surface_mirror, frame_mirror in product((False, True), repeat=2):
                f = self.frame(angle, surface_mirror, frame_mirror, surface_angle)
                actual = training_image(f)
                self.assertEqual(actual, expected)
                old_display = f.toImage().transformed(QTransform().rotate(angle))
                if frame_mirror:
                    old_display = old_display.flipped(Qt.Horizontal)
                fx, fy = preview_flips(f)
                if fx:
                    actual = actual.flipped(Qt.Horizontal)
                if fy:
                    actual = actual.flipped(Qt.Vertical)
                self.assertEqual(actual, old_display)
