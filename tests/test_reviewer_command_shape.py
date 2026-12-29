"""steer-pr-reviewer keeps its Bash calls off the auto-mode classifier.

Reviewer runs sent almost every Bash call to the classifier: a `cd` prefix, a
`VAR=...;` preamble, the rubric extracted with `sed`, the diff paged with
`sed -n`. The agent body carries the command shape, and `/steer:work review`
hands it files to Read rather than commands to run.
"""

from __future__ import annotations

import os
import re
import subprocess

import pytest
from conftest import REPO_ROOT

PLUGIN = REPO_ROOT / "plugins" / "steer"


def test_reviewer_body_carries_the_command_shape():
    body = (PLUGIN / "agents" / "steer-pr-reviewer.md").read_text()
    for anchor in (
        "## Commands - stay on the allowlist",
        "No `cd` prefix, no `git -C`",
        "no `VAR=...;` preamble",
        "`${SHA}:path`",
        "Read files with Read",
        "never extract the rubric",
    ):
        assert anchor in body, anchor
    assert "`gh api` GETs" not in body


def test_review_mode_hands_the_reviewer_files():
    step3 = (PLUGIN / "skills" / "work" / "modes" / "review.md").read_text()
    step3 = " ".join(step3.split("## Step 3", 1)[1].split("## Step 4", 1)[0].split())
    assert 'gh pr diff "$n" >' in step3
    assert "those two file paths" in step3
    assert "absolute path of [`REVIEW-LOOP.md`]" in step3


def test_both_reviews_read_the_repo_review_md_from_the_default_branch():
    modes = PLUGIN / "skills" / "work" / "modes"
    for name in ("subcommands.md", "review.md"):
        text = " ".join((modes / name).read_text().split())
        assert "origin/<default>:REVIEW.md" in text, name
    rubric = (PLUGIN / "templates" / "reference" / "REVIEW-LOOP.md").read_text()
    assert "git show origin/<default>:REVIEW.md" in rubric


@pytest.mark.parametrize("suffix", ["diff", "full.diff"])
def test_a_diff_download_cut_off_part_way_is_never_read_as_the_whole_pr(tmp_path, suffix):
    """A partial diff that only moves a pin would otherwise print `pins only`."""
    review = (PLUGIN / "skills" / "work" / "modes" / "review.md").read_text()
    loop = re.search(rf"^for n in 12 15; do .*pr-\$n\.{re.escape(suffix)}\".*; done$", review, re.M)
    assert loop, suffix
    gh = tmp_path / "bin" / "gh"
    gh.parent.mkdir()
    gh.write_text(
        "#!/bin/sh\n"
        '[ "$2" = diff ] || { echo body; exit 0; }\n'
        "printf 'diff --git a/uv.lock b/uv.lock\\n--- a/uv.lock\\n+++ b/uv.lock\\n"
        "@@ -1 +1 @@\\n-a\\n+b\\n'\n"
        '[ "$3" != 15 ]\n'
    )
    gh.chmod(0o755)
    env = {**os.environ, "PATH": f"{gh.parent}{os.pathsep}{os.environ['PATH']}"}
    out = subprocess.run(
        ["sh", "-c", loop.group(0).replace("<dir>", str(tmp_path))],
        env=env,
        capture_output=True,
        text=True,
        check=False,
    ).stdout
    assert out == "#15 diff failed\n"

    def pins(n: int) -> str:
        script = PLUGIN / "scripts" / "finish-preflight.sh"
        return subprocess.run(
            ["sh", str(script), "--diff", str(tmp_path / f"pr-{n}.{suffix}"), "pins"],
            cwd=REPO_ROOT,
            capture_output=True,
            text=True,
            check=True,
        ).stdout

    assert pins(12) == "pins\tonly\t\n"
    assert pins(15).startswith("pins\tunchecked\t")
