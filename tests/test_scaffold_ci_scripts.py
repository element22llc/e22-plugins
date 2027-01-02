"""Behavior of the scaffold's ``ci-*.sh`` gates, which run in every consumer repo's CI.

Each test runs the real script under ``sh`` in a throwaway git repo, with every
external tool (pnpm, biome, ruff, docker, uvx, mise, ...) replaced by a stub
that records its argv - so a test asserts what the gate *invokes* and whether a
tool failure fails the gate, without the toolchain installed.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path

import pytest
from conftest import REPO_ROOT

SCRIPTS = REPO_ROOT / "plugins" / "steer" / "templates" / "scaffold" / "scripts"
STUBBED = (
    "pnpm",
    "biome",
    "ruff",
    "uv",
    "docker",
    "uvx",
    "mise",
    "actionlint",
    "zizmor",
    "shellcheck",
    "trivy",
    "semgrep",
    "gitleaks",
    "tofu",
)
_STUB = """#!/bin/sh
name="$(basename "$0")"
printf '%s\\n' "${name} $*" >>"${STUB_LOG}"
if [ "${name}" = uvx ]; then printf 'diff-cover report\\n' >coverage-diff.md; fi
if [ "${name}" = docker ]; then
  while [ $# -gt 0 ]; do [ "$1" = --iidfile ] && printf 'sha256:stub\\n' >"$2"; shift; done
fi
case " ${STUB_FAIL:-} " in *" ${name} "*) exit "${STUB_RC:-3}" ;; esac
"""
_GIT = ("git", "-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false")


@dataclass
class Run:
    code: int
    out: str
    calls: list[str]


class Repo:
    def __init__(self, root: Path) -> None:
        self.root = root
        self.bin = root.parent / "bin"
        self.log = root.parent / "calls.log"
        self.summary = root.parent / "summary.md"
        self.tmp = root.parent / "tmp"
        (root / "scripts").mkdir(parents=True)
        self.tmp.mkdir()
        self.bin.mkdir()
        for name in STUBBED:
            stub = self.bin / name
            stub.write_text(_STUB, encoding="utf-8")
            stub.chmod(0o755)
        self.git("init", "-q", "-b", "main")

    def git(self, *args: str) -> str:
        return subprocess.run(
            [*_GIT, *args], cwd=self.root, check=True, capture_output=True, text=True
        ).stdout.strip()

    def write(self, rel: str, text: str = "", *, track: bool = True) -> None:
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        if track:
            self.git("add", rel)

    def commit(self, msg: str = "c") -> str:
        self.git("commit", "-q", "--allow-empty", "-m", msg)
        return self.git("rev-parse", "HEAD")

    def run(self, script: str, **env: str) -> Run:
        for name in ("ci-lib.sh", script):
            (self.root / "scripts" / name).write_bytes((SCRIPTS / name).read_bytes())
        self.log.write_text("", encoding="utf-8")
        # A clean env, not os.environ: under GitHub Actions the inherited
        # GITHUB_STEP_SUMMARY and event vars would leak into the gate under test.
        base = {
            "PATH": f"{self.bin}{os.pathsep}{os.environ['PATH']}",
            "HOME": str(self.root.parent),
            "GIT_CONFIG_GLOBAL": os.devnull,
            "STUB_LOG": str(self.log),
            "GITHUB_STEP_SUMMARY": str(self.summary),
            "TMPDIR": str(self.tmp),
        }
        proc = subprocess.run(
            ["sh", f"scripts/{script}"],
            cwd=self.root,
            env={**base, **env},
            capture_output=True,
            text=True,
        )
        calls = self.log.read_text(encoding="utf-8").splitlines()
        return Run(proc.returncode, proc.stdout + proc.stderr, calls)


@pytest.fixture
def repo(tmp_path: Path) -> Repo:
    return Repo(tmp_path / "repo")


def test_deps_skips_without_node(repo: Repo) -> None:
    r = repo.run("ci-deps.sh")
    assert (r.code, r.calls) == (0, [])
    assert "::notice::No Node workspace" in r.out


def test_deps_freezes_an_existing_lockfile(repo: Repo) -> None:
    repo.write("package.json", "{}")
    repo.write("pnpm-lock.yaml")
    assert repo.run("ci-deps.sh").calls == ["pnpm install --frozen-lockfile"]


def test_deps_installs_unfrozen_before_the_first_lockfile(repo: Repo) -> None:
    repo.write("pnpm-workspace.yaml")
    assert repo.run("ci-deps.sh").calls == ["pnpm install --no-frozen-lockfile"]


def test_deps_fails_when_install_fails(repo: Repo) -> None:
    repo.write("package.json", "{}")
    assert repo.run("ci-deps.sh", STUB_FAIL="pnpm").code != 0


def test_typecheck_without_a_stack_runs_nothing(repo: Repo) -> None:
    r = repo.run("ci-typecheck.sh")
    assert (r.code, r.calls) == (0, [])
    assert "::notice::No Node or Python stack" in r.out


def test_typecheck_runs_the_workspace_script_and_propagates_failure(repo: Repo) -> None:
    repo.write("package.json", "{}")
    assert repo.run("ci-typecheck.sh").calls == ["pnpm run typecheck"]
    assert repo.run("ci-typecheck.sh", STUB_FAIL="pnpm").code != 0


def test_typecheck_fails_a_python_stack_with_no_checker(repo: Repo) -> None:
    repo.write("pyproject.toml", '[project]\nname = "app"\ndependencies = ["typer>=0.12"]\n')
    r = repo.run("ci-typecheck.sh")
    assert (r.code, r.calls) == (1, [])
    assert "::error::Python project detected but no type checker" in r.out


@pytest.mark.parametrize(
    ("rel", "text", "call"),
    [
        ("pyproject.toml", '[dependency-groups]\ndev = ["mypy>=1.13"]\n', "uv run mypy ."),
        ("pyproject.toml", "[tool.ty.rules]\n", "uv run ty check"),
        ("pyrightconfig.json", "{}", "uv run pyright"),
        ("apps/api/uv.lock", '[[package]]\nname = "ty"\n', "uv run ty check"),
    ],
)
def test_typecheck_runs_the_configured_python_checker(
    repo: Repo, rel: str, text: str, call: str
) -> None:
    repo.write("apps/api/pyproject.toml")
    repo.write(rel, text)
    assert repo.run("ci-typecheck.sh").calls == [call]


_MYPY_DEP = '[dependency-groups]\ndev = ["mypy"]\n'
_MYPY_FILES = '[tool.mypy]\nstrict = true\nfiles = ["src"]\n'


@pytest.mark.parametrize(
    ("configs", "call"),
    [
        ({"pyproject.toml": _MYPY_DEP + _MYPY_FILES}, "uv run mypy"),
        ({"pyproject.toml": _MYPY_DEP + '[tool.mypy]\npackages = ["app"]\n'}, "uv run mypy"),
        ({".mypy.ini": "[mypy]\nfiles =\n    src\n"}, "uv run mypy"),
        ({"pyproject.toml": _MYPY_DEP, "setup.cfg": "[mypy]\nfiles = src\n"}, "uv run mypy"),
        # mypy.ini wins the lookup, so the pyproject's files are never read.
        ({"mypy.ini": "[mypy]\nstrict = True\n", "pyproject.toml": _MYPY_FILES}, "uv run mypy ."),
        (
            {
                "pyproject.toml": '[[tool.mypy.overrides]]\nmodule = "x"\n',
                "setup.cfg": "[mypy]\nfiles = src\n",
            },
            "uv run mypy .",
        ),
        (
            {"pyproject.toml": '[tool.mypy]\nstrict = true\n[tool.x]\npackages = ["app"]\n'},
            "uv run mypy .",
        ),
        ({"apps/api/pyproject.toml": _MYPY_FILES}, "uv run mypy ."),
    ],
)
def test_typecheck_leaves_the_target_to_the_mypy_config_that_names_one(
    repo: Repo, configs: dict[str, str], call: str
) -> None:
    repo.write("pyproject.toml")
    for rel, text in configs.items():
        repo.write(rel, text)
    r = repo.run("ci-typecheck.sh")
    assert (r.code, r.calls) == (0, [call])


def test_typecheck_checks_every_stack_and_propagates_a_python_failure(repo: Repo) -> None:
    repo.write("package.json", "{}")
    repo.write("pyproject.toml", '[dependency-groups]\ndev = ["mypy"]\n')
    assert repo.run("ci-typecheck.sh").calls == ["pnpm run typecheck", "uv run mypy ."]
    assert repo.run("ci-typecheck.sh", STUB_FAIL="uv").code != 0


def test_lint_without_a_stack_runs_nothing(repo: Repo) -> None:
    r = repo.run("ci-lint.sh")
    assert (r.code, r.calls) == (0, [])
    assert "::notice::No Node or Python stack" in r.out


def test_lint_runs_every_detected_stack(repo: Repo) -> None:
    repo.write("package.json", "{}")
    repo.write("pyproject.toml")
    assert repo.run("ci-lint.sh").calls == ["biome ci .", "ruff check .", "ruff format --check ."]


def test_lint_detects_a_nested_tracked_pyproject(repo: Repo) -> None:
    repo.write("apps/api/pyproject.toml")
    assert repo.run("ci-lint.sh").calls == ["ruff check .", "ruff format --check ."]


def test_lint_reports_unlinted_javascript_outside_a_node_workspace(repo: Repo) -> None:
    repo.write("pyproject.toml")
    repo.write("app/static/js/main.mjs")
    r = repo.run("ci-lint.sh")
    assert (r.code, r.calls) == (0, ["ruff check .", "ruff format --check ."])
    assert "::notice::JavaScript or TypeScript is tracked outside a Node workspace" in r.out


@pytest.mark.parametrize("config", ["biome.json", "biome.jsonc"])
def test_lint_runs_biome_on_javascript_outside_a_node_workspace(repo: Repo, config: str) -> None:
    repo.write("pyproject.toml")
    repo.write(config, "{}")
    repo.write("app/static/main.js")
    r = repo.run("ci-lint.sh")
    assert r.calls == ["biome ci .", "ruff check .", "ruff format --check ."]
    assert repo.run("ci-lint.sh", STUB_FAIL="biome").code != 0


def test_lint_fails_when_biome_is_configured_but_not_installed(repo: Repo) -> None:
    repo.write("biome.json", "{}")
    repo.write("app/main.ts")
    (repo.bin / "biome").unlink()
    r = repo.run("ci-lint.sh", PATH=f"{repo.bin}{os.pathsep}/usr/bin{os.pathsep}/bin")
    assert (r.code, r.calls) == (1, [])
    assert "::error::A root biome.json is committed but biome is not installed" in r.out


def test_lint_runs_biome_once_in_a_node_workspace(repo: Repo) -> None:
    repo.write("package.json", "{}")
    repo.write("biome.json", "{}")
    repo.write("src/a.ts")
    assert repo.run("ci-lint.sh").calls == ["biome ci ."]


def test_lint_stops_at_the_first_failing_linter(repo: Repo) -> None:
    repo.write("package.json", "{}")
    repo.write("pyproject.toml")
    r = repo.run("ci-lint.sh", STUB_FAIL="biome")
    assert r.code != 0
    assert r.calls == ["biome ci ."]


def test_iac_formats_only_gits_non_ignored_tofu_files(repo: Repo) -> None:
    repo.write(".gitignore", "vendor/\n")
    repo.write("main.tf")
    repo.write("mod/x.tofu")
    repo.write("new.tfvars", track=False)
    repo.write("vendor/m/main.tf", track=False)
    repo.write(".hidden/a.tf")
    repo.write("live/terragrunt.hcl")
    repo.write("gone.tf")
    (repo.root / "gone.tf").unlink()
    repo.write('q"uote.tf')
    r = repo.run("ci-iac.sh")
    assert r.code == 0
    version, fmt = r.calls
    assert version == "tofu version"
    assert fmt.startswith("tofu fmt -check -diff -- ")
    assert sorted(fmt.split()[5:]) == ["main.tf", "mod/x.tofu", "new.tfvars", 'q"uote.tf']


def test_iac_without_tofu_files_formats_nothing(repo: Repo) -> None:
    repo.write("live/terragrunt.hcl")
    r = repo.run("ci-iac.sh")
    assert (r.code, r.calls) == (0, ["tofu version"])
    assert "nothing to format" in r.out


def test_iac_fails_on_unformatted_tofu(repo: Repo) -> None:
    repo.write("main.tf")
    (repo.bin / "tofu").write_text(
        '#!/bin/sh\nprintf "%s\\n" "tofu $*" >>"${STUB_LOG}"\n[ "$1" != fmt ]\n', encoding="utf-8"
    )
    assert repo.run("ci-iac.sh").code != 0


# Answers `--list-files` with LIST_FILES, as yamllint prints a walk of `.`.
_YAMLLINT_STUB = """#!/bin/sh
printf '%s\\n' "uvx $*" >>"${STUB_LOG}"
case "$*" in *--list-files*) printf '%s\\n' "${LIST_FILES}"; exit "${LIST_RC:-0}" ;; esac
"""
_YAMLLINT = "uvx yamllint@1.38.0"


def _ansible_repo(repo: Repo) -> None:
    repo.write(".gitignore", "vendor/\n")
    repo.write("ansible.cfg")
    repo.write(".yamllint")
    repo.write("site.yml")
    repo.write("roles/x.yml", track=False)
    repo.write('roles/q"uote.yml')
    repo.write("vendor/v.yml", track=False)
    (repo.bin / "uvx").write_text(_YAMLLINT_STUB, encoding="utf-8")


def test_iac_lints_only_yaml_both_yamllint_and_git_select(repo: Repo) -> None:
    _ansible_repo(repo)
    listed = './.yamllint\n./site.yml\n./roles/x.yml\n./roles/q"uote.yml\n./vendor/v.yml'
    r = repo.run("ci-iac.sh", LIST_FILES=listed)
    assert r.code == 0
    assert r.calls == [
        f"{_YAMLLINT} --list-files .",
        f'{_YAMLLINT} -- .yamllint roles/q"uote.yml roles/x.yml site.yml',
        "uvx ansible-lint@26.6.0",
    ]


def test_iac_skips_yamllint_when_only_ignored_yaml_is_selected(repo: Repo) -> None:
    _ansible_repo(repo)
    r = repo.run("ci-iac.sh", LIST_FILES="./vendor/v.yml")
    assert r.code == 0
    assert r.calls == [f"{_YAMLLINT} --list-files .", "uvx ansible-lint@26.6.0"]


def test_iac_fails_when_yamllint_cannot_list_files(repo: Repo) -> None:
    _ansible_repo(repo)
    r = repo.run("ci-iac.sh", LIST_FILES="", LIST_RC="2")
    assert r.code != 0
    assert r.calls == [f"{_YAMLLINT} --list-files ."]


def test_image_skips_without_a_dockerfile(repo: Repo) -> None:
    repo.write("Dockerfile", track=False)
    r = repo.run("ci-image.sh")
    assert (r.code, r.calls) == (0, [])
    assert "::notice::No Dockerfile found" in r.out


_TRIVY_IMAGE = "trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 4"


def _image_calls(r: Run) -> list[str]:
    return [re.sub(r"--iidfile \S+", "--iidfile ID", c) for c in r.calls]


def test_image_builds_and_scans_each_tracked_dockerfile_by_image_id(repo: Repo) -> None:
    repo.write("Dockerfile")
    repo.write("apps/web/Dockerfile")
    r = repo.run("ci-image.sh")
    assert r.code == 0
    assert sorted(_image_calls(r)) == [
        "docker build --iidfile ID -f Dockerfile .",
        "docker build --iidfile ID -f apps/web/Dockerfile --build-arg APP=web .",
        f"{_TRIVY_IMAGE} sha256:stub",
        f"{_TRIVY_IMAGE} sha256:stub",
    ]
    assert not list(repo.tmp.iterdir())


def test_image_fails_when_a_build_fails(repo: Repo) -> None:
    repo.write("apps/web/Dockerfile")
    r = repo.run("ci-image.sh", STUB_FAIL="docker")
    assert r.code != 0
    assert not [c for c in r.calls if c.startswith("trivy")]


def test_image_fails_on_a_fixable_high_cve_and_names_the_waiver(repo: Repo) -> None:
    repo.write("apps/web/Dockerfile")
    r = repo.run("ci-image.sh", STUB_FAIL="trivy", STUB_RC="4")
    assert r.code != 0
    assert "::error::apps/web/Dockerfile: the image has HIGH/CRITICAL CVEs" in r.out
    assert ".trivyignore.yaml" in r.out


def test_image_scan_error_is_not_reported_as_a_finding(repo: Repo) -> None:
    repo.write("apps/web/Dockerfile")
    r = repo.run("ci-image.sh", STUB_FAIL="trivy", STUB_RC="1")
    assert r.code != 0
    assert "trivy failed (exit 1) before finishing the scan - not a finding" in r.out
    assert ".trivyignore.yaml" not in r.out


def test_image_scan_reads_the_waiver_register(repo: Repo) -> None:
    repo.write("apps/web/Dockerfile")
    repo.write(".trivyignore.yaml", "vulnerabilities: []\n")
    assert repo.run("ci-image.sh").calls[-1] == (
        f"{_TRIVY_IMAGE} --ignorefile .trivyignore.yaml sha256:stub"
    )


_GITLEAKS = "gitleaks git --no-banner --redact --log-opts=HEAD ."
_TRIVY = "trivy fs --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1"
_SEMGREP_PIN = re.search(
    r"^STEER_SEMGREP_VERSION=(\d+\.\d+\.\d+)\nSTEER_SEMGREP_EXCLUDE_NEWER=(\d{4}-\d{2}-\d{2})$",
    (SCRIPTS / "ci-security.sh").read_text(encoding="utf-8"),
    re.MULTILINE,
)
assert _SEMGREP_PIN, "ci-security.sh lacks the adjacent exact version + exclude-newer date pins"
_SEMGREP_CMD = (
    f"uvx --exclude-newer {_SEMGREP_PIN.group(2)} --from semgrep=={_SEMGREP_PIN.group(1)}"
    " semgrep scan"
)
# The argv ends in the per-run temp file Semgrep writes its findings to.
_SEMGREP = (
    f"{_SEMGREP_CMD} --config p/default"
    " --severity ERROR --error --metrics off --quiet --json --output "
)


def test_security_scans_secrets_even_without_a_stack(repo: Repo) -> None:
    r = repo.run("ci-security.sh")
    assert (r.code, r.calls) == (0, [_GITLEAKS])
    assert "::notice::No Node or Python stack detected" in r.out


def test_security_scans_secrets_then_dependencies_then_code(repo: Repo) -> None:
    repo.write("package.json", "{}")
    r = repo.run("ci-security.sh")
    assert r.code == 0
    calls = r.calls
    assert calls[:2] == [_GITLEAKS, f"{_TRIVY} ."]
    assert len(calls) == 3
    assert calls[2].startswith(_SEMGREP)
    assert "scan error" not in r.out


def _ignored_tree(repo: Repo) -> None:
    repo.write("package.json", "{}")
    repo.write(".gitignore", "node_modules/\n/vendor/\nodd\\[1\\]/\na,b/\n*.log\nbuild/\n")
    repo.write("apps/web/package.json", "{}")
    for rel in (
        "node_modules/x/package-lock.json",
        "apps/web/node_modules/y/yarn.lock",
        "vendor/requirements.txt",
        "odd[1]/requirements.txt",
        "a,b/requirements.txt",
        "logs/a.log",
        "build/requirements.txt",
    ):
        repo.write(rel, track=False)
    repo.git("add", "-f", "build/requirements.txt")
    repo.write("apps/x/vendor/requirements.txt")


def test_security_trivy_skips_the_dirs_git_ignores(repo: Repo) -> None:
    _ignored_tree(repo)
    r = repo.run("ci-security.sh")
    assert r.code == 0
    assert r.calls[1] == (
        f"{_TRIVY} --skip-dirs=apps/web/node_modules/ --skip-dirs=node_modules/"
        " --skip-dirs=odd\\[1\\]/ --skip-dirs=vendor/ ."
    )


@pytest.mark.parametrize("own_list", ["trivy.yaml", "TRIVY_CONFIG", "TRIVY_SKIP_DIRS"])
def test_security_trivy_keeps_a_repos_own_skip_list(repo: Repo, own_list: str) -> None:
    _ignored_tree(repo)
    env = {}
    if own_list == "trivy.yaml":
        repo.write("trivy.yaml", "scan:\n  skip-dirs: [testdata]\n")
    elif own_list == "TRIVY_CONFIG":
        env["TRIVY_CONFIG"] = "ci/trivy.yaml"
    else:
        env["TRIVY_SKIP_DIRS"] = "testdata"
    assert repo.run("ci-security.sh", **env).calls[1] == f"{_TRIVY} ."


def _patterns(*patterns: str) -> str:
    return "".join(f" --file-patterns {p}" for p in patterns)


def test_security_trivy_is_told_of_each_file_it_would_pass_over(repo: Repo) -> None:
    repo.write("pyproject.toml")
    for rel in (
        "requirements.txt",
        "requirements.lock",
        "requirements-prod.txt",
        "requirements/base.txt",
        "apps/api/worker.requirements.txt",
        "apps/api/requirements.txt",
        "apps/dev-portal/requirements-prod.txt",
        "packages/lib/npm-shrinkwrap.json",
        "donn\u00e9es/api, v2/requirements-prod.txt",
        "uv.lock",
        "spec/requirements.md",
    ):
        repo.write(rel)
    repo.write("requirements-new.txt", track=False)
    r = repo.run("ci-security.sh")
    assert r.code == 0
    assert r.calls[1] == (
        f"{_TRIVY}"
        + _patterns(
            "pip:^requirements-new.txt$",
            "pip:^apps/api/worker.requirements.txt$",
            "pip:^apps/dev-portal/requirements-prod.txt$",
            "pip:^donn.+es/api.+v2/requirements-prod.txt$",
            "npm:^packages/lib/npm-shrinkwrap.json$",
            "pip:^requirements-prod.txt$",
            "pip:^requirements.lock$",
            "pip:^requirements/base.txt$",
        )
        + " ."
    )
    assert "Development-only" not in r.out


@pytest.mark.parametrize(
    "rel",
    [
        "requirements-dev.txt",
        "requirements-dev.lock",
        "dev-requirements.txt",
        "requirements_test.txt",
        "requirements/local.txt",
        "apps/api/requirements/docs.txt",
    ],
)
def test_security_trivy_leaves_out_development_files_by_name(repo: Repo, rel: str) -> None:
    repo.write("pyproject.toml")
    repo.write("requirements.lock")
    repo.write(rel)
    r = repo.run("ci-security.sh")
    assert r.calls[1] == f"{_TRIVY}{_patterns('pip:^requirements.lock$')} ."
    assert f"::notice::Development-only by name, not added to the dependency scan: {rel}" in r.out


@pytest.mark.parametrize("own_list", ["trivy.yaml", "TRIVY_CONFIG", "TRIVY_FILE_PATTERNS"])
def test_security_trivy_keeps_a_repos_own_patterns(repo: Repo, own_list: str) -> None:
    repo.write("pyproject.toml")
    repo.write("requirements-prod.txt")
    config = 'scan:\n  file-patterns:\n    - "pip:^requirements-prod.txt$"\n'
    env = {}
    if own_list == "trivy.yaml":
        repo.write("trivy.yaml", config)
    elif own_list == "TRIVY_CONFIG":
        repo.write("ci/trivy.yaml", config)
        env["TRIVY_CONFIG"] = "ci/trivy.yaml"
    else:
        env["TRIVY_FILE_PATTERNS"] = "pip:^requirements-prod.txt$"
    assert repo.run("ci-security.sh", **env).calls[1] == f"{_TRIVY} ."


@pytest.mark.parametrize("rel", ["requirements.txt", "lambda/package-lock.json", "Pipfile.lock"])
def test_security_scans_dependencies_without_a_detected_stack(repo: Repo, rel: str) -> None:
    repo.write(rel)
    r = repo.run("ci-security.sh")
    assert (r.code, r.calls) == (0, [_GITLEAKS, f"{_TRIVY} ."])
    assert "::notice::No Node or Python stack detected - no code to scan." in r.out


@pytest.mark.parametrize(
    ("lock", "readable"), [("pdm.lock", "pylock.toml"), ("apps/web/bun.lockb", "apps/web/bun.lock")]
)
def test_security_fails_on_a_lock_trivy_cannot_read(repo: Repo, lock: str, readable: str) -> None:
    repo.write("package.json", "{}")
    repo.write(lock)
    repo.write("uv.lock" if "/" in lock else "apps/web/uv.lock")
    r = repo.run("ci-security.sh")
    assert (r.code, r.calls) == (1, [_GITLEAKS])
    assert f"\n{lock}\n" in r.out
    assert "::error::Trivy cannot read the lock files listed above" in r.out
    repo.write(readable)
    assert repo.run("ci-security.sh").calls[1] == f"{_TRIVY} ."


def test_security_fails_on_a_committed_secret(repo: Repo) -> None:
    repo.write("package.json", "{}")
    r = repo.run("ci-security.sh", STUB_FAIL="gitleaks")
    assert r.code != 0
    assert r.calls == [_GITLEAKS]


def test_security_honours_the_expiring_ignore_file(repo: Repo) -> None:
    repo.write("pyproject.toml")
    repo.write(".trivyignore.yaml", "vulnerabilities: []\n")
    calls = repo.run("ci-security.sh").calls
    assert calls[1] == f"{_TRIVY} --ignorefile .trivyignore.yaml ."


def test_security_fails_on_a_dependency_finding(repo: Repo) -> None:
    repo.write("package.json", "{}")
    r = repo.run("ci-security.sh", STUB_FAIL="trivy")
    assert r.code != 0
    assert r.calls == [_GITLEAKS, f"{_TRIVY} ."]


def test_security_propagates_a_semgrep_failure_without_its_output(repo: Repo) -> None:
    repo.write("package.json", "{}")
    r = repo.run("ci-security.sh", STUB_FAIL="uvx")
    assert r.code == 3
    assert "Semgrep failed (exit 3)" in r.out
    assert f"'{_SEMGREP_CMD}" in r.out


_FAKE_TOKEN = "fake_token_DO_NOT_USE_0000000000000000000000000000000000000000"
# Shaped like semgrep 1.184 `--json`: the match reaches extra.message (metavariable
# interpolation), extra.lines (when logged in) and a syntax error's message.
_FINDINGS = {
    "version": "1.184.0",
    "results": [
        {
            "check_id": "generic.secrets.security.detected-npm-token",
            "path": ".npmrc",
            "start": {"line": 3, "col": 1, "offset": 40},
            "end": {"line": 3, "col": 90, "offset": 129},
            "extra": {
                "message": f"npm token {_FAKE_TOKEN} detected",
                "severity": "ERROR",
                "lines": f"//registry.example/:_authToken={_FAKE_TOKEN}",
            },
        },
        {
            "check_id": "javascript.lang.security.audit.eval",
            "path": "src/a.js",
            "start": {"line": 12, "col": 5, "offset": 300},
            "end": {"line": 12, "col": 30, "offset": 325},
            "extra": {
                "message": f"eval of {_FAKE_TOKEN}",
                "severity": "ERROR",
                "lines": _FAKE_TOKEN,
            },
        },
    ],
    "errors": [
        {
            "code": 3,
            "level": "warn",
            "type": "Syntax error",
            "message": f'Syntax error at line bad.js:1:\n `t = "{_FAKE_TOKEN}"` was unexpected',
            "path": "bad.js",
        }
    ],
}
# Prints the token on both streams, as text-mode semgrep does, and writes the JSON
# wherever --output points.
_SEMGREP_FINDINGS_STUB = """#!/bin/sh
printf '%s\\n' "uvx $*" >>"${STUB_LOG}"
printf '   1| //registry.example/:_authToken=%s\\n' "${FAKE_TOKEN}"
printf '%s\\n' "${FAKE_TOKEN}" >&2
while [ $# -gt 0 ]; do
	if [ "$1" = --output ]; then cp "${FINDINGS_JSON}" "$2"; fi
	shift
done
exit "${SEMGREP_RC:-1}"
"""


def test_security_reports_code_findings_without_the_matched_source(repo: Repo) -> None:
    repo.write("package.json", "{}")
    findings = repo.root.parent / "findings.json"
    findings.write_text(json.dumps(_FINDINGS, separators=(",", ":")), encoding="utf-8")
    (repo.bin / "uvx").write_text(_SEMGREP_FINDINGS_STUB, encoding="utf-8")
    r = repo.run("ci-security.sh", FAKE_TOKEN=_FAKE_TOKEN, FINDINGS_JSON=str(findings))
    assert r.code == 1
    assert _FAKE_TOKEN not in r.out
    assert "generic.secrets.security.detected-npm-token .npmrc:3" in r.out
    assert "javascript.lang.security.audit.eval src/a.js:12" in r.out
    assert "::notice::semgrep: 1 scan error(s)" in r.out
    assert "bad.js" not in r.out
    assert r.calls[-1].startswith(f"{_SEMGREP}{repo.tmp}{os.sep}")
    assert list(repo.tmp.iterdir()) == []


def test_security_counts_semgrep_errors_without_quoting_them(repo: Repo) -> None:
    repo.write("package.json", "{}")
    errors_only = {**_FINDINGS, "results": [], "errors": _FINDINGS["errors"] * 2}
    findings = repo.root.parent / "findings.json"
    findings.write_text(json.dumps(errors_only, separators=(",", ":")), encoding="utf-8")
    (repo.bin / "uvx").write_text(_SEMGREP_FINDINGS_STUB, encoding="utf-8")
    r = repo.run(
        "ci-security.sh", FAKE_TOKEN=_FAKE_TOKEN, FINDINGS_JSON=str(findings), SEMGREP_RC="0"
    )
    assert r.code == 0
    assert "::notice::semgrep: 2 scan error(s)" in r.out
    assert _FAKE_TOKEN not in r.out
    assert "bad.js" not in r.out


def test_security_does_not_report_findings_when_semgrep_wrote_none(repo: Repo) -> None:
    repo.write("package.json", "{}")
    (repo.bin / "uvx").write_text(_SEMGREP_FINDINGS_STUB, encoding="utf-8")
    missing = repo.root.parent / "absent.json"
    r = repo.run("ci-security.sh", FAKE_TOKEN=_FAKE_TOKEN, FINDINGS_JSON=str(missing))
    assert r.code == 1
    assert _FAKE_TOKEN not in r.out
    assert "Semgrep failed (exit 1)" in r.out
    assert "code findings, listed above" not in r.out


def test_hygiene_on_an_empty_repo_still_validates_tasks(repo: Repo) -> None:
    r = repo.run("ci-hygiene.sh")
    assert r.code == 0
    assert r.calls == ["mise tasks validate --errors-only"]
    assert "::notice::No application or infra stack detected" in r.out


@pytest.mark.parametrize(
    ("files", "stack"),
    [
        (["package.json"], "node"),
        (["infra/main.tf"], "terraform"),
        (["ansible.cfg"], "ansible"),
        (["roles/web/tasks/main.yml", "playbooks/site.yml"], "ansible"),
        (["Pulumi.yaml"], "pulumi"),
    ],
)
def test_hygiene_reports_the_detected_stack(repo: Repo, files: list[str], stack: str) -> None:
    for f in files:
        repo.write(f)
    assert f"Detected stack: {stack}\n" in repo.run("ci-hygiene.sh").out


def test_hygiene_does_not_take_bare_roles_for_ansible(repo: Repo) -> None:
    repo.write("roles/web/tasks/main.yml")
    assert "Detected stack" not in repo.run("ci-hygiene.sh").out


def test_hygiene_lints_workflows_tracked_shell_and_version_pins(repo: Repo) -> None:
    repo.write(".github/workflows/ci.yml")
    repo.write("bin/tracked.sh")
    repo.write("bin/untracked.sh", track=False)
    repo.write("scripts/scan-version-pins.sh", 'printf "scan %s\\n" "$1" >>"${STUB_LOG}"\n')
    r = repo.run("ci-hygiene.sh")
    assert r.code == 0
    assert "actionlint -color" in r.calls
    assert "zizmor --no-online-audits --min-severity high .github" in r.calls
    assert "scan ." in r.calls
    [lint] = [c for c in r.calls if c.startswith("shellcheck")]
    assert "bin/tracked.sh" in lint
    assert "untracked" not in lint


@pytest.mark.parametrize("tool", ["mise", "shellcheck"])
def test_hygiene_fails_when_a_check_fails(repo: Repo, tool: str) -> None:
    repo.write("a.sh")
    assert repo.run("ci-hygiene.sh", STUB_FAIL=tool).code != 0


@pytest.mark.parametrize("tool", ["actionlint", "zizmor"])
def test_hygiene_fails_on_a_workflow_finding(repo: Repo, tool: str) -> None:
    repo.write(".github/workflows/ci.yml")
    assert repo.run("ci-hygiene.sh", STUB_FAIL=tool).code != 0


def test_coverage_skips_without_a_report(repo: Repo) -> None:
    r = repo.run("ci-coverage.sh")
    assert (r.code, r.calls) == (0, [])
    assert "::notice::No coverage report produced" in r.out


def test_coverage_fails_open_on_an_unresolvable_base(repo: Repo) -> None:
    repo.write("coverage/lcov.info")
    r = repo.run("ci-coverage.sh", STEER_CI_BASE="nope")
    assert (r.code, r.calls) == (0, [])
    assert "fail-open" in r.out


def _repo_with_report(repo: Repo) -> str:
    base = repo.commit("base")
    repo.write("apps/web/coverage/lcov.info")
    repo.commit("change")
    return base


def test_coverage_gates_changed_lines_against_the_base(repo: Repo) -> None:
    base = _repo_with_report(repo)
    r = repo.run("ci-coverage.sh", STEER_CI_BASE=base, COVERAGE_DIFF_MIN="90")
    assert r.code == 0
    # A package report reaches diff-cover as a rebased temp copy (SF: paths prefixed).
    [call] = r.calls
    report, rest = call.removeprefix("uvx diff-cover@10.4.1 ").split(" ", 1)
    assert report.endswith("/apps_web.lcov.info")
    assert rest == f"--compare-branch {base} --fail-under 90 --markdown-report coverage-diff.md"
    assert "diff-cover report" in repo.summary.read_text(encoding="utf-8")


def test_coverage_fails_when_changed_lines_are_under_covered(repo: Repo) -> None:
    base = _repo_with_report(repo)
    r = repo.run("ci-coverage.sh", STEER_CI_BASE=base, STUB_FAIL="uvx")
    assert r.code == 1
    assert "::error::Changed lines are under 80% covered" in r.out


def test_coverage_on_push_skips_in_pr_flow(repo: Repo) -> None:
    base = _repo_with_report(repo)
    r = repo.run("ci-coverage.sh", STEER_CI_EVENT="push", STEER_CI_BEFORE=base)
    assert (r.code, r.calls) == (0, [])
    assert "PR already gated coverage" in r.out


def test_coverage_on_push_gates_solo_trunk(repo: Repo) -> None:
    repo.write("CLAUDE.md", "<!-- steer:delivery-mode=solo-trunk -->\n")
    base = _repo_with_report(repo)
    r = repo.run("ci-coverage.sh", STEER_CI_EVENT="push", STEER_CI_BEFORE=base)
    assert r.code == 0
    assert len(r.calls) == 1
    assert f"--compare-branch {base}" in r.calls[0]


def test_coverage_on_a_first_push_fails_open(repo: Repo) -> None:
    repo.write("CLAUDE.md", "<!-- steer:delivery-mode=solo-trunk -->\n")
    _repo_with_report(repo)
    r = repo.run("ci-coverage.sh", STEER_CI_EVENT="push", STEER_CI_BEFORE="0" * 40)
    assert (r.code, r.calls) == (0, [])
    assert "first push or force-push" in r.out


SPEC_TEMPLATES = REPO_ROOT / "plugins" / "steer" / "templates" / "spec"


def _guide_repo(repo: Repo, tracker_ref: str = '"#123"') -> None:
    (repo.root / "scripts" / "spec-questions.sh").write_bytes(
        (SCRIPTS / "spec-questions.sh").read_bytes()
    )
    repo.write("spec/.version", "7.0.0\n")
    repo.write("spec/tracker.md", f"system: github\nreference_format: {tracker_ref}\n")


def test_spec_passes_the_bootstrapped_guide_and_flags_its_placeholders(repo: Repo) -> None:
    _guide_repo(repo)
    for template, page in (
        ("app-docs.md", "README.md"),
        ("app-roles.md", "roles.md"),
        ("app-configuration.md", "configuration.md"),
        ("app-limitations.md", "limitations.md"),
        ("app-troubleshooting.md", "troubleshooting.md"),
        ("app-release-notes.md", "release-notes.md"),
        ("app-workflow.md", "workflows/sign-in.md"),
    ):
        repo.write(f"spec/app/{page}", (SPEC_TEMPLATES / template).read_text(encoding="utf-8"))
    r = repo.run("ci-spec.sh")
    assert r.code == 0, r.out
    assert "::error::" not in r.out
    assert r.out.count("template placeholder text is still there") == 7


def test_spec_fails_on_internal_ids_in_the_published_guide(repo: Repo) -> None:
    _guide_repo(repo)
    repo.write(
        "spec/app/release-notes.md",
        "# Notes\n\nFixed in #12, acme/app#4.\nPer ADR-0004 and Q-001.\nSee spec/features/x.\n",
    )
    r = repo.run("ci-spec.sh")
    assert r.code == 1
    for what in ("a tracker ref", "an ADR", "a question id", "a spec/ path"):
        assert f"names {what}" in r.out


def test_spec_reads_the_tracker_ref_format(repo: Repo) -> None:
    _guide_repo(repo, '"PROJ-123"')
    repo.write("spec/app/README.md", "# Help\n\nShipped PROJ-214 in step #2.\n")
    r = repo.run("ci-spec.sh")
    assert r.code == 1
    assert r.out.count("names a tracker ref") == 1


def test_spec_ignores_ids_in_comments_runbooks_and_entities(repo: Repo) -> None:
    _guide_repo(repo)
    repo.write(
        "spec/app/README.md",
        "# Help\n\n<!-- ADR-0004\nQ-001 spec/x -->\nAn &#123; entity, a [site](https://x.test/spec/a).\n",
    )
    repo.write("spec/app/runbooks/README.md", "# Runbooks\n\nADR-0004, #12, spec/app.\n")
    r = repo.run("ci-spec.sh")
    assert r.code == 0, r.out


def test_spec_checks_only_the_guide_of_an_openspec_repo(repo: Repo) -> None:
    _guide_repo(repo, '"PROJ-123"')
    (repo.root / "spec/.version").unlink()
    (repo.root / "spec/tracker.md").rename(repo.root / "tracker.md")
    (repo.root / "openspec/steer/app").mkdir(parents=True)
    (repo.root / "tracker.md").rename(repo.root / "openspec/steer/tracker.md")
    page = "openspec/steer/app/workflows/sign-in.md"
    repo.write(page, "# Sign in\n\nShipped PROJ-214, [home](../README.md).\n[far](../../x.md)\n")
    repo.write("openspec/steer/app/runbooks/README.md", "# Runbooks\n\nADR-0004, PROJ-1.\n")
    r = repo.run("ci-spec.sh")
    assert r.code == 1
    assert f"{page}:3: names a tracker ref" in r.out
    assert f"{page}:4: links to ../../x.md, outside the published help" in r.out
    assert r.out.count("::error::") == 3
    repo.write(page, "# Sign in\n\n[home](../README.md)\n")
    r = repo.run("ci-spec.sh")
    assert r.code == 0, r.out
    assert "the app guide passes across 1 page(s)" in r.out


def test_spec_fails_on_links_out_of_the_published_guide(repo: Repo) -> None:
    _guide_repo(repo)
    repo.write(
        "spec/app/workflows/sign-in.md",
        "# Sign in\n\n[home](../README.md) [roles](../roles.md#admin)\n"
        "[runbook](../runbooks/rollback.md) [glossary](../../glossary.md)\n"
        "```\n[fenced](../../x.md)\n```\n[ref]: ../../../far.md\n",
    )
    r = repo.run("ci-spec.sh")
    assert r.code == 1
    assert r.out.count("never published") == 1
    assert r.out.count("outside the published help") == 2
    assert "x.md" not in r.out
