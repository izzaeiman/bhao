"""Turn the raw Zameen.com file into a small, clean table of Islamabad homes for sale.

    python prepare.py path/to/zameen-property-data.csv

Agent names, agency names and listing links are used or dropped here and never saved.
"""

import sys
from pathlib import Path

import numpy as np
import pandas as pd

OUT = Path(__file__).resolve().parents[1] / "data" / "islamabad_homes.csv"
FACTS = ["area", "type", "marla", "bedrooms", "bathrooms", "price"]
TYPES = {"House": "House", "Flat": "Flat", "Farm House": "Farm house"}

# Zameen files very different places under one name. The listing link says which one it is.
SPLITS = {
    "DHA Defence": [
        ("DHA Valley", r"dha_valley|dha_homes"),
        ("DHA Phase 1", r"phase_?1(?!\d)"),
        ("DHA Phase 2", r"phase_?2(?!\d)"),
    ],
    "Bahria Town": [
        ("Bahria Enclave", r"enclave"),
        ("Bahria Garden City", r"garden_city"),
    ],
    "Gulberg": [
        ("Gulberg Residencia", r"residencia"),
        ("Gulberg Greens", r"greens"),
    ],
}


def split_area(location: str, link: str) -> str:
    for name, pattern in SPLITS.get(location, []):
        if pd.Series([link]).str.contains(pattern).iloc[0]:
            return name
    return location


def main(source: str) -> None:
    raw = pd.read_csv(source, low_memory=False)
    df = raw[(raw["city"] == "Islamabad") & (raw["purpose"] == "For Sale")].copy()
    steps = [("Islamabad homes for sale", len(df))]

    df = df[df["property_type"].isin(TYPES)]
    steps.append(("houses, flats and farm houses", len(df)))

    kanal = df["Area Type"] == "Kanal"
    links = df["page_url"].str.lower()
    homes = pd.DataFrame(
        {
            "listed": pd.to_datetime(df["date_added"], format="%m-%d-%Y"),
            "area": [split_area(a, u) for a, u in zip(df["location"], links, strict=True)],
            "type": df["property_type"].map(TYPES),
            "marla": np.where(kanal, df["Area Size"] * 20, df["Area Size"]).round(1),
            # Zameen stores "not given" as 0.
            "bedrooms": df["bedrooms"].where(df["bedrooms"] > 0),
            "bathrooms": df["baths"].where(df["baths"] > 0),
            "price": df["price"],
            "latitude": df["latitude"],
            "longitude": df["longitude"],
        }
    )

    # Only impossible values go. Unusual but possible homes stay, even though they hurt the score.
    per_marla = homes["price"] / homes["marla"].replace(0, np.nan)
    possible = (
        homes["marla"].between(1, 400)
        & homes["price"].between(500_000, 1_000_000_000)
        & per_marla.between(100_000, 20_000_000)
        & ~(homes["bedrooms"] > 12)
        & homes["latitude"].between(33.4, 33.9)
        & homes["longitude"].between(72.6, 73.5)
    )
    homes = homes[possible]
    steps.append(("with a possible size, price and position", len(homes)))

    # The same home is often posted many times. Keep the first, or it would leak into the test set.
    homes = homes.sort_values("listed", kind="stable").drop_duplicates(FACTS, keep="first")
    steps.append(("after removing reposts", len(homes)))

    OUT.parent.mkdir(exist_ok=True)
    homes.to_csv(OUT, index=False, date_format="%Y-%m-%d")
    for name, count in steps:
        print(f"{count:>7,}  {name}")
    print(f"Saved {OUT.relative_to(OUT.parents[1])}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
