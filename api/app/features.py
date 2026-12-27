"""One description of a home, shared by training and the API so the two can never drift apart."""

import math

import numpy as np

TYPES = ["House", "Flat", "Farm house"]
OTHER = "Other areas"

NAMES = ["area", "latitude", "longitude", "type", "marla", "bedrooms", "bathrooms"]
KINDS = ["c", "q", "q", "c", "q", "q", "q"]  # c = category, q = number

# Several inputs answer one question. Their effects are added up and shown as one reason.
REASONS = {
    "area": "location",
    "latitude": "location",
    "longitude": "location",
    "type": "type",
    "marla": "size",
    "bedrooms": "bedrooms",
    "bathrooms": "bathrooms",
}


def row(areas: dict, area: str, kind: str, marla: float, bedrooms, bathrooms) -> list[float]:
    """areas maps a name to {"code", "latitude", "longitude"}. Missing numbers become NaN."""
    place = areas.get(area) or areas[OTHER]
    blank = math.nan
    return [
        place["code"],
        place["latitude"],
        place["longitude"],
        TYPES.index(kind),
        marla,
        blank if bedrooms is None else bedrooms,
        blank if bathrooms is None else bathrooms,
    ]


def matrix(rows: list[list[float]], labels=None):
    import xgboost as xgb

    return xgb.DMatrix(
        np.asarray(rows, dtype=np.float32),
        label=labels,
        feature_names=NAMES,
        feature_types=KINDS,
        enable_categorical=True,
    )
