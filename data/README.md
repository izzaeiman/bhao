# Data

`islamabad_homes.csv` has 11,229 homes that were for sale in Islamabad between August 2018 and July
2019.

**Source:** [Property Data for Pakistan](https://opendata.com.pk/dataset/property-data-for-pakistan)
by Huzefa Khan, published by CHISEL at LUMS on Open Data Pakistan under the Creative Commons
Attribution licence. The listings came from Zameen.com.

**Changes made here** (see [`ml/prepare.py`](../ml/prepare.py)):

- Kept Islamabad homes for sale: houses, flats and farm houses.
- Turned every size into marla.
- Split "DHA Defence", "Bahria Town" and "Gulberg" into their phases, using the listing link.
- Removed 4,742 reposts and 89 listings with an impossible size, price or position.
- Left out agent names, agency names and links.

| Column | Meaning |
|---|---|
| `listed` | Date the listing was added |
| `area` | Sector or housing scheme |
| `type` | House, Flat or Farm house |
| `marla` | Size. One marla is 225 square feet on Zameen |
| `bedrooms`, `bathrooms` | Empty when the listing did not say |
| `price` | Asking price in rupees |
| `latitude`, `longitude` | Position given in the listing |
