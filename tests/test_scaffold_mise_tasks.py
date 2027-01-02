"""Scaffold mise tasks must parse the same under sh and cmd.exe (#671).

mise runs an inline ``run`` through cmd.exe on Windows, so POSIX-only syntax in
one breaks every Windows contributor: ``${VAR:?msg}`` is passed through literally,
a trailing ``\\`` is not a line continuation, and single quotes are not quoting.
Anything that needs those belongs in a script the task invokes.
"""

from __future__ import annotations

import os
import re
import subprocess
import tomllib
from pathlib import Path

import pytest
from conftest import REPO_ROOT

SCAFFOLD = REPO_ROOT / "plugins" / "steer" / "templates" / "scaffold"
_POSIX_ONLY = re.compile(r"\$\{|\$[A-Za-z_]|\\\n|'|\n")


def _runs() -> list[tuple[str, str, str]]:
    out = []
    for path in sorted(SCAFFOLD.rglob("mise.toml")):
        tasks = tomllib.loads(path.read_text(encoding="utf-8")).get("tasks", {})
        for name, task in tasks.items():
            run = task.get("run")
            for line in [run] if isinstance(run, str) else run or []:
                out.append((str(path.relative_to(SCAFFOLD)), name, line.strip()))
    return out


@pytest.mark.parametrize(("path", "task", "run"), _runs())
def test_inline_run_is_cmd_safe(path: str, task: str, run: str) -> None:
    assert not _POSIX_ONLY.search(run), f"{path} [tasks.{task!r}] uses POSIX-only syntax: {run!r}"


def test_changelog_new_delegates_to_its_script() -> None:
    tasks = tomllib.loads((SCAFFOLD / "mise.toml").read_text(encoding="utf-8"))["tasks"]
    assert tasks["changelog:new"]["run"] == "node scripts/changelog-new.mjs"
    assert (SCAFFOLD / "scripts" / "changelog-new.mjs").is_file()


_ROOT_CONFIGS = ["mise.toml", "profiles/infra/mise.toml", "profiles/workspace/mise.toml"]


@pytest.mark.parametrize("path", _ROOT_CONFIGS)
def test_root_config_declares_min_version(path: str) -> None:
    config = tomllib.loads((SCAFFOLD / path).read_text(encoding="utf-8"))
    assert "min_version" in config, (
        f"{path}: no top-level min_version - an old mise fails on [deps] instead"
    )


def _usage_tasks() -> list[tuple[str, str, dict]]:
    out = []
    for path in sorted(SCAFFOLD.rglob("mise.toml")):
        tasks = tomllib.loads(path.read_text(encoding="utf-8")).get("tasks", {})
        out += [
            (str(path.relative_to(SCAFFOLD)), name, t) for name, t in tasks.items() if "usage" in t
        ]
    return out


@pytest.mark.parametrize(("path", "task", "body"), _usage_tasks())
def test_usage_args_reach_run(path: str, task: str, body: dict) -> None:
    """With a ``usage`` spec mise stops appending CLI args to ``run``, so each must appear."""
    run = body["run"] if isinstance(body["run"], str) else " ".join(body["run"])
    for name in re.findall(r'\barg\s+"[<\[]([\w-]+)', body["usage"]):
        assert "{{usage." + name.replace("-", "_") + "}}" in run, (
            f"{path} [tasks.{task!r}] declares arg {name!r} but `run` never references it"
        )


def test_changelog_new_script_reads_usage_flags() -> None:
    script = (SCAFFOLD / "scripts" / "changelog-new.mjs").read_text(encoding="utf-8")
    assert "usage_" in script, (
        "changelog:new declares --kind/--slug/--body; the script must read usage_* too"
    )


def test_ci_coverage_step_skips_deps() -> None:
    ci = (
        REPO_ROOT / "plugins" / "steer" / "templates" / "github" / "workflows" / "ci.yml"
    ).read_text(encoding="utf-8")
    assert "mise run --skip-deps ci:coverage" in ci, (
        "the Test step already ran ci:test; re-running it doubles CI"
    )


def _ci_yml_tasks() -> set[str]:
    ci = (
        REPO_ROOT / "plugins" / "steer" / "templates" / "github" / "workflows" / "ci.yml"
    ).read_text(encoding="utf-8")
    return set(re.findall(r"^\s*run: mise run (?:--skip-deps )?([\w:-]+)\s*$", ci, re.M))


