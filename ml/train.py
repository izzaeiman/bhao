"""Train the price model and test it the way it will be used: on newer listings it has never seen.

    python train.py

Writes api/model/model.ubj, api/model/info.json and data/model_comparison.csv.
"""

import json
import math
import sys
from pathlib import Path

import numpy as np
import pandas as pd
import xgboost as xgb
from sklearn.compose import make_column_transformer
from sklearn.ensemble import RandomForestRegressor
from sklearn.impute import SimpleImputer
from sklearn.linear_model import Ridge
from sklearn.model_selection import KFold
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "api"))
from app.features import OTHER, TYPES, matrix, row  # noqa: E402

MIN_LISTINGS = 15  # smaller areas are grouped, or the model would memorise a few homes
CATEGORIES = ["area", "type"]
NUMBERS = ["marla", "bedrooms", "bathrooms"]
SETTINGS = {
    "objective": "reg:squarederror",
    "tree_method": "hist",
    "max_depth": 7,
    "learning_rate": 0.03,
    "subsample": 0.8,
    "colsample_bytree": 0.8,
    "min_child_weight": 5,
    # A bigger plot never lowers the price. This costs a little accuracy and keeps the app sensible.
    "monotone_constraints": "(0,0,0,0,1,0,0)",
    "seed": 42,
}
ROUNDS = 800
COVERAGE = 0.80


def group_small_areas(homes: pd.DataFrame, train: pd.DataFrame) -> pd.Series:
    counts = train["area"].value_counts()
    return homes["area"].where(homes["area"].isin(counts[counts >= MIN_LISTINGS].index), OTHER)


def area_table(train: pd.DataFrame) -> dict:
    """Every area gets one position, because that is all the app knows about a home."""
    places = train.groupby("place")[["latitude", "longitude"]].median()
    return {
        name: {"code": code, "latitude": round(p.latitude, 5), "longitude": round(p.longitude, 5)}
        for code, (name, p) in enumerate(places.iterrows())
    }


def rows(homes: pd.DataFrame, areas: dict) -> list[list[float]]:
    columns = zip(
        homes["place"],
        homes["type"],
        homes["marla"],
        homes["bedrooms"],
        homes["bathrooms"],
        strict=True,
    )
    return [row(areas, *values) for values in columns]


def fit_xgboost(train: pd.DataFrame, areas: dict) -> xgb.Booster:
    # Learning log(price) makes a 20% miss count the same on a cheap flat and an expensive villa.
    return xgb.train(SETTINGS, matrix(rows(train, areas), np.log(train["price"])), ROUNDS)


def predict_xgboost(model: xgb.Booster, homes: pd.DataFrame, areas: dict) -> np.ndarray:
    return np.exp(model.predict(matrix(rows(homes, areas))))


def local_rates(train: pd.DataFrame) -> dict:
    """The simple baseline: the median price per marla for that area and type of home."""
    per_marla = train["price"] / train["marla"]
    by_both = per_marla.groupby([train["place"], train["type"]]).agg(["median", "size"])
    by_both = by_both[by_both["size"] >= 5]["median"]
    by_area = per_marla.groupby(train["place"]).median()
    return {
        area: {kind: float(by_both.get((area, kind), by_area[area])) for kind in TYPES}
        for area in by_area.index
    }


def baseline(homes: pd.DataFrame, rates: dict) -> np.ndarray:
    pairs = zip(homes["place"], homes["type"], homes["marla"], strict=True)
    return np.array([rates[area][kind] * marla for area, kind, marla in pairs])


def scikit_model(model):
    numbers = make_pipeline(SimpleImputer(strategy="median"), StandardScaler())
    encode = make_column_transformer(
        (OneHotEncoder(handle_unknown="ignore"), CATEGORIES), (numbers, [*NUMBERS, "log_marla"])
    )
    return make_pipeline(encode, model)


def scores(name: str, actual: pd.Series, predicted: np.ndarray) -> dict:
    miss = np.abs(actual - predicted)
    spread = ((actual - actual.mean()) ** 2).sum()
    return {
        "model": name,
        "average_error_pkr": round(float(miss.mean())),
        "median_error_pkr": round(float(miss.median())),
        "median_error_percent": round(float((miss / actual).median() * 100), 1),
        "r2": round(float(1 - ((actual - predicted) ** 2).sum() / spread), 3),
    }


