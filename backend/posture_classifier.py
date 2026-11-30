"""Inference with the bundled, uncalibrated PostureFlow forest."""
from pathlib import Path

import numpy as np

from .pose_features import PoseFeatures


CLASSES = {"acceptable", "forward", "left_lean", "right_lean"}


class PostureClassifier:
    def __init__(self, path: Path):
        import joblib

        package = joblib.load(path)
        self.model = package["model"]
        self.columns = tuple(package["feature_columns"])
        self.classes = tuple(self.model.classes_)
        if (package["calibration_required"] or self.columns != PoseFeatures._fields
                or self.model.n_features_in_ != len(self.columns)
                or tuple(getattr(self.model, "feature_names_in_", self.columns)) != self.columns
                or len(self.classes) != 4 or set(self.classes) != CLASSES
                or set(package["classes"]) != CLASSES):
            raise ValueError("Несовместимые признаки или классы модели")

    def predict(self, features):
        values = [[getattr(features, name) for name in self.columns]]
        if hasattr(self.model, "feature_names_in_"):
            import pandas as pd
            values = pd.DataFrame(values, columns=self.columns)
        probabilities = self.model.predict_proba(values)[0]
        index = int(np.argmax(probabilities))
        return str(self.classes[index]), float(probabilities[index]) * 100