# The workspace profile is excluded on purpose: it is an ancestor config of every
# member, so unprefixed ci:* tasks there would shadow the members' own.
@pytest.mark.parametrize("path", ["mise.toml", "profiles/infra/mise.toml"])
def test_root_config_defines_every_task_ci_yml_runs(path: str) -> None:
    tasks = tomllib.loads((SCAFFOLD / path).read_text(encoding="utf-8")).get("tasks", {})
    missing = sorted(_ci_yml_tasks() - tasks.keys())
    assert not missing, f"{path}: ci.yml runs tasks it does not define: {missing}"


def _ci_script_hints() -> set[str]:
    return {
        task
        for script in (SCAFFOLD / "scripts").glob("ci-*.sh")
        for task in re.findall(r"mise run ([\w:-]+)", script.read_text(encoding="utf-8"))
    }


@pytest.mark.parametrize("path", ["mise.toml", "profiles/infra/mise.toml"])
def test_root_config_defines_every_task_a_ci_script_names(path: str) -> None:
    tasks = tomllib.loads((SCAFFOLD / path).read_text(encoding="utf-8")).get("tasks", {})
    missing = sorted(_ci_script_hints() - tasks.keys())
    assert not missing, f"{path}: a ci-*.sh error tells the user to run undefined {missing}"


def test_ci_test_passes_vitest_flags_without_a_separator() -> None:
    """pnpm forwards a literal `--`; vitest then ignores --coverage and writes no lcov."""
    script = (SCAFFOLD / "scripts" / "ci-test.sh").read_text(encoding="utf-8")
    assert "pnpm run test -- " not in script


@pytest.mark.parametrize("path", _ROOT_CONFIGS)
def test_root_config_installs_the_security_tools_ci_security_runs(path: str) -> None:
    config = tomllib.loads((SCAFFOLD / path).read_text(encoding="utf-8"))
    if "ci:security" not in config.get("tasks", {}):
        pytest.skip(f"{path} runs no ci:security")
    # Semgrep needs no [tools] entry: ci-security.sh runs it pinned through uvx.
    missing = {"aqua:gitleaks/gitleaks", "aqua:aquasecurity/trivy", "uv"} - set(
        config.get("tools", {})
    )
    assert not missing, f"{path} runs ci:security but does not install {sorted(missing)}"


@pytest.mark.parametrize(
    "path", sorted(str(p.relative_to(SCAFFOLD)) for p in SCAFFOLD.rglob("mise.toml"))
)
def test_scaffold_installs_no_pipx_tool(path: str) -> None:
    """A pipx tool can force a mise.lock format upgrade that re-resolves every tool."""
    tools = tomllib.loads((SCAFFOLD / path).read_text(encoding="utf-8")).get("tools", {})
    pipx = sorted(t for t in tools if t.startswith("pipx:"))
    assert not pipx, f"{path} installs {pipx} through pipx; run it pinned through uvx instead"


_WORKFLOWS = REPO_ROOT / "plugins" / "steer" / "templates" / "github" / "workflows"


def test_workspace_config_defines_every_task_its_ci_runs() -> None:
    """The workspace installs ci-workspace.yml as its ci.yml; every task it runs is ws:-named."""
    ci = (_WORKFLOWS / "ci-workspace.yml").read_text(encoding="utf-8")
    runs = set(re.findall(r"^\s*run: mise run ([\w:-]+)\s*$", ci, re.M))
    tasks = tomllib.loads(
        (SCAFFOLD / "profiles/workspace/mise.toml").read_text(encoding="utf-8")
    ).get("tasks", {})
    assert runs, "ci-workspace.yml runs no mise task"
    assert all(t.startswith("ws:") for t in runs), f"unprefixed task in ci-workspace.yml: {runs}"
    missing = sorted(runs - tasks.keys())
    assert not missing, f"ci-workspace.yml runs tasks the workspace does not define: {missing}"


