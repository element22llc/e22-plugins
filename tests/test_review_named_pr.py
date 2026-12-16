"""`/steer:work review #N` reads a PR the human named, whatever its CI state.

Triage sent every draft, red or conflicting PR to `Blocked`, so an explicit
request for one PR came back as a blocker report (#1155).
"""

from __future__ import annotations

from conftest import REPO_ROOT

REVIEW = REPO_ROOT / "plugins" / "steer" / "skills" / "work" / "modes" / "review.md"


def _section(start: str, end: str) -> str:
    text = REVIEW.read_text(encoding="utf-8")
    return " ".join(text.split(start, 1)[1].split(end, 1)[0].split())


def test_triage_splits_on_who_chose_the_pr():
    step2 = _section("## Step 2", "## Step 3")
    named, searched = step2.split("**The human named it**", 1)[1].split("**The search found it", 1)
    assert "it is reviewed" in named
    assert "goes on to Step 3" in named
    assert "unattended or a `drive` cycle" in searched
    assert "straight to the `Blocked` bucket" in searched


def test_a_named_blocked_pr_has_a_bucket():
    rows = {
        line.split("**")[1]: line
        for line in REVIEW.read_text(encoding="utf-8").splitlines()
        if line.startswith("| **")
    }
    assert "a blocking fact on a PR the human named" in rows["Look"]
    assert "on a PR the human did not name" in rows["Blocked"]
    assert "CI green" in rows["Ready"]
