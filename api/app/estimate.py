"""Price a home, and say where the price comes from."""

import json
import math
from functools import cached_property
from pathlib import Path

import numpy as np
import pandas as pd
import xgboost as xgb

from .features import NAMES, OTHER, REASONS, TYPES, matrix, row

ROOT = Path(__file__).resolve().parents[2]
ORDER = ["location", "size", "type", "bedrooms", "bathrooms"]
FEW = 10


def plural(count: float, word: str) -> str:
    return f"{count:g} {word}{'' if count == 1 else 's'}"


class Estimator:
    def __init__(self, model_folder: Path = ROOT / "api" / "model"):
        self.info = json.loads((model_folder / "info.json").read_text(encoding="utf-8"))
        self.model = xgb.Booster(model_file=str(model_folder / "model.ubj"))
        self.model.set_param({"nthread": 1})
        self.areas = self.info["areas"]

    @cached_property
    def homes(self) -> pd.DataFrame:
        columns = ["listed", "area", "type", "marla", "bedrooms", "bathrooms", "price"]
        return pd.read_csv(ROOT / "data" / "islamabad_homes.csv", usecols=columns)

    def estimate(self, area: str, kind: str, marla: float, bedrooms: int, bathrooms: int) -> dict:
        data = matrix([row(self.areas, area, kind, marla, bedrooms, bathrooms)])
        # One number per input plus a starting point, in log(price). They add up to the prediction.
        *effects, start = self.model.predict(data, pred_contribs=True)[0].astype(float)
        total = start + sum(effects)
        price, start_price = math.exp(total), math.exp(start)

        # Log effects multiply. To show rupees that add up, share the rupee gap between start and
        # price in proportion to each log effect. When the gap is tiny the limit is the price.
        gap = total - start
        rupees_per_log = (price - start_price) / gap if abs(gap) > 1e-6 else price
        effect = dict.fromkeys(ORDER, 0.0)
        for name, value in zip(NAMES, effects, strict=True):
            effect[REASONS[name]] += value

        labels = {
            "location": area,
            "size": f"{marla:g} marla",
            "type": kind,
            "bedrooms": plural(bedrooms, "bedroom"),
            "bathrooms": plural(bathrooms, "bathroom"),
        }
        spread = self.info["range"]
        return {
            "price": round(price),
            "low": round(price * spread["low"]),
            "high": round(price * spread["high"]),
            "start": round(start_price),
            "reasons": [
                {"key": k, "label": labels[k], "amount": round(effect[k] * rupees_per_log)}
                for k in ORDER
            ],
            "area_rate_price": round(self.areas[area]["rates"][kind] * marla),
            "similar": self.similar(area, kind, marla, bedrooms),
            "note": self.note(area, kind, marla),
            "prices_as_of": self.info["prices_as_of"],
        }

    def similar(self, area: str, kind: str, marla: float, bedrooms: int) -> list[dict]:
        """Real listings closest in size and bedrooms, from the same area and of the same type."""
        homes = self.homes
        same_area = ~homes["area"].isin(self.areas) if area == OTHER else homes["area"] == area
        pool = homes[same_area & (homes["type"] == kind)]
        distance = np.abs(np.log(pool["marla"] / marla)) * 4
        distance += (pool["bedrooms"] - bedrooms).abs().fillna(2) * 0.5
        nearest = pool.loc[distance.sort_values(kind="stable").index[:3]]
        return [
            {
                "marla": h.marla,
                "bedrooms": None if math.isnan(h.bedrooms) else int(h.bedrooms),
                "bathrooms": None if math.isnan(h.bathrooms) else int(h.bathrooms),
                "price": int(h.price),
                "listed": h.listed[:7],
            }
            for h in nearest.itertuples()
        ]

    def note(self, area: str, kind: str, marla: float) -> str | None:
        count = self.areas[area]["listings"][kind]
        plurals = dict(zip(TYPES, ["houses", "flats", "farm houses"], strict=True))
        if count < FEW:
            found = f"only {count}" if count else "no"
            return f"The data has {found} {plurals[kind]} in {area}, so this is a rough guess."
        low, high = self.info["limits"][kind]["marla"]
        if not low <= marla <= high:
            return f"Very few {plurals[kind]} in the data are this size, so this is a rough guess."
        return None