def test_workspace_ci_shares_the_core_setup_and_auto_merge() -> None:
    """Copied, not shared: a fix to core's checkout, mise setup or auto-merge must land in both."""
    import yaml

    def load(name: str) -> dict:
        return yaml.safe_load((_WORKFLOWS / name).read_text(encoding="utf-8"))["jobs"]

    core, ws = load("ci.yml"), load("ci-workspace.yml")
    assert ws["dependabot-auto-merge"] == core["dependabot-auto-merge"]
    assert ws["ci"]["steps"][:2] == core["ci"]["steps"][:2]
    assert ws["ci"]["name"] == "ci", "branch protection requires a check named ci"


def test_docs_pdf_task_is_the_same_in_the_infra_profile() -> None:
    core = tomllib.loads((SCAFFOLD / "mise.toml").read_text(encoding="utf-8"))
    infra = tomllib.loads(
        (SCAFFOLD / "profiles" / "infra" / "mise.toml").read_text(encoding="utf-8")
    )
    assert core["tasks"]["docs:pdf"] == infra["tasks"]["docs:pdf"]
    assert all(v[0].isdigit() for v in core["tasks"]["docs:pdf"]["tools"].values())


@pytest.mark.parametrize("has_task", [True, False])
def test_a_release_attaches_the_pdf_only_where_the_repo_has_the_task(
    tmp_path: Path, has_task: bool
) -> None:
    import yaml

    job = yaml.safe_load((_WORKFLOWS / "release.yml").read_text(encoding="utf-8"))["jobs"]
    step = next(s for s in job["docs-pdf"]["steps"] if "mise run docs:pdf" in s.get("run", ""))
    stubs = {
        "mise": f'echo "mise $*" >>calls\n[ "$1" = run ] && mkdir -p build && '
        f">build/technical-docs.pdf && exit 0\nexit {0 if has_task else 1}\n",
        "gh": 'echo "gh $*" >>calls\n',
    }
    (tmp_path / "bin").mkdir()
    for name, body in stubs.items():
        (tmp_path / "bin" / name).write_text(f"#!/bin/sh\n{body}", encoding="utf-8")
        (tmp_path / "bin" / name).chmod(0o755)
    proc = subprocess.run(
        ["bash", "-e", "-c", step["run"]],
        cwd=tmp_path,
        env={"PATH": f"{tmp_path / 'bin'}:/usr/bin:/bin", "TAG": "v1.2.0"},
        capture_output=True,
        text=True,
    )
    assert proc.returncode == 0, proc.stderr
    calls = (tmp_path / "calls").read_text(encoding="utf-8").splitlines()
    assert calls[0] == "mise tasks info docs:pdf"
    attached = [
        "mise run docs:pdf production",
        "gh release upload v1.2.0 technical-docs-v1.2.0.pdf --clobber",
    ]
    assert calls[1:] == (attached if has_task else [])
    assert ("::notice::" in proc.stdout) is not has_task


@pytest.mark.parametrize("docs", ["spec", "openspec/steer"])
def test_docs_pdf_reads_the_runbooks_and_adrs_where_the_repo_keeps_them(
    docs: str, tmp_path: Path
) -> None:
    repo, stubs = tmp_path / "repo", tmp_path / "bin"
    wanted = [
        f"{docs}/app/runbooks/README.md",
        f"{docs}/app/runbooks/rollback.md",
        f"{docs}/decisions/0001-stack.md",
    ]
    for name in wanted:
        (repo / name).parent.mkdir(parents=True, exist_ok=True)
        (repo / name).write_text("# Page\n", encoding="utf-8")
    stubs.mkdir()
    (stubs / "pandoc").write_text("#!/bin/sh\n", encoding="utf-8")
    (stubs / "pandoc").chmod(0o755)
    env = {**os.environ, "PATH": f"{stubs}{os.pathsep}{os.environ['PATH']}"}
    script = SCAFFOLD / "scripts" / "docs-pdf.sh"
    subprocess.run(["sh", str(script)], cwd=repo, env=env, check=True, capture_output=True)
    text = (repo / "build/docs-pdf/docs.md").read_text(encoding="utf-8")
    assert re.findall(r'source="([^"]+)"', text) == wanted


def test_docs_pdf_rejects_an_unknown_edition(tmp_path: Path) -> None:
    script = SCAFFOLD / "scripts" / "docs-pdf.sh"
    proc = subprocess.run(
        ["sh", str(script), "draft"], cwd=tmp_path, capture_output=True, text=True
    )
    assert proc.returncode == 2
    assert "usage" in proc.stderr
    assert not (tmp_path / "build").exists()
