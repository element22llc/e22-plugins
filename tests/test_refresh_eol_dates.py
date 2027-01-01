"""Which end-of-life dates ``scripts/refresh_eol_dates.py`` keeps, from a stubbed feed."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import refresh_eol_dates as eol  # noqa: E402


def _cycles(**dates: object) -> list[eol.Cycle]:
    return [{"cycle": c.removeprefix("v").replace("_", "."), "eol": d} for c, d in dates.items()]


def test_dates_keeps_the_dated_cycles_from_the_floor_up() -> None:
    feed = _cycles(
        v26="2029-04-30", v24="2028-04-30", v22="2027-04-30", v20="2026-04-30", v28=False
    )
    assert eol.dates(feed, "22") == {"22": "2027-04-30", "24": "2028-04-30", "26": "2029-04-30"}


def test_dates_orders_minors_by_number() -> None:
    feed = _cycles(v3_9="2025-10-31", v3_10="2026-10-01", v3_11="2027-10-31")
    assert list(eol.dates(feed, "3.9")) == ["3.9", "3.10", "3.11"]


def test_dates_gives_a_closed_major_the_last_date_of_its_minors() -> None:
    feed = _cycles(v7_0="2027-08-31", v7_3="2024-10-02", v8_0="2029-10-31")
    assert eol.dates(feed, "7")["7"] == "2027-08-31"


@pytest.mark.parametrize("newest", ["2027-03-31", False])
def test_dates_gives_the_newest_major_no_date_of_its_own(newest: object) -> None:
    assert "13" not in eol.dates(_cycles(v12_3="2029-06-12", v13_1=newest), "12")


def test_dates_gives_a_major_with_an_undated_minor_no_date_of_its_own() -> None:
    feed = _cycles(v8_0="2026-12-01", v8_2=False, v9_0="2031-01-01")
    assert eol.dates(feed, "8") == {"8.0": "2026-12-01", "9.0": "2031-01-01"}


def test_dates_ignores_a_cycle_that_is_no_version() -> None:
    assert eol.dates(_cycles(v8_0="2029-10-31", lts="2030-01-01"), "8") == {"8.0": "2029-10-31"}


def test_render_asks_for_every_product_with_a_floor(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.chdir(ROOT)
    asked: list[str] = []

    def feed(slug: str) -> list[eol.Cycle]:
        asked.append(slug)
        return _cycles(v99="2099-01-01") if slug == "nodejs" else []

    text = eol.render(feed)
    assert text == eol.HEADER + '  node:\n    "99": "2099-01-01"\n'
    assert asked == [
        "postgresql", "mysql", "mariadb", "mongodb", "redis", "valkey", "nodejs", "python", "nginx"
    ]  # fmt: skip
