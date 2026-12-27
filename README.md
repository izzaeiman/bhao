# Bhao: what is a home in Islamabad worth, and why?

Describe a home and watch it get built. A crane lowers the roof, the windows open and the water tank
lands, and at each step the price moves by exactly what that step is worth to the model.

*Bhao* is Urdu for the going rate. Made by [Izza Eiman](https://github.com/izzaeiman).

<img src="docs/demo.gif" width="300" alt="A house is built by a crane while its price climbs to 4.07 crore">

![Six screens: choosing a home, building it, the price, similar homes and accuracy, a flat, and a farm house](docs/screens.png)

## Results

Tested on 2,564 listings from 3 to 18 July 2019, all newer than anything the model learned from:

| Model | Average error | Middle error | R² |
|---|---|---|---|
| Local rate per marla (baseline) | 86 lakh | 16.5% | 0.29 |
| Linear regression | 73 lakh | 17.3% | 0.81 |
| Random forest | 67 lakh | 14.5% | 0.83 |
| **XGBoost, used in the app** | **65 lakh** | **14.5%** | **0.86** |

The baseline is what people do by hand: take the usual price per marla for that area and type of
home, then multiply by the size. XGBoost's average error is **24% lower**. The average is large
because a few homes cost tens of crores. The middle error says more about an ordinary home.

- **Reposts were removed.** About 30% of the listings were copies. Left in, the same home would be
  in both training and test data, and the score would look better than it is.
- **A stricter check.** Without the test homes that share an area, type, size and price with a
  training home, the error is 70 lakh against 98 lakh for the baseline.
- **The likely range** was set to hold 80% of homes. In the test it held 76%.

## How a price is explained

XGBoost can split a prediction into one effect per input (SHAP values). The model works with the
logarithm of the price, so those effects multiply. The API turns them into rupees that add up from
a typical Islamabad home to the estimate, and a test checks that they always do. The app plays them
back in order as the building sequence.

```mermaid
flowchart LR
  A[Zameen.com listings] --> B[Clean, split areas, remove reposts]
  B --> C[Train XGBoost]
  C --> D[FastAPI]
  E[Flutter app] -- home --> D
  D -- price, reasons, similar homes --> E
  E --> F[3D building sequence]
```

The 3D scene is drawn with Flutter's own canvas, with no game engine. The Margalla Hills stand
closer for northern sectors, bedrooms add windows and storeys, and you can drag to look around.

**Stack:** Python, XGBoost, pandas, FastAPI, Flutter, Docker.

## Run it

You need [Python 3.12+](https://www.python.org/downloads/) and
[Flutter](https://docs.flutter.dev/get-started/install).

```bash
python start.py          # the API and the app as a website, at http://localhost:8000
python start.py phone    # the API and the app on a connected phone or emulator
```

For a phone, connect it to the same Wi-Fi as the computer. Without Flutter, `python start.py` runs
the API alone, with a page for trying it at http://localhost:8000/docs.

**Test it**

```bash
pip install -r api/requirements-dev.txt
pytest                             # the API and the explanations
cd app && flutter test             # the app
```

**Train it again** with `python ml/train.py`. To start from the raw file, download "Zameen Property
Data" from the source below and run `python ml/prepare.py <file>` first.

**Put it online.** On [Render](https://render.com), choose **New > Blueprint** and pick this
repository. To build an Android app that uses that server:

```bash
cd app && flutter build apk --dart-define=API_URL=https://your-address.onrender.com
```

Run `python start.py phone` once before that, because it creates the Android project.

## Limits

- The listings are from August 2018 to July 2019. Prices have changed a lot since then, so the app
  dates every estimate.
- These are asking prices, not what homes sold for.
- The model does not know a home's age, condition, exact street or view.
- Some areas have few flats or farm houses. The app says so when that makes a price a rough guess.

## Data and credits

Listings: [Property Data for Pakistan](https://opendata.com.pk/dataset/property-data-for-pakistan)
by Huzefa Khan, on Open Data Pakistan, CC BY. The [changes made](data/README.md) are listed with the
data. Font: Readex Pro, SIL Open Font License. Code: [MIT](LICENSE).