def main() -> None:
    homes = pd.read_csv(ROOT / "data" / "islamabad_homes.csv", parse_dates=["listed"])
    homes = homes.sort_values("listed", kind="stable")
    cutoff = homes["listed"].iloc[int(len(homes) * 0.8)]
    train, test = homes[homes["listed"] < cutoff].copy(), homes[homes["listed"] >= cutoff].copy()
    test["place"] = group_small_areas(test, train)
    train["place"] = group_small_areas(train, train)
    for part in (train, test):
        part["log_marla"] = np.log(part["marla"])
    print(f"Train: {len(train):,} homes before {cutoff:%d %b %Y}. Test: {len(test):,} after.")

    areas, rates = area_table(train), local_rates(train)
    results = [
        scores(
            "Same price for every home", test["price"], np.full(len(test), train.price.median())
        ),
        scores("Local rate per marla (baseline)", test["price"], baseline(test, rates)),
    ]
    inputs = [*CATEGORIES, *NUMBERS, "log_marla"]
    for name, model in {
        "Linear regression": Ridge(alpha=1.0),
        "Random forest": RandomForestRegressor(300, min_samples_leaf=2, random_state=42, n_jobs=-1),
    }.items():
        fitted = scikit_model(model).fit(
            train.assign(area=train["place"])[inputs], np.log(train["price"])
        )
        guess = np.exp(fitted.predict(test.assign(area=test["place"])[inputs]))
        results.append(scores(name, test["price"], guess))
    model = fit_xgboost(train, areas)
    guess = predict_xgboost(model, test, areas)
    results.append(scores("XGBoost (used in the app)", test["price"], guess))

    # The likely range comes from errors on homes held out of training, never from the test set.
    errors = []
    for fit_on, check_on in KFold(5, shuffle=True, random_state=0).split(train):
        fold = fit_xgboost(train.iloc[fit_on], areas)
        held_out = train.iloc[check_on]
        errors.append(np.log(held_out["price"] / predict_xgboost(fold, held_out, areas)))
    errors = pd.concat(errors)
    tail = (1 - COVERAGE) / 2
    low, high = np.exp(errors.quantile([tail, 1 - tail]))
    inside = ((test["price"] >= guess * low) & (test["price"] <= guess * high)).mean()

    # A stricter check: skip test homes with the area, type, size and price of a training home.
    key = ["area", "type", "marla", "price"]
    seen = test.set_index(key).index.isin(train.set_index(key).index)
    strict = scores("strict", test["price"][~seen], guess[~seen])
    strict_base = scores("strict", test["price"][~seen], baseline(test, rates)[~seen])

    table = pd.DataFrame(results)
    print(table.to_string(index=False))
    print(f"Range covers {inside:.1%} of test homes (aim: {COVERAGE:.0%})")
    print(
        f"Strict check, {(~seen).sum():,} homes: {strict['average_error_pkr']:,} "
        f"against {strict_base['average_error_pkr']:,}"
    )
    table.to_csv(ROOT / "data" / "model_comparison.csv", index=False)

    # The app gets a model trained on everything. The scores above describe the one tested.
    homes["place"] = group_small_areas(homes, homes)
    areas = area_table(homes)
    final = fit_xgboost(homes, areas)
    folder = ROOT / "api" / "model"
    folder.mkdir(exist_ok=True)
    final.save_model(folder / "model.ubj")

    rates = local_rates(homes)
    limits = {}
    for kind, part in homes.groupby("type"):
        limits[kind] = {
            "marla": [
                max(1, math.floor(part.marla.quantile(0.005))),
                math.ceil(part.marla.quantile(0.995)),
            ],
            "bedrooms": [1, int(part.bedrooms.quantile(0.995))],
            "bathrooms": [1, int(part.bathrooms.quantile(0.995))],
            "typical": {c: float(part[c].median()) for c in NUMBERS},
        }
    for name, place in areas.items():
        part = homes[homes["place"] == name]
        place["listings"] = {k: int((part["type"] == k).sum()) for k in TYPES}
        place["rates"] = {k: round(v) for k, v in rates[name].items()}
    best, simple = results[-1], results[1]
    info = {
        "areas": areas,
        "limits": limits,
        "range": {"low": round(float(low), 4), "high": round(float(high), 4)},
        "test": {
            "homes": len(test),
            "from": f"{cutoff:%Y-%m-%d}",
            "to": f"{homes['listed'].max():%Y-%m-%d}",
            "average_error": best["average_error_pkr"],
            "baseline_error": simple["average_error_pkr"],
            "median_error_percent": best["median_error_percent"],
            "range_coverage": round(float(inside), 3),
            "strict_average_error": strict["average_error_pkr"],
            "strict_baseline_error": strict_base["average_error_pkr"],
        },
        "listings": len(homes),
        "prices_as_of": f"{homes['listed'].max():%Y-%m}",
    }
    (folder / "info.json").write_text(json.dumps(info, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
