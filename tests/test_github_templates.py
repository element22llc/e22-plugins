"""Shipped GitHub Markdown templates: one checklist item per line."""

from __future__ import annotations

import re

import pytest
from conftest import REPO_ROOT

GITHUB = REPO_ROOT / "plugins" / "steer" / "templates" / "github"
_CHECKBOX = re.compile(r"- \[[ xX]\] ")


@pytest.mark.parametrize(
    "path", sorted(GITHUB.rglob("*.md")), ids=lambda p: str(p.relative_to(GITHUB))
)
def test_each_checklist_item_sits_on_its_own_line(path):
    fused = [
        f"{n}: {line}"
        for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1)
        if len(_CHECKBOX.findall(line)) > 1
    ]
    assert not fused, f"{path.name} renders two checkboxes as one:\n" + "\n".join(fused)
