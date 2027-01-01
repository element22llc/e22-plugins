#!/usr/bin/env python3
"""Rewrite ``policy/eol.yml`` from endoflife.date, for the products ``policy/versions.yml`` lists.

``scan-version-pins.sh`` reads the file offline to warn before a pinned version reaches its end
of life. ``version-policy-refresh.yml`` runs this weekly, after the floors, and opens a reviewed
PR when a date moved. A failed lookup raises: "no change" and "could not ask" must not look alike.

    python3 scripts/refresh_eol_dates.py
"""

from __future__ import annotations

import json
import re
import subprocess
from collections.abc import Callable
from pathlib import Path

PLUGIN = Path("plugins/steer")
FLOORS = PLUGIN / "policy/versions.yml"
TARGETS = (PLUGIN / "policy/eol.yml", PLUGIN / "templates/scaffold/policy/eol.yml")
FEEDS = {"postgres": "postgresql", "mongo": "mongodb", "node": "nodejs"}
HEADER = """\
# Upstream end-of-life dates, from endoflife.date. scan-version-pins.sh reads them offline to warn
# before a pinned version ages out. Generated in the steer plugin: sync replaces it, never edit it.
# A major beside its minors ("7" beside "7.0") is for a major-only tag; the newest major has none,
# because its next minor moves the date.

schema: 1

products:
"""

Cycle = dict[str, object]


def fetch(slug: str) -> list[Cycle]:
    # curl, not urllib: on a network with dead IPv6, urllib waits out every address in turn.
    url = f"https://endoflife.date/api/{slug}.json"
    return json.loads(subprocess.check_output(["curl", "-fsS", "--max-time", "15", url]))


def _key(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def dates(cycles: list[Cycle], floor: str) -> dict[str, str]:
    """Each dated cycle from the floor up, and the last date of each major with no more minors."""
    eol = {str(c["cycle"]): str(c["eol"]) for c in cycles}
    eol = {
        c: d for c, d in eol.items() if re.fullmatch(r"\d+(\.\d+)?", c) and _key(c) >= _key(floor)
    }
    dated = {c: d for c, d in eol.items() if re.fullmatch(r"\d{4}-\d{2}-\d{2}", d)}
    majors = sorted({_key(c)[0] for c in eol if "." in c})
    for major in majors[:-1]:
        minors = [c for c in eol if c.startswith(f"{major}.")]
        if all(c in dated for c in minors):
            dated[str(major)] = max(dated[c] for c in minors)
    return dict(sorted(dated.items(), key=lambda item: _key(item[0])))


def render(fetch: Callable[[str], list[Cycle]] = fetch) -> str:
    floors = re.findall(
        r'^  (\w+):\n    minimum_supported: "([\d.]+)"$', FLOORS.read_text("utf-8"), re.MULTILINE
    )
    out = HEADER
    for product, floor in floors:
        if found := dates(fetch(FEEDS.get(product, product)), floor):
            out += f"  {product}:\n"
            out += "".join(f'    "{cycle}": "{day}"\n' for cycle, day in found.items())
    return out


if __name__ == "__main__":
    text = render()
    for target in TARGETS:
        target.write_text(text, encoding="utf-8")
