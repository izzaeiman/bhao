import pytest
from app.main import app
from fastapi.testclient import TestClient

HOME = {"area": "F-8", "type": "House", "marla": 20, "bedrooms": 5, "bathrooms": 5}


@pytest.fixture(scope="module")
def api():
    with TestClient(app) as client:
        yield client


def estimate(api, **changes) -> dict:
    response = api.post("/api/estimate", json=HOME | changes)
    assert response.status_code == 200, response.text
    return response.json()


def test_reasons_add_up_to_the_price(api):
    for area in ("F-8", "Tarnol", "DHA Phase 2", "Other areas"):
        for kind in ("House", "Flat", "Farm house"):
            result = estimate(api, area=area, type=kind)
            total = result["start"] + sum(r["amount"] for r in result["reasons"])
            assert total == pytest.approx(result["price"], abs=5)


def test_price_sits_inside_its_range(api):
    result = estimate(api)
    assert result["low"] < result["price"] < result["high"]


def test_a_bigger_plot_never_costs_less(api):
    prices = [estimate(api, marla=m)["price"] for m in (2, 5, 7, 10, 14, 20, 40, 80)]
    assert prices == sorted(prices)


def test_f8_costs_more_than_tarnol(api):
    assert estimate(api)["price"] > 2 * estimate(api, area="Tarnol")["price"]


def test_similar_homes_come_from_the_same_area(api):
    similar = estimate(api, area="G-13", marla=8)["similar"]
    assert len(similar) == 3
    assert all(6 <= home["marla"] <= 10 and home["price"] > 1_000_000 for home in similar)


def test_thin_data_is_admitted(api):
    assert "rough guess" in estimate(api, type="Farm house")["note"]
    assert estimate(api)["note"] is None


def test_bad_requests_are_refused(api):
    for changes in ({"area": "Mars"}, {"marla": 0}, {"bedrooms": 99}, {"type": "Castle"}):
        assert api.post("/api/estimate", json=HOME | changes).status_code == 422


def test_info_beats_the_baseline_and_has_no_personal_data(api):
    info = api.get("/api/info").json()
    assert info["test"]["average_error"] < info["test"]["baseline_error"]
    assert "agent" not in str(info).lower()
