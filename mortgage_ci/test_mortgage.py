"""Осмысленные тесты калькулятора ипотеки и веб-формы."""

import pytest

from app import app
from mortgage import mortgage


@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as test_client:
        yield test_client


def test_zero_rate():
    payment, total, overpay = mortgage(120_000, 0, 12)
    assert round(payment, 2) == 10_000
    assert total == 120_000
    assert overpay == 0


def test_one_month_with_interest():
    """Контрольный расчёт задания: 100000 / 12% / 1 мес."""
    payment, total, overpay = mortgage(100_000, 12, 1)
    assert payment == 100_000
    assert total == 101_000
    assert overpay == 1_000


def test_annuity_twelve_months():
    payment, total, overpay = mortgage(100_000, 12, 12)
    assert round(payment, 2) == 8884.88
    assert round(total, 2) == 106_618.55
    assert round(overpay, 2) == 6_618.55


def test_invalid_negative_principal():
    with pytest.raises(ValueError, match="invalid input"):
        mortgage(-1, 12, 1)


def test_invalid_zero_months():
    with pytest.raises(ValueError, match="invalid input"):
        mortgage(100_000, 12, 0)


def test_invalid_negative_rate():
    with pytest.raises(ValueError, match="invalid input"):
        mortgage(100_000, -1, 12)


def test_health_endpoint(client):
    response = client.get("/health")
    assert response.status_code == 200
    payload = response.get_json()
    assert payload["status"] == "ok"
    assert "version" in payload


def test_calculator_form_get(client):
    response = client.get("/")
    assert response.status_code == 200
    assert "Калькулятор ипотеки".encode("utf-8") in response.data


def test_calculator_form_post(client):
    response = client.post(
        "/",
        data={"principal": "100000", "rate": "12", "months": "1"},
    )
    assert response.status_code == 200
    body = response.data.decode("utf-8")
    assert "101000.00" in body
    assert "1000.00" in body
