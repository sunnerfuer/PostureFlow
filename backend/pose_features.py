"""Frame-local inputs for the trained model, in training feature order."""
from math import isfinite
from typing import NamedTuple

import numpy as np


class PoseFeatures(NamedTuple):
    head_rel_x: float
    head_rel_y: float
    shoulder_tilt_deg: float
    ear_width_relative: float
    shoulder_depth_diff: float
    head_shoulder_depth: float


MIN_VISIBILITY = 0.5
MIN_SHOULDER_WIDTH = 1e-6


def reliable(point):
    return (point is not None and point.visibility is not None and isfinite(point.visibility)
            and point.visibility >= MIN_VISIBILITY
            and all(value is not None and isfinite(value) for value in (point.x, point.y, point.z)))


def create_features(lm, world):
    """Return None when the inputs to the notebook formulas are unreliable."""
    if not lm or not world or len(lm) != 33 or len(world) != 33:
        return None
    if not all(reliable(lm[i]) for i in (0, 7, 8, 11, 12)):
        return None
    if not all(reliable(world[i]) for i in (0, 11, 12)):
        return None

    shoulder_center_x = (lm[11].x + lm[12].x) / 2
    shoulder_center_y = (lm[11].y + lm[12].y) / 2
    dx = lm[12].x - lm[11].x
    dy = lm[12].y - lm[11].y
    width = np.sqrt(dx ** 2 + dy ** 2)
    if width <= MIN_SHOULDER_WIDTH:
        return None
    raw_angle = np.degrees(np.arctan2(dy, dx))
    ear_dx = lm[8].x - lm[7].x
    ear_dy = lm[8].y - lm[7].y
    values = PoseFeatures(
        (lm[0].x - shoulder_center_x) / width,
        (lm[0].y - shoulder_center_y) / width,
        ((raw_angle + 90) % 180) - 90,
        np.sqrt(ear_dx ** 2 + ear_dy ** 2) / width,
        world[12].z - world[11].z,
        world[0].z - (world[11].z + world[12].z) / 2,
    )
    return values if all(map(isfinite, values)) else None
