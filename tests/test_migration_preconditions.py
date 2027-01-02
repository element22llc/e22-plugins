"""Run shipped MIGRATIONS.md preconditions against fixture repos.

A precondition is the only gate on a migration: one that never fires leaves the
transform unapplied, one that always fires re-applies it every sync. These tests
execute the ledger's own command, so the prose and the test cannot drift.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import check_migrations  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMPLATE_SETTINGS = REPO_ROOT / "plugins/steer/templates/scaffold/claude/settings.json"


def _precondition(what_fragment: str) -> str:
    text = (REPO_ROOT / check_migrations.LEDGER).read_text(encoding="utf-8")
    matches = [e for e in check_migrations.parse_entries(text) if what_fragment in e.what]
    assert len(matches) == 1, f"expected one ledger entry matching {what_fragment!r}"
    field = matches[0].field("Precondition") or ""
    block = re.search(r"```sh\n(.*?)```", field, re.S)
    assert block, "precondition carries no ```sh block"
    return block.group(1)


def _fires(cmd: str, repo: Path) -> bool:
    out = subprocess.run(["sh", "-c", cmd], cwd=repo, capture_output=True, text=True)
    return bool(out.stdout.strip())


def _settings(repo: Path, deny: list[str], allow: list[str] | None = None) -> None:
    (repo / ".claude").mkdir()
    perms = {"deny": deny, "allow": allow or []}
    (repo / ".claude/settings.json").write_text(
        json.dumps({"permissions": perms}, indent=2), encoding="utf-8"
    )


PORT_CLASH = "cure for a port clash works under mise"


@pytest.mark.parametrize(
    ("name", "stale", "template"),
    [
        ("README.md", "Set a distinct `POSTGRES_PORT`", "README.md"),
        (
            "README.md",
            "so give each a distinct base port in its own `.env`.",
            "profiles/workspace/README.md",
        ),
        (".env.example", "# Override only when several products collide on 5432;", "env.example"),
    ],
)
def test_port_clash_precondition(tmp_path, name, stale, template):
    (tmp_path / name).write_text(f"intro\n{stale}\n", encoding="utf-8")
    assert not _fires(_precondition(PORT_CLASH), tmp_path), "no worktree-env.sh: .env still works"
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/worktree-env.sh").write_text("", encoding="utf-8")
    assert _fires(_precondition(PORT_CLASH), tmp_path)
    current = REPO_ROOT / "plugins/steer/templates/scaffold" / template
    (tmp_path / name).write_bytes(current.read_bytes())
    assert not _fires(_precondition(PORT_CLASH), tmp_path)


NO_PRODUCTION = "a repo that deploys nothing declares no `prod` gate"


@pytest.mark.parametrize(
    ("profile", "gate", "prod_branch", "fires"),
    [
        ("library", "prod-branch-pr", False, True),
        ("cli", "prod-branch-pr   # seeded", False, True),
        ("workspace", "prod-branch-pr", False, True),
        ("library", "prod-branch-pr", True, False),
        ("library", "none", False, False),
        ("app", "prod-branch-pr", False, False),
        ("infra", "prod-branch-pr", False, False),
    ],
)
def test_no_production_precondition(tmp_path, profile, gate, prod_branch, fires):
    git = ["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid"]
    subprocess.run([*git, "init", "-q"], cwd=tmp_path, check=True)
    subprocess.run([*git, "commit", "-q", "--allow-empty", "-m", "x"], cwd=tmp_path, check=True)
    if prod_branch:
        subprocess.run(
            [*git, "update-ref", "refs/remotes/origin/prod", "HEAD"], cwd=tmp_path, check=True
        )
    (tmp_path / "CLAUDE.md").write_text(
        f"## Profile\n\n<!-- steer:profile={profile} -->\n", encoding="utf-8"
    )
    (tmp_path / "policy").mkdir()
    (tmp_path / "policy/delivery.yml").write_text(f"production_gate: {gate}\n", encoding="utf-8")
    assert _fires(_precondition(NO_PRODUCTION), tmp_path) is fires


LAST_UPDATED = "`contract.md` drops the template's `Last updated` line"
TEMPLATE_CONTRACT = REPO_ROOT / "plugins/steer/templates/spec/feature-contract.md"


def _contract(repo: Path, feature: str, header: str, body: str = "## Behavior rules\n") -> None:
    d = repo / "spec/features" / feature
    d.mkdir(parents=True)
    text = f"# {feature} - Contract\n\n> Owner: dev team\n{header}> Implements: ./intent.md\n\n"
    (d / "contract.md").write_bytes((text + body).encode())


def _lines(cmd: str, repo: Path) -> list[str]:
    out = subprocess.run(["sh", "-c", cmd], cwd=repo, capture_output=True, text=True)
    return sorted(out.stdout.split())


@pytest.mark.parametrize(
    "header",
    [
        "> Last updated: 2026-03-02\n",
        "> Last updated: YYYY-MM-DD\n",
        "> Last updated: 2026-03-02  \n",
        "> Last updated: 2026-03-02\r\n",
    ],
)
def test_last_updated_precondition_fires_on_the_template_form(tmp_path, header):
    _contract(tmp_path, "refunds", header)
    assert _lines(_precondition(LAST_UPDATED), tmp_path) == ["spec/features/refunds/contract.md:4"]


@pytest.mark.parametrize(
    "header",
    [
        "> Last updated: 2026-03-02 - added partial refunds\n",
        "> Last updated: 2026-03-02 (#123)\n",
        ">  Last updated: 2026-03-02\n",
        "> **Last updated:** 2026-03-02\n",
        "",
    ],
)
def test_last_updated_precondition_leaves_a_customized_line(tmp_path, header):
    _contract(tmp_path, "refunds", header)
    assert _lines(_precondition(LAST_UPDATED), tmp_path) == []


def test_last_updated_precondition_ignores_the_line_below_the_header(tmp_path):
    _contract(tmp_path, "refunds", "", "## Behavior rules\n\n> Last updated: 2026-03-02\n")
    assert _lines(_precondition(LAST_UPDATED), tmp_path) == []


def test_last_updated_precondition_lists_every_stale_contract(tmp_path):
    _contract(tmp_path, "refunds", "> Last updated: 2026-03-02\n")
    _contract(tmp_path, "invoices", "> Last updated: 2026-03-02 - reworked\n")
    _contract(tmp_path, "payouts", "> Last updated: YYYY-MM-DD\n")
    assert _lines(_precondition(LAST_UPDATED), tmp_path) == [
        "spec/features/payouts/contract.md:4",
        "spec/features/refunds/contract.md:4",
    ]


def test_last_updated_action_lists_only_customized_header_lines(tmp_path):
    text = (REPO_ROOT / check_migrations.LEDGER).read_text(encoding="utf-8")
    (entry,) = [e for e in check_migrations.parse_entries(text) if LAST_UPDATED in e.what]
    block = re.search(r"```sh\n(.*?)```", entry.field("Action") or "", re.S)
    assert block, "action carries no ```sh block"
    _contract(tmp_path, "refunds", "> Last updated: 2026-03-02\n")
    _contract(tmp_path, "invoices", "> Last updated: 2026-03-02 - reworked\n")
    _contract(tmp_path, "payouts", "", "## Behavior rules\n\n> Last updated: 2026-03-02 - quoted\n")
    out = subprocess.run(["sh", "-c", block.group(1)], cwd=tmp_path, capture_output=True, text=True)
    assert out.stdout.splitlines() == [
        "spec/features/invoices/contract.md:4: > Last updated: 2026-03-02 - reworked"
    ]


def test_last_updated_precondition_is_silent_on_the_current_template(tmp_path):
    d = tmp_path / "spec/features/refunds"
    d.mkdir(parents=True)
    (d / "contract.md").write_bytes(TEMPLATE_CONTRACT.read_bytes())
    assert _lines(_precondition(LAST_UPDATED), tmp_path) == []


def test_last_updated_precondition_without_features(tmp_path):
    assert _lines(_precondition(LAST_UPDATED), tmp_path) == []


@pytest.mark.skipif(shutil.which("zsh") is None, reason="zsh not installed")
def test_last_updated_precondition_runs_under_zsh(tmp_path):
    _contract(tmp_path, "refunds", "> Last updated: 2026-03-02\n")
    out = subprocess.run(
        ["zsh", "-f", "-c", _precondition(LAST_UPDATED)],
        cwd=tmp_path,
        capture_output=True,
        text=True,
    )
    assert out.stdout.strip() == "spec/features/refunds/contract.md:4"


PROMOTE_ISSUES = "`promote.yml` may read issues"


def test_promote_issues_precondition(tmp_path):
    assert not _fires(_precondition(PROMOTE_ISSUES), tmp_path), "the workflow is opt-in"
    installed = tmp_path / ".github/workflows/promote.yml"
    installed.parent.mkdir(parents=True)
    current = (REPO_ROOT / "plugins/steer/templates/github/workflows/promote.yml").read_text()
    lines = [line for line in current.splitlines() if "STEER_ISSUES_TOKEN" not in line]
    installed.write_text("\n".join(lines), encoding="utf-8")
    assert _fires(_precondition(PROMOTE_ISSUES), tmp_path)
    installed.write_text(current, encoding="utf-8")
    assert not _fires(_precondition(PROMOTE_ISSUES), tmp_path)


WIDE_ENV_DENY = "retires the wide `Bash(git add*.env*)` deny"


@pytest.mark.parametrize(
    ("deny", "expected"),
    [
        (["Bash(git add*.env*)"], True),
        (["Bash(git add*.env)", "Bash(git add*.env*)"], True),
        (["Bash(git add*.env)"], False),
        ([], False),
    ],
)
def test_wide_env_deny_precondition(tmp_path, deny, expected):
    _settings(tmp_path, deny)
    assert _fires(_precondition(WIDE_ENV_DENY), tmp_path) is expected


def test_wide_env_deny_precondition_without_settings(tmp_path):
    assert not _fires(_precondition(WIDE_ENV_DENY), tmp_path)


def test_wide_env_deny_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / ".claude").mkdir()
    (tmp_path / ".claude/settings.json").write_bytes(TEMPLATE_SETTINGS.read_bytes())
    assert not _fires(_precondition(WIDE_ENV_DENY), tmp_path)


WIDE_REMOTE_ALLOW = "retires the over-wide `Bash(git remote:*)` allow"


@pytest.mark.parametrize(
    ("allow", "deny", "expected"),
    [
        (["Bash(git remote:*)"], [], True),
        (["Bash(git remote -v)", "Bash(git remote:*)"], [], True),
        (["Bash(git remote -v)", "Bash(git remote show:*)"], [], False),
        ([], ["Bash(git remote:*)"], False),
    ],
)
def test_wide_remote_allow_precondition(tmp_path, allow, deny, expected):
    _settings(tmp_path, deny, allow)
    assert _fires(_precondition(WIDE_REMOTE_ALLOW), tmp_path) is expected


def test_wide_remote_allow_precondition_without_settings(tmp_path):
    assert not _fires(_precondition(WIDE_REMOTE_ALLOW), tmp_path)


def test_wide_remote_allow_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / ".claude").mkdir()
    (tmp_path / ".claude/settings.json").write_bytes(TEMPLATE_SETTINGS.read_bytes())
    assert not _fires(_precondition(WIDE_REMOTE_ALLOW), tmp_path)


SEMGREP_LOG = "keeps Semgrep's matched source out of the CI log"
TEMPLATE_CI_SECURITY = REPO_ROOT / "plugins/steer/templates/scaffold/scripts/ci-security.sh"


def test_semgrep_log_precondition_fires_on_the_v7_23_script(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(
        "semgrep scan --config p/default --severity ERROR --error --metrics off --quiet\n",
        encoding="utf-8",
    )
    assert _fires(_precondition(SEMGREP_LOG), tmp_path)


def test_semgrep_log_precondition_without_the_script(tmp_path):
    assert not _fires(_precondition(SEMGREP_LOG), tmp_path)


def test_semgrep_log_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_bytes(TEMPLATE_CI_SECURITY.read_bytes())
    assert not _fires(_precondition(SEMGREP_LOG), tmp_path)


LOCKFILE = "shipped workflows use exact tags, locked in `actions.lock`"
LOCKFILE_RERUN = "re-run the lockfile migration a 7.23.0 sync skipped"


def _workflows(repo: Path, names: list[str]) -> None:
    wf = repo / ".github/workflows"
    wf.mkdir(parents=True)
    for name in names:
        (wf / name).write_text("on: push\n", encoding="utf-8")


@pytest.mark.parametrize("entry", [LOCKFILE, LOCKFILE_RERUN])
@pytest.mark.parametrize(
    ("files", "expected"),
    [
        (["ci.yml"], True),
        (["ci.yaml"], True),
        (["ci.yml", "release.yaml"], True),
        (["ci.yml", "actions.lock"], False),
        ([], False),
    ],
)
def test_lockfile_precondition(tmp_path, entry, files, expected):
    _workflows(tmp_path, files)
    assert _fires(_precondition(entry), tmp_path) is expected


@pytest.mark.parametrize("entry", [LOCKFILE, LOCKFILE_RERUN])
def test_lockfile_precondition_without_github_dir(tmp_path, entry):
    assert not _fires(_precondition(entry), tmp_path)


# The agent runs a precondition in the user's shell, and zsh's default nomatch
# aborts a command whose glob matches nothing. CI runners have no zsh, so this
# pins the trap locally only.
@pytest.mark.skipif(shutil.which("zsh") is None, reason="zsh not installed")
@pytest.mark.parametrize("entry", [LOCKFILE, LOCKFILE_RERUN])
def test_lockfile_precondition_fires_under_zsh(tmp_path, entry):
    _workflows(tmp_path, ["ci.yml"])
    out = subprocess.run(
        ["zsh", "-f", "-c", _precondition(entry)], cwd=tmp_path, capture_output=True, text=True
    )
    assert out.stdout.strip() == "stale"


RESTORED_SHA = "keep the tags a 7.23.0 lock run wrote over SHA pins"
SHA = "11bd71901bbe5b1630ceea73d27597364c9af683"


def _lock(workflow: str, refs: list[str], deps: list[str] | None = None) -> str:
    lines = ["version: 'v0.0.3'", "workflows:", f"    '.github/workflows/{workflow}':"]
    lines += [f"        - '{r}'" for r in refs]
    lines.append("dependencies:")
    for d in deps or []:
        lines += [f"    '{d}':", f"        ref: '{d.split('@')[1]}'"]
    return "\n".join(lines) + "\n"


TAG_LOCK = _lock("ci.yml", ["actions/checkout@v4.2.2"], ["actions/checkout@v4.2.2"])


def _sha_repo(repo: Path, line: str, lock: str | None, name: str = "ci.yml") -> None:
    wf = repo / ".github/workflows"
    wf.mkdir(parents=True)
    (wf / name).write_text(f"on: push\njobs:\n  a:\n    steps:\n      {line}\n", encoding="utf-8")
    if lock is not None:
        (wf / "actions.lock").write_text(lock, encoding="utf-8")


@pytest.mark.parametrize(
    ("line", "lock", "expected"),
    [
        (f"- uses: actions/checkout@{SHA} # v4.2.2", TAG_LOCK, True),
        (f"- uses: actions/checkout@{SHA}", TAG_LOCK, True),
        (f'- uses: "actions/checkout@{SHA}"', TAG_LOCK, True),
        (f"- uses: 'actions/checkout@{SHA}'", TAG_LOCK, True),
        (f"- uses: octo-org/tools/lint@{SHA}", TAG_LOCK, True),
        # Listed only as another workflow's or a transitive dependency's key.
        (f"- uses: actions/checkout@{SHA}", _lock("other.yml", [f"actions/checkout@{SHA}"]), True),
        (f"- uses: actions/checkout@{SHA}", _lock("ci.yml", [], [f"actions/checkout@{SHA}"]), True),
        (f"- uses: actions/checkout@{SHA}", _lock("ci.yml", [f"actions/checkout@{SHA}"]), False),
        (f'- uses: "actions/checkout@{SHA}"', _lock("ci.yml", [f"actions/checkout@{SHA}"]), False),
        # gh-actions-lock v0.4.1 keys a kept path action by owner/repo only.
        (f"- uses: octo-org/tools/lint@{SHA}", _lock("ci.yml", [f"octo-org/tools@{SHA}"]), False),
        ("- uses: actions/checkout@v4.2.2", TAG_LOCK, False),
        (f"# - uses: actions/checkout@{SHA}", TAG_LOCK, False),
        (f"- uses: octo-org/shared/.github/workflows/build.yml@{SHA}", TAG_LOCK, False),
        (f"- uses: actions/checkout@{SHA}", None, False),
    ],
)
def test_restored_sha_precondition(tmp_path, line, lock, expected):
    _sha_repo(tmp_path, line, lock)
    assert _fires(_precondition(RESTORED_SHA), tmp_path) is expected


def test_restored_sha_precondition_reads_yaml_workflows(tmp_path):
    _sha_repo(tmp_path, f"- uses: actions/checkout@{SHA}", TAG_LOCK, name="ci.yaml")
    assert _fires(_precondition(RESTORED_SHA), tmp_path)


def test_restored_sha_precondition_without_github_dir(tmp_path):
    assert not _fires(_precondition(RESTORED_SHA), tmp_path)


@pytest.mark.skipif(shutil.which("zsh") is None, reason="zsh not installed")
def test_restored_sha_precondition_fires_under_zsh(tmp_path):
    _sha_repo(tmp_path, f"- uses: actions/checkout@{SHA} # v4.2.2", TAG_LOCK)
    out = subprocess.run(
        ["zsh", "-f", "-c", _precondition(RESTORED_SHA)],
        cwd=tmp_path,
        capture_output=True,
        text=True,
    )
    assert out.stdout.strip() == f"ci.yml: actions/checkout@{SHA}"


YAMLLINT_CONFIG = "runs yamllint when any one config exists"
TEMPLATE_CI_IAC = REPO_ROOT / "plugins/steer/templates/scaffold/scripts/ci-iac.sh"


def test_yamllint_config_precondition_fires_on_the_old_check(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-iac.sh").write_text(
        "\tif ls .yamllint .yamllint.yml .yamllint.yaml >/dev/null 2>&1; then\n", encoding="utf-8"
    )
    assert _fires(_precondition(YAMLLINT_CONFIG), tmp_path)


def test_yamllint_config_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-iac.sh").write_bytes(TEMPLATE_CI_IAC.read_bytes())
    assert not _fires(_precondition(YAMLLINT_CONFIG), tmp_path)


def test_yamllint_config_precondition_without_the_script(tmp_path):
    assert not _fires(_precondition(YAMLLINT_CONFIG), tmp_path)


REVIEW_CHECKS = "checks specification scenarios and duplicated logic"


def test_review_checks_precondition_names_each_missing_paragraph(tmp_path):
    review = tmp_path / "REVIEW.md"
    review.write_text("## Always check\n\nNone yet.\n", encoding="utf-8")
    assert _lines(_precondition(REVIEW_CHECKS), tmp_path) == ["duplicated", "scenarios"]
    review.write_text("## Always check\n\n**Duplicated logic.** Ours.\n", encoding="utf-8")
    assert _lines(_precondition(REVIEW_CHECKS), tmp_path) == ["scenarios"]


def test_review_checks_precondition_is_silent_on_the_current_template(tmp_path):
    template = REPO_ROOT / "plugins/steer/templates/scaffold/REVIEW.md"
    (tmp_path / "REVIEW.md").write_bytes(template.read_bytes())
    assert not _fires(_precondition(REVIEW_CHECKS), tmp_path)


def test_review_checks_precondition_without_the_file(tmp_path):
    assert not _fires(_precondition(REVIEW_CHECKS), tmp_path)


SEMGREP_UVX = "runs Semgrep pinned through `uvx`, not a `pipx:` tool"
TEMPLATE_SCAFFOLD = REPO_ROOT / "plugins/steer/templates/scaffold"


def _out(cmd: str, repo: Path) -> list[str]:
    out = subprocess.run(["sh", "-c", cmd], cwd=repo, capture_output=True, text=True)
    return out.stdout.split()


NO_PDF_TASK = "a release run stays green in a repo with no `docs:pdf` task"


def test_no_pdf_task_precondition(tmp_path):
    cmd = _precondition(NO_PDF_TASK)
    assert not _fires(cmd, tmp_path)
    installed = tmp_path / ".github/workflows/release.yml"
    installed.parent.mkdir(parents=True)
    text = (REPO_ROOT / "plugins/steer/templates/github/workflows/release.yml").read_text("utf-8")
    installed.write_text(text, encoding="utf-8")
    assert not _fires(cmd, tmp_path)
    guard = text[
        text.index("          if ! mise tasks info") : text.index('          STEER_PDF_VERSION="')
    ]
    installed.write_text(text.replace(guard, ""), encoding="utf-8")
    assert _fires(cmd, tmp_path)
    installed.write_text(text[: text.index("  docs-pdf:\n")], encoding="utf-8")
    assert not _fires(cmd, tmp_path)


HOTFIX_CUT = "`ci:changelog` checks a hotfix's cut"
TEMPLATE_CI_CHANGELOG = TEMPLATE_SCAFFOLD / "scripts/ci-changelog.sh"


def _changelog_script(repo: Path, text: str) -> None:
    (repo / "scripts").mkdir(exist_ok=True)
    (repo / "scripts/ci-changelog.sh").write_text(text, encoding="utf-8")


def test_hotfix_cut_precondition_names_each_missing_block(tmp_path):
    current = TEMPLATE_CI_CHANGELOG.read_text(encoding="utf-8")
    old = "printf 'ci:changelog - promotion to prod; fragments were checked on main.\\n'\n"
    _changelog_script(tmp_path, old)
    assert _out(_precondition(HOTFIX_CUT), tmp_path) == ["hotfix", "dependabot"]
    _changelog_script(tmp_path, current.replace("merged Dependabot", ""))
    assert _out(_precondition(HOTFIX_CUT), tmp_path) == ["dependabot"]


def test_hotfix_cut_precondition_is_silent_on_the_current_template(tmp_path):
    _changelog_script(tmp_path, TEMPLATE_CI_CHANGELOG.read_text(encoding="utf-8"))
    assert _out(_precondition(HOTFIX_CUT), tmp_path) == []


def test_hotfix_cut_precondition_without_the_script(tmp_path):
    assert _out(_precondition(HOTFIX_CUT), tmp_path) == []


STEER_TOOLING = "asks no fragment for the tooling steer installs"


def test_steer_tooling_precondition(tmp_path):
    cmd = _precondition(STEER_TOOLING)
    assert not _fires(cmd, tmp_path)
    script = tmp_path / "scripts/ci-changelog.sh"
    script.parent.mkdir()
    template = REPO_ROOT / "plugins/steer/templates/scaffold/scripts/ci-changelog.sh"
    text = template.read_text(encoding="utf-8")
    script.write_text(text, encoding="utf-8")
    assert not _fires(cmd, tmp_path)
    start = text.index("\t# The tooling steer installs")
    script.write_text(text[:start] + text[text.index("\t# Prose ships") :], encoding="utf-8")
    assert _fires(cmd, tmp_path)


UNREAD_DEPENDENCIES = "scans the dependency files Trivy passes over"


def test_unread_dependencies_precondition_fires_on_the_v7_43_script(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(
        "set -- fs --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1\n"
        'set -- "$@" --skip-dirs="${dir}"\ntrivy "$@" .\n',
        encoding="utf-8",
    )
    assert _out(_precondition(UNREAD_DEPENDENCIES), tmp_path) == ["patterns"]


def test_unread_dependencies_precondition_without_the_stage(tmp_path):
    assert _out(_precondition(UNREAD_DEPENDENCIES), tmp_path) == []


def test_unread_dependencies_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_bytes(TEMPLATE_CI_SECURITY.read_bytes())
    assert _out(_precondition(UNREAD_DEPENDENCIES), tmp_path) == []


OWN_DEFAULT_BRANCH = "CI and releases run on the repo's own default branch"
WORKFLOWS = REPO_ROOT / "plugins/steer/templates/github/workflows"


@pytest.mark.parametrize(
    ("default", "named", "script", "expected"),
    [
        ("main", "main", "$DEFAULT_BRANCH", []),
        ("main", "main", "main", ["script"]),
        ("trunk", "main", "$DEFAULT_BRANCH", ["ci.yml", "release.yml"]),
        ("trunk", "trunk", "$DEFAULT_BRANCH", []),
        ("trunk", "main", "main", ["ci.yml", "release.yml", "script"]),
        (None, "main", "$DEFAULT_BRANCH", []),
    ],
)
def test_own_default_branch_precondition(tmp_path, default, named, script, expected):
    subprocess.run(["git", "init", "-q"], cwd=tmp_path, check=True)
    if default:
        ref = f"refs/remotes/origin/{default}"
        subprocess.run(
            ["git", "symbolic-ref", "refs/remotes/origin/HEAD", ref], cwd=tmp_path, check=True
        )
    installed = tmp_path / ".github/workflows"
    installed.mkdir(parents=True)
    for name in ("ci.yml", "release.yml"):
        text = (WORKFLOWS / name).read_text(encoding="utf-8")
        text = text.replace("branches: [main", f"branches: [{named}")
        text = text.replace('release_branch="$DEFAULT_BRANCH"', f"release_branch={script}")
        (installed / name).write_text(text, encoding="utf-8")
    out = subprocess.run(
        ["sh", "-c", _precondition(OWN_DEFAULT_BRANCH)],
        cwd=tmp_path,
        capture_output=True,
        text=True,
    ).stdout.split()
    assert [Path(line).name for line in out] == expected


ANY_BASE = "CI runs on a PR into any branch"
WORKFLOWS = REPO_ROOT / "plugins/steer/templates/github/workflows"


def _ci_repo(repo: Path, ci: str, changelog: str) -> None:
    (repo / ".github/workflows").mkdir(parents=True)
    (repo / ".github/workflows/ci.yml").write_text(ci, encoding="utf-8")
    (repo / "scripts").mkdir()
    (repo / "scripts/ci-changelog.sh").write_text(changelog, encoding="utf-8")


def test_any_base_precondition_fires_on_the_filtered_workflow(tmp_path):
    ci = (
        "on:\n  pull_request:\n    # why\n    branches: [main, prod]\n    types: [opened]\n"
        "  push:\n    branches: [main]\njobs:\n  ci:\n    name: ci\n"
        "  dependabot-auto-merge:\n    if: github.event_name == 'pull_request'\n"
    )
    _ci_repo(tmp_path, ci, 'case "${STEER_CI_BASE_REF:-}" in\nrelease/*)\n\t;;\nesac\n')
    assert _out(_precondition(ANY_BASE), tmp_path) == ["trigger", "auto-merge", "batch"]


@pytest.mark.parametrize("workflow", ["ci.yml", "ci-workspace.yml"])
def test_any_base_precondition_is_silent_on_the_current_templates(tmp_path, workflow):
    _ci_repo(
        tmp_path,
        (WORKFLOWS / workflow).read_text(encoding="utf-8"),
        (TEMPLATE_SCAFFOLD / "scripts/ci-changelog.sh").read_text(encoding="utf-8"),
    )
    assert _out(_precondition(ANY_BASE), tmp_path) == []


def test_any_base_precondition_without_the_files(tmp_path):
    assert _out(_precondition(ANY_BASE), tmp_path) == []


def test_semgrep_uvx_precondition_fires_on_the_v7_24_script_and_tool(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(
        'semgrep scan --config p/default --json --output "${findings}" >/dev/null 2>&1 || rc=$?\n',
        encoding="utf-8",
    )
    (tmp_path / "mise.toml").write_text('[tools]\n"pipx:semgrep" = "latest"\n', encoding="utf-8")
    assert _out(_precondition(SEMGREP_UVX), tmp_path) == ["script", "tools"]


def test_semgrep_uvx_precondition_fires_on_a_hand_pinned_uvx_line(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(
        "uvx --from semgrep==1.185.0 semgrep scan --config p/default --json --output x\n",
        encoding="utf-8",
    )
    assert _out(_precondition(SEMGREP_UVX), tmp_path) == ["script"]


def test_semgrep_uvx_precondition_fires_on_a_version_without_its_date(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(
        "STEER_SEMGREP_VERSION=1.185.0\n"
        'uvx --from "semgrep==${STEER_SEMGREP_VERSION}" semgrep scan --config p/default\n',
        encoding="utf-8",
    )
    assert _out(_precondition(SEMGREP_UVX), tmp_path) == ["script"]


@pytest.mark.parametrize("config", ["mise.toml", "profiles/infra/mise.toml"])
def test_semgrep_uvx_precondition_is_silent_on_the_current_template(tmp_path, config):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_bytes(TEMPLATE_CI_SECURITY.read_bytes())
    (tmp_path / "mise.toml").write_bytes((TEMPLATE_SCAFFOLD / config).read_bytes())
    assert _out(_precondition(SEMGREP_UVX), tmp_path) == []


def test_semgrep_uvx_precondition_ignores_a_commented_tool(tmp_path):
    (tmp_path / "mise.toml").write_text('[tools]\n# "pipx:semgrep" = "latest"\n', encoding="utf-8")
    assert _out(_precondition(SEMGREP_UVX), tmp_path) == []


def test_semgrep_uvx_precondition_without_the_files(tmp_path):
    assert _out(_precondition(SEMGREP_UVX), tmp_path) == []


RELOCK = "lock gitleaks and Trivy for every platform `mise.lock` covers"


def _lock(*tables: str) -> str:
    return "lockfile_version = 1\n\n" + "\n".join(f'{t}\nversion = "1.0.0"\n' for t in tables)


def test_relock_precondition_fires_on_a_tool_missing_a_platform(tmp_path):
    (tmp_path / "mise.lock").write_text(
        _lock(
            '[[tools."aqua:aquasecurity/trivy"]]',
            '[tools."aqua:aquasecurity/trivy"."platforms.linux-x64"]',
            '[tools."aqua:aquasecurity/trivy"."platforms.macos-arm64"]',
            '[[tools."aqua:gitleaks/gitleaks"]]',
        ),
        encoding="utf-8",
    )
    assert _out(_precondition(RELOCK), tmp_path) == ["aqua:gitleaks/gitleaks"]


def test_relock_precondition_is_silent_on_a_ci_locked_tool(tmp_path):
    # A windows-x64 table the tool lacks never fires: the entry keys on CI's platform.
    (tmp_path / "mise.lock").write_text(
        _lock(
            '[[tools."aqua:gitleaks/gitleaks"]]',
            '[tools."aqua:gitleaks/gitleaks"."platforms.linux-x64"]',
            '[[tools."pipx:semgrep"]]',
            '[tools.uv."platforms.windows-x64"]',
            "[[tools.uv]]",
            '[tools.uv."platforms.linux-x64"]',
        ),
        encoding="utf-8",
    )
    assert _out(_precondition(RELOCK), tmp_path) == []


def test_relock_precondition_fires_on_trivy_too(tmp_path):
    (tmp_path / "mise.lock").write_text(
        _lock('[[tools."aqua:aquasecurity/trivy"]]', '[tools.uv."platforms.linux-x64"]'),
        encoding="utf-8",
    )
    assert _out(_precondition(RELOCK), tmp_path) == ["aqua:aquasecurity/trivy"]


def test_relock_precondition_is_silent_on_a_host_only_lock(tmp_path):
    (tmp_path / "mise.lock").write_text(
        _lock('[[tools."aqua:gitleaks/gitleaks"]]', '[tools.uv."platforms.macos-arm64"]'),
        encoding="utf-8",
    )
    assert _out(_precondition(RELOCK), tmp_path) == []


def test_relock_precondition_without_a_lock(tmp_path):
    assert _out(_precondition(RELOCK), tmp_path) == []


ZIZMOR = "fails on a high-severity workflow flaw"
TEMPLATE_CI_HYGIENE = REPO_ROOT / "plugins/steer/templates/scaffold/scripts/ci-hygiene.sh"
TEMPLATE_CLAUDE_YML = REPO_ROOT / "plugins/steer/templates/github/workflows/claude.yml"
TEMPLATE_ZIZMOR_YML = REPO_ROOT / "plugins/steer/templates/github/zizmor.yml"


def _hygiene_repo(repo: Path, hygiene: str, claude: str) -> Path:
    (repo / "scripts").mkdir()
    (repo / "scripts/ci-hygiene.sh").write_text(hygiene, encoding="utf-8")
    (repo / ".github/workflows").mkdir(parents=True)
    (repo / ".github/workflows/claude.yml").write_text(claude, encoding="utf-8")
    return repo


def test_zizmor_precondition_fires_on_the_older_script_and_workflow(tmp_path):
    repo = _hygiene_repo(tmp_path, "actionlint -color\n", "on:\n  issue_comment:\n    types: [x]\n")
    assert _out(_precondition(ZIZMOR), repo) == ["script", "claude"]


@pytest.mark.parametrize(
    "config", [".github/zizmor.yml", ".github/zizmor.yaml", "zizmor.yml", "zizmor.yaml"]
)
def test_zizmor_precondition_on_the_current_script_follows_the_config(tmp_path, config):
    repo = _hygiene_repo(tmp_path, TEMPLATE_CI_HYGIENE.read_text(), TEMPLATE_CLAUDE_YML.read_text())
    assert _out(_precondition(ZIZMOR), repo) == ["config"]
    (repo / config).write_text("rules:\n  artipacked:\n    disable: true\n", encoding="utf-8")
    assert _out(_precondition(ZIZMOR), repo) == ["config"]
    (repo / config).write_bytes(TEMPLATE_ZIZMOR_YML.read_bytes())
    assert _out(_precondition(ZIZMOR), repo) == []


def test_zizmor_precondition_without_the_files(tmp_path):
    assert _out(_precondition(ZIZMOR), tmp_path) == []


DEPENDABOT = "Dependabot groups security updates, and docker covers `apps/*`"
UNGROUPED = "version: 2\nupdates:\n  - package-ecosystem: npm\n    directory: /\n"
DOCKER_AT_ROOT = (
    "version: 2\nupdates:\n  - package-ecosystem: docker\n    directory: /\n"
    "    groups:\n      security:\n        applies-to: security-updates\n"
)


def _dependabot(repo: Path, config: str, apps: tuple[str, ...] = ()) -> None:
    (repo / ".github").mkdir()
    (repo / ".github/dependabot.yml").write_text(config, encoding="utf-8")
    for app in apps:
        (repo / "apps" / app).mkdir(parents=True)
        (repo / "apps" / app / "Dockerfile").write_text("FROM scratch\n", encoding="utf-8")


@pytest.mark.parametrize(
    ("config", "apps", "expected"),
    [
        (UNGROUPED, (), True),
        (DOCKER_AT_ROOT, (), False),
        (DOCKER_AT_ROOT, ("web",), True),
    ],
)
def test_dependabot_precondition(tmp_path, config, apps, expected):
    _dependabot(tmp_path, config, apps)
    assert _fires(_precondition(DEPENDABOT), tmp_path) is expected


def test_dependabot_precondition_ignores_a_dockerfile_directly_under_apps(tmp_path):
    _dependabot(tmp_path, DOCKER_AT_ROOT)
    (tmp_path / "apps").mkdir()
    (tmp_path / "apps/Dockerfile").write_text("FROM scratch\n", encoding="utf-8")
    assert not _fires(_precondition(DEPENDABOT), tmp_path)


def test_dependabot_precondition_without_a_config(tmp_path):
    assert not _fires(_precondition(DEPENDABOT), tmp_path)


def _zsh(cmd: str, repo: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(["zsh", "-f", "-c", cmd], cwd=repo, capture_output=True, text=True)


# Without an apps/*/Dockerfile, `set -- apps/*/Dockerfile` aborted the whole
# precondition under zsh, so it read "already migrated".
@pytest.mark.skipif(shutil.which("zsh") is None, reason="zsh not installed")
def test_dependabot_precondition_fires_under_zsh_without_apps(tmp_path):
    _dependabot(tmp_path, UNGROUPED)
    out = _zsh(_precondition(DEPENDABOT), tmp_path)
    assert (out.stdout.strip(), out.stderr) == ("pending", "")


HISTORY_DIR = "`spec/HISTORY.md` -> `spec/history/`, one immutable file per entry"


def test_history_precondition_reads_source_files(tmp_path):
    brief = tmp_path / "spec/sources/brief"
    (brief / "old").mkdir(parents=True)
    (brief / "source.md").write_text("[HISTORY entry, x]\n", encoding="utf-8")
    (brief / "old/source.md").write_text("[HISTORY entry]\n", encoding="utf-8")
    assert _out(_precondition(HISTORY_DIR), tmp_path) == ["spec/sources/brief/source.md"]


# With no spec/sources/*/source.md, zsh used to skip the whole grep, CLAUDE.md included.
@pytest.mark.skipif(shutil.which("zsh") is None, reason="zsh not installed")
def test_history_precondition_fires_under_zsh_without_sources(tmp_path):
    (tmp_path / "CLAUDE.md").write_text("See `HISTORY.md`.\n", encoding="utf-8")
    out = _zsh(_precondition(HISTORY_DIR), tmp_path)
    assert (out.stdout.split(), out.stderr) == (["CLAUDE.md"], "")


BROAD_GIT_RM_ASK = "allows plain `git rm`, asks only for recursive and forced forms"
GIT_RM_ASKS = [
    "Bash(git rm* -r*)",
    "Bash(git rm* -f*)",
    "Bash(git rm* --f*)",
    "Bash(git rm* --s*)",
    "Bash(git rm* -n*)",
    "Bash(git rm* -q*)",
    "Bash(git rm*{*)",
    "Bash(git rm*$*)",
    "Bash(git rm*\n*)",
    "Bash(git rm*\n*\n*)",
]


@pytest.mark.parametrize(
    ("perms", "expected"),
    [
        ({"ask": ["Bash(git rm:*)"]}, True),
        ({"ask": ["Bash(git rm:*)", *GIT_RM_ASKS], "allow": ["Bash(git rm:*)"]}, True),
        ({"ask": GIT_RM_ASKS, "allow": ["Bash(git rm:*)"]}, False),
        ({"deny": ["Bash(git rm:*)"]}, False),
        ({}, False),
    ],
)
def test_broad_git_rm_ask_precondition(tmp_path, perms, expected):
    (tmp_path / ".claude").mkdir()
    (tmp_path / ".claude/settings.json").write_text(
        json.dumps({"permissions": perms}), encoding="utf-8"
    )
    assert _fires(_precondition(BROAD_GIT_RM_ASK), tmp_path) is expected


def test_broad_git_rm_ask_precondition_without_settings(tmp_path):
    assert not _fires(_precondition(BROAD_GIT_RM_ASK), tmp_path)


def test_broad_git_rm_ask_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / ".claude").mkdir()
    (tmp_path / ".claude/settings.json").write_bytes(TEMPLATE_SETTINGS.read_bytes())
    assert not _fires(_precondition(BROAD_GIT_RM_ASK), tmp_path)


def test_git_rm_migration_names_the_asks_the_template_ships():
    perms = json.loads(TEMPLATE_SETTINGS.read_text(encoding="utf-8"))["permissions"]
    assert set(GIT_RM_ASKS) <= set(perms["ask"])
    assert "Bash(git rm:*)" in perms["allow"]
    text = (REPO_ROOT / check_migrations.LEDGER).read_text(encoding="utf-8")
    (entry,) = [e for e in check_migrations.parse_entries(text) if BROAD_GIT_RM_ASK in e.what]
    what = entry.field("What & why") or ""
    assert all(f"`{json.dumps(a)[1:-1]}`" in what for a in GIT_RM_ASKS)


IAC_GIT_FILES = "formats and lints only git's non-ignored files"
SECURITY_IGNORED = "skips git-ignored dirs in Trivy and counts Semgrep errors"


def test_iac_git_files_precondition_fires_on_the_tree_walks(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-iac.sh").write_text(
        "\t\ttofu fmt -check -recursive -diff\n\t\tuvx yamllint@1.38.0 .\n", encoding="utf-8"
    )
    assert _out(_precondition(IAC_GIT_FILES), tmp_path) == ["tofu", "yamllint"]


def test_iac_git_files_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-iac.sh").write_bytes(TEMPLATE_CI_IAC.read_bytes())
    assert _out(_precondition(IAC_GIT_FILES), tmp_path) == []


def test_iac_git_files_precondition_without_the_script(tmp_path):
    assert _out(_precondition(IAC_GIT_FILES), tmp_path) == []


_V7_24_SECURITY = (
    'trivy "$@" .\nsemgrep scan --config p/default --json --output "${findings}" >/dev/null 2>&1\n'
)


def test_security_ignored_precondition_fires_on_the_v7_28_script(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(
        f"STEER_SEMGREP_VERSION=1.185.0\nSTEER_SEMGREP_EXCLUDE_NEWER=2026-11-16\n{_V7_24_SECURITY}",
        encoding="utf-8",
    )
    assert _out(_precondition(SECURITY_IGNORED), tmp_path) == ["trivy", "semgrep"]


def test_security_ignored_precondition_waits_for_the_semgrep_pins(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_text(_V7_24_SECURITY, encoding="utf-8")
    assert _out(_precondition(SECURITY_IGNORED), tmp_path) == ["trivy"]


def test_security_ignored_precondition_is_silent_on_the_current_template(tmp_path):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "scripts/ci-security.sh").write_bytes(TEMPLATE_CI_SECURITY.read_bytes())
    assert _out(_precondition(SECURITY_IGNORED), tmp_path) == []


def test_security_ignored_precondition_without_the_script(tmp_path):
    assert _out(_precondition(SECURITY_IGNORED), tmp_path) == []


WORKSPACE_CI = "a workspace gets its own `ws:`-prefixed CI"
WORKSPACE_TEMPLATE = REPO_ROOT / "plugins/steer/templates/scaffold/profiles/workspace/mise.toml"
WS_PRE_COMMIT = '[tasks."ws:pre-commit"]\nrun = "true"\n'


def _workspace(repo: Path, files: dict[str, str]) -> None:
    subprocess.run(["git", "init", "-q"], cwd=repo, check=True)
    (repo / "spec").mkdir()
    (repo / "spec/workspace.yml").write_text("", encoding="utf-8")
    for rel, text in files.items():
        path = repo / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")


def test_workspace_ci_precondition_fires_without_the_task(tmp_path):
    _workspace(tmp_path, {"mise.toml": "[tools]\n"})
    assert _out(_precondition(WORKSPACE_CI), tmp_path) == ["stale"]


@pytest.mark.parametrize(
    "files",
    [
        {"mise.toml": WS_PRE_COMMIT},
        {".mise.toml": WS_PRE_COMMIT},
        {".config/mise.toml": WS_PRE_COMMIT},
        {"mise/config.toml": WS_PRE_COMMIT},
        {".mise/tasks/hooks.toml": '["ws:pre-commit"]\nrun = "true"\n'},
        {".mise/tasks/hooks.toml": "['ws:pre-commit']\nrun = 'true'\n"},
        {"mise.toml": '[task_config]\nincludes = ["tasks"]\n', "tasks/ws.toml": WS_PRE_COMMIT},
        {"mise.toml": '[tasks]\n"ws:pre-commit" = "true"\n'},
        {"mise.toml": '[ tasks."ws:pre-commit" ]\nrun = "true"\n'},
        {".mise/tasks/ws/pre-commit": "#!/bin/sh\n"},
        {"mise-tasks/ws/pre-commit.sh": "#!/bin/sh\n"},
        {".mise/tasks/ws/pre-commit/_default": "#!/bin/sh\n"},
        {"mise-tasks/ws/pre-commit/_default.sh": "#!/bin/sh\n"},
        {"mise-tasks/ws/pre-commit.bash": "#!/bin/sh\n"},
        {"mise-tasks/ws/pre-commit.SH": "#!/bin/sh\n"},
        {"mise.toml": '[task_config]\nincludes = ["ci"]\n', "ci/ws/pre-commit": "#!/bin/sh\n"},
        {f"t{chr(0xE2)}ches/ws/pre-commit": "#!/bin/sh\n"},
    ],
)
def test_workspace_ci_precondition_finds_the_task_outside_mise_toml(tmp_path, files):
    _workspace(tmp_path, files)
    assert not _fires(_precondition(WORKSPACE_CI), tmp_path)


@pytest.mark.parametrize(
    "files",
    [
        {".mise/tasks/ws/pre-commit.toml": '["ws:other"]\nrun = "true"\n'},
        {".mise/tasks/ws/pre-commit.md": "#!/bin/sh\n"},
        {".mise/tasks/ws/pre-commit.TOML": "#!/bin/sh\n"},
        {".mise/tasks/ws/pre-commit/_default.yml": "#!/bin/sh\n"},
    ],
)
def test_workspace_ci_precondition_fires_on_a_file_mise_names_otherwise(tmp_path, files):
    _workspace(tmp_path, files)
    assert _out(_precondition(WORKSPACE_CI), tmp_path) == ["stale"]


def test_workspace_ci_precondition_fires_on_a_mention_only(tmp_path):
    _workspace(tmp_path, {"mise.toml": '[tasks.ci]\ndepends = ["ws:pre-commit"] # ws:pre-commit\n'})
    assert _out(_precondition(WORKSPACE_CI), tmp_path) == ["stale"]


@pytest.mark.parametrize(
    "files",
    [
        {".gitignore": "/frontend/\n", "frontend/mise.toml": WS_PRE_COMMIT},
        {".git/info/exclude": "node_modules/\n", "node_modules/pkg/mise.toml": WS_PRE_COMMIT},
    ],
)
def test_workspace_ci_precondition_ignores_files_outside_the_repo(tmp_path, files):
    _workspace(tmp_path, files)
    assert _out(_precondition(WORKSPACE_CI), tmp_path) == ["stale"]


def test_workspace_ci_precondition_ignores_a_nested_checkout(tmp_path):
    _workspace(tmp_path, {})
    member = tmp_path / ".claude/worktrees/feat"
    member.mkdir(parents=True)
    subprocess.run(["git", "init", "-q"], cwd=member, check=True)
    (member / "mise.toml").write_text(WS_PRE_COMMIT, encoding="utf-8")
    assert _out(_precondition(WORKSPACE_CI), tmp_path) == ["stale"]


# git grep refuses --untracked when submodule.recurse is set, unless told not to recurse.
@pytest.mark.parametrize(
    "files", [{"mise.toml": WS_PRE_COMMIT}, {".mise/tasks/ws/pre-commit": "#!/bin/sh\n"}]
)
def test_workspace_ci_precondition_with_submodule_recurse(tmp_path, files):
    _workspace(tmp_path, files)
    subprocess.run(["git", "config", "submodule.recurse", "true"], cwd=tmp_path, check=True)
    assert not _fires(_precondition(WORKSPACE_CI), tmp_path)


def test_workspace_ci_precondition_is_silent_off_a_workspace(tmp_path):
    (tmp_path / "mise.toml").write_text("[tools]\n", encoding="utf-8")
    assert not _fires(_precondition(WORKSPACE_CI), tmp_path)


def test_workspace_ci_precondition_is_silent_on_the_current_template(tmp_path):
    _workspace(tmp_path, {"mise.toml": WORKSPACE_TEMPLATE.read_text(encoding="utf-8")})
    workflows = tmp_path / ".github/workflows"
    workflows.mkdir(parents=True)
    ci = REPO_ROOT / "plugins/steer/templates/github/workflows/ci-workspace.yml"
    (workflows / "ci.yml").write_bytes(ci.read_bytes())
    assert not _fires(_precondition(WORKSPACE_CI), tmp_path)


@pytest.mark.skipif(shutil.which("zsh") is None, reason="zsh not installed")
def test_workspace_ci_precondition_fires_under_zsh_without_task_dirs(tmp_path):
    _workspace(tmp_path, {})
    out = _zsh(_precondition(WORKSPACE_CI), tmp_path)
    assert (out.stdout.strip(), out.stderr) == ("stale", "")


HARDENED = "the shipped workflows are hardened (SHA pins, least privilege)"
POSIX_SHELLS = [
    "sh",
    pytest.param(
        "dash", marks=pytest.mark.skipif(shutil.which("dash") is None, reason="dash not installed")
    ),
]


def _workflow_files(repo: Path, files: dict[str, str]) -> None:
    (repo / ".github/workflows").mkdir(parents=True)
    for name, body in files.items():
        (repo / ".github/workflows" / name).write_text(body, encoding="utf-8")


def _stdout(shell: str, cmd: str, repo: Path) -> list[str]:
    out = subprocess.run([shell, "-c", cmd], cwd=repo, capture_output=True, text=True)
    return out.stdout.splitlines()


# The check named the workflows by brace expansion, which dash - sh on Debian
# and Ubuntu - passes through as one literal path, so it never fired there.
@pytest.mark.parametrize("shell", POSIX_SHELLS)
def test_hardened_precondition_fires_on_a_tag_ref_without_a_lock(tmp_path, shell):
    _workflow_files(tmp_path, {"claude.yml": "    - uses: actions/checkout@v4\n"})
    assert _stdout(shell, _precondition(HARDENED), tmp_path) == [
        ".github/workflows/claude.yml:1:    - uses: actions/checkout@v4"
    ]


@pytest.mark.parametrize("shell", POSIX_SHELLS)
def test_hardened_precondition_fires_on_the_actor_gate(tmp_path, shell):
    _workflow_files(
        tmp_path,
        {
            "actions.lock": "",
            "dependabot-auto-merge.yml": "    if: github.actor == 'dependabot[bot]'\n",
        },
    )
    assert _stdout(shell, _precondition(HARDENED), tmp_path) == [
        "1:    if: github.actor == 'dependabot[bot]'"
    ]


def test_hardened_precondition_is_silent_with_a_lock(tmp_path):
    _workflow_files(tmp_path, {"actions.lock": "", "ci.yml": "    - uses: actions/checkout@v4\n"})
    assert not _fires(_precondition(HARDENED), tmp_path)


def test_hardened_precondition_ignores_a_product_workflow(tmp_path):
    _workflow_files(tmp_path, {"deploy.yml": "    - uses: actions/checkout@v4\n"})
    assert not _fires(_precondition(HARDENED), tmp_path)


def _precondition_code() -> tuple[list[tuple[str, str]], list[tuple[str, str]]]:
    text = (REPO_ROOT / check_migrations.LEDGER).read_text(encoding="utf-8")
    blocks, spans = [], []
    for entry in check_migrations.parse_entries(text):
        field = entry.field("Precondition") or ""
        blocks += [(entry.what, b) for b in re.findall(r"```sh\n(.*?)```", field, re.S)]
        prose = re.sub(r"```.*?```", "", field, flags=re.S)
        spans += [(entry.what, s) for s in re.findall(r"`([^`\n]+)`", prose)]
    return blocks, spans


PRECONDITION_BLOCKS, PRECONDITION_SPANS = _precondition_code()
_QUOTED = re.compile(r"'[^']*'|\"(?:\\.|[^\"\\])*\"")
_BRACE_EXPANSION = re.compile(r"(?<!\$)\{[^{}\s]*,[^{}\s]*\}")


# sync and adopt run every precondition under sh, where {a,b} stays literal text.
@pytest.mark.parametrize(
    ("what", "code"), PRECONDITION_BLOCKS + PRECONDITION_SPANS, ids=lambda v: v[:50]
)
def test_precondition_uses_no_brace_expansion(what, code):
    assert not _BRACE_EXPANSION.search(_QUOTED.sub("''", code))


@pytest.mark.skipif(shutil.which("dash") is None, reason="dash not installed")
@pytest.mark.parametrize(("what", "code"), PRECONDITION_BLOCKS, ids=lambda v: v[:50])
def test_precondition_block_parses_under_dash(what, code):
    out = subprocess.run(["dash", "-n", "-c", code], capture_output=True, text=True)
    assert (out.returncode, out.stderr) == (0, "")


@pytest.mark.parametrize(
    "path", ["plugins/steer/skills/sync/SKILL.md", str(check_migrations.LEDGER)]
)
def test_ledger_walkers_run_preconditions_under_sh(path):
    text = " ".join((REPO_ROOT / path).read_text(encoding="utf-8").split())
    assert "precondition under POSIX `sh`" in text or "precondition runs under POSIX `sh`" in text
    assert "sh <<'EOF'" in text


OPENSPEC_DOCS = "docs build and spec check read `openspec/steer/`"
# file -> (the template it comes from, the line that reads spec/ before this entry)
OPENSPEC_FILES = {
    "zensical.toml": ("scaffold/zensical.toml", 'docs_dir = "spec/app"'),
    "apps/web/Dockerfile": ("docker/Dockerfile.node", "COPY spec/app spec/app"),
    "scripts/ci-spec.sh": ("scaffold/scripts/ci-spec.sh", "if [ -d spec/app ]; then"),
    "scripts/docs-pdf.sh": ("scaffold/scripts/docs-pdf.sh", "for f in spec/app/runbooks/*.md; do"),
    "scripts/ci-changelog.sh": ("scaffold/scripts/ci-changelog.sh", "spec/* | docs/*) return 0"),
    ".github/workflows/ci.yml": ("github/workflows/ci.yml", "| grep -E '^spec/features/.+/'"),
}


def test_openspec_docs_precondition_names_the_files_that_read_spec(tmp_path):
    for name, (_, old_line) in OPENSPEC_FILES.items():
        (tmp_path / name).parent.mkdir(parents=True, exist_ok=True)
        (tmp_path / name).write_text(old_line + "\n", encoding="utf-8")
    assert _out(_precondition(OPENSPEC_DOCS), tmp_path) == []
    (tmp_path / "openspec/steer").mkdir(parents=True)
    assert sorted(_out(_precondition(OPENSPEC_DOCS), tmp_path)) == sorted(OPENSPEC_FILES)


def test_openspec_docs_precondition_on_the_current_templates(tmp_path):
    (tmp_path / "openspec/steer").mkdir(parents=True)
    for name, (source, _) in OPENSPEC_FILES.items():
        (tmp_path / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(REPO_ROOT / "plugins/steer/templates" / source, tmp_path / name)
    # These two name one folder and are adapted at install; the others cover both layouts.
    adapted = {
        "zensical.toml": ('docs_dir = "spec/app"', 'docs_dir = "openspec/steer/app"'),
        "apps/web/Dockerfile": ("spec/app spec/app", "openspec/steer/app openspec/steer/app"),
    }
    assert _out(_precondition(OPENSPEC_DOCS), tmp_path) == list(adapted)
    for name, (old, new) in adapted.items():
        text = (tmp_path / name).read_text(encoding="utf-8")
        (tmp_path / name).write_text(text.replace(old, new), encoding="utf-8")
    assert _out(_precondition(OPENSPEC_DOCS), tmp_path) == []
