"""No migration may have work left in a repo that already holds today's scaffold.

An OpenSpec repo carries no version stamp, so `/steer:setup sync` walks the whole
ledger there every time: an old check that matches a current file undoes a newer
entry on each run.
"""

from __future__ import annotations

import glob
import re
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import check_migrations  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
SCAFFOLD = REPO_ROOT / "plugins/steer/templates/scaffold"
INSTALL_ROW = re.compile(r"^\| `([^`]+)` \| `([^`]+)` \|", re.M)
ENTRIES = check_migrations.parse_entries(
    (REPO_ROOT / check_migrations.LEDGER).read_text(encoding="utf-8")
)


def _check(entry) -> str | None:
    block = re.search(r"```sh\n(.*?)```", entry.field("Precondition") or "", re.S)
    return block.group(1) if block else None


# A check that asks GitHub has no answer here: it reads the live repository.
LOCAL = [e for e in ENTRIES if (cmd := _check(e)) and "gh api" not in cmd]


def _before_wildcard(pattern: str) -> str:
    return pattern.split("*")[0].rpartition("/")[0]


def _files(source: str, target: str) -> list[tuple[Path, Path]]:
    """Every file an install row brings, with its path in the product repo."""
    if "*" in source:
        base, into = SCAFFOLD / _before_wildcard(source), Path(_before_wildcard(target))
        found = map(Path, glob.glob(str(SCAFFOLD / source), recursive=True))
    else:
        base, into = SCAFFOLD / source, Path(target)
        found = iter(base.rglob("*") if base.is_dir() else [base])
    return [(f, into / f.relative_to(base)) for f in found if f.is_file()]


@pytest.fixture(scope="module")
def current_repo(tmp_path_factory) -> Path:
    repo = tmp_path_factory.mktemp("current")
    manifest = (SCAFFOLD / "MANIFEST.md").read_text(encoding="utf-8")
    for source, target in INSTALL_ROW.findall(manifest):
        if source.startswith("profiles/"):
            continue
        for src, rel in _files(source, target):
            (repo / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(src, repo / rel)
    for present in ("mise.toml", "policy/branch-protection.yml", ".vscode/mcp.json", ".agents"):
        assert (repo / present).exists(), f"the install map did not bring {present}"
    (repo / ".github/workflows/actions.lock").write_text("", encoding="utf-8")
    subprocess.run(["git", "init", "-q"], cwd=repo, check=True)
    subprocess.run(["git", "add", "-A"], cwd=repo, check=True)
    return repo


@pytest.mark.parametrize("entry", LOCAL, ids=lambda e: re.sub(r"\W+", "-", e.what)[:60])
def test_a_current_repo_owes_no_migration(entry, current_repo):
    run = subprocess.run(
        ["sh", "-c", _check(entry)], cwd=current_repo, capture_output=True, text=True
    )
    assert run.stdout.strip() == ""


def _entry_check(what_fragment: str) -> str:
    (entry,) = [e for e in ENTRIES if what_fragment in e.what]
    cmd = _check(entry)
    assert cmd
    return cmd


@pytest.mark.parametrize(
    ("policy", "fires"),
    [
        ("schema: 5\nallow_auto_merge: true\n", True),
        ("allow_auto_merge: true\n", True),
        ("schema: 8          # v8 brings it back\nallow_auto_merge: true\n", False),
        ("schema: 12\nallow_auto_merge: true\n", False),
        ("schema: 8\nactions_can_approve_pull_requests: true\n", True),
    ],
)
def test_auto_merge_is_stale_only_below_the_schema_that_brings_it_back(policy, fires, tmp_path):
    (tmp_path / "policy").mkdir()
    (tmp_path / "policy/branch-protection.yml").write_text(policy, encoding="utf-8")
    cmd = _entry_check("Dependabot auto-merge moves into `ci.yml`")
    run = subprocess.run(["sh", "-c", cmd], cwd=tmp_path, capture_output=True, text=True)
    assert bool(run.stdout.strip()) is fires


@pytest.mark.parametrize(("profile", "fires"), [("workspace", True), ("app", False)])
def test_ws_task_names_are_owed_by_a_workspace_only(profile, fires, tmp_path):
    marker = f"## Profile\n\n<!-- steer:profile={profile} -->\n"
    (tmp_path / "CLAUDE.md").write_text(marker, encoding="utf-8")
    (tmp_path / "mise.toml").write_text('[tasks."docker:up"]\nrun = "x"\n', encoding="utf-8")
    cmd = _entry_check("tasks namespaced under `ws:`")
    run = subprocess.run(["sh", "-c", cmd], cwd=tmp_path, capture_output=True, text=True)
    assert bool(run.stdout.strip()) is fires
