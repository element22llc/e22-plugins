"""Which branch the shipped release.yml publishes from.

The publish step's ``run`` script is extracted from the template and executed against a
stub ``gh``, so the test exercises the shipped text.
"""

from __future__ import annotations

import os
import subprocess
from pathlib import Path

import pytest
import yaml
from conftest import REPO_ROOT

WORKFLOWS = REPO_ROOT / "plugins/steer/templates/github/workflows"

_GH = """#!/bin/sh
printf '%s\\n' "$*" >>"$CALLS"
[ "$1 $2" != "release view" ]
"""


def _publishes(tmp_path: Path, gate: str | None, default: str, pushed: str) -> bool:
    steps = yaml.safe_load((WORKFLOWS / "release.yml").read_text(encoding="utf-8"))["jobs"][
        "release"
    ]["steps"]
    step = next(s for s in steps if s.get("id") == "publish")
    assert step["env"]["DEFAULT_BRANCH"] == "${{ github.event.repository.default_branch }}"

    (tmp_path / "bin").mkdir()
    (tmp_path / "bin/gh").write_text(_GH, encoding="utf-8")
    (tmp_path / "bin/gh").chmod(0o755)
    (tmp_path / ".changes").mkdir()
    (tmp_path / ".changes/v1.2.0.md").write_text("## v1.2.0\n\n- an entry\n", encoding="utf-8")
    if gate is not None:
        (tmp_path / "policy").mkdir()
        (tmp_path / "policy/delivery.yml").write_text(f"production_gate: {gate}\n", "utf-8")
    calls = tmp_path / "calls"
    calls.touch()
    env = {
        **os.environ,
        "PATH": f"{tmp_path / 'bin'}:{os.environ['PATH']}",
        "CALLS": str(calls),
        "GITHUB_OUTPUT": str(tmp_path / "output"),
        "BRANCH": pushed,
        "DEFAULT_BRANCH": default,
        "SHA": "a" * 40,
    }
    subprocess.run(["bash", "-e", "-c", step["run"]], cwd=tmp_path, env=env, check=True)
    return "release create v1.2.0 " in calls.read_text(encoding="utf-8")


@pytest.mark.parametrize(
    ("gate", "default", "pushed", "published"),
    [
        (None, "main", "prod", True),
        ("prod-branch-pr", "main", "main", False),
        ("prod-branch-pr  # the reviewed PR", "main", "prod", True),
        ("prod-branch-pr  # the reviewed PR", "main", "main", False),
        ("none", "main", "main", True),
        ("none", "trunk", "trunk", True),
        ("none", "trunk", "main", False),
        ("manual", "master", "master", True),
    ],
)
def test_publishes_from_the_branch_production_runs_from(tmp_path, gate, default, pushed, published):
    assert _publishes(tmp_path, gate, default, pushed) is published


@pytest.mark.parametrize("path", sorted(WORKFLOWS.glob("*.yml")), ids=lambda p: p.name)
def test_only_a_push_trigger_names_main(path):
    workflow = yaml.safe_load(path.read_text(encoding="utf-8"))
    triggers = workflow.pop(True)  # YAML 1.1 reads the key `on` as a boolean
    if isinstance(triggers, dict) and triggers.get("push"):
        triggers["push"].pop("branches", None)
    body = yaml.safe_dump([workflow, triggers])
    code = [line for line in body.splitlines() if not line.lstrip().startswith("#")]
    hits = [line for line in code if "branch=main" in line or "'main'" in line or "- main" in line]
    assert not hits, "use github.event.repository.default_branch: " + "; ".join(hits)
