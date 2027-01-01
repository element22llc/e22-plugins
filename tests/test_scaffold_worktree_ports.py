"""Scaffold worktree ports: the pinned offset and the docker:up collision check (#1071)."""

from __future__ import annotations

import os
import re
import subprocess
from pathlib import Path

import pytest
from conftest import REPO_ROOT

SCRIPTS = REPO_ROOT / "plugins" / "steer" / "templates" / "scaffold" / "scripts"
_GIT = ("git", "-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false")

_CONFIG = """name: {project}
services:
  postgres:
    ports:
      - mode: ingress
        target: 5432
        published: "5442"
        protocol: tcp
  web:
    ports:
      - mode: ingress
        host_ip: 127.0.0.1
        target: 8000
        published: "8680"
        protocol: tcp
      - mode: ingress
        target: 7000
        protocol: tcp
"""

_DOCKER = """#!/bin/sh
[ -n "${DOCKER_FAIL:-}" ] && exit 1
if [ "$1" = compose ]; then cat "$DOCKER_CONFIG_FILE"; exit 0; fi
port=$(printf '%s\\n' "$@" | sed -n 's/^publish=//p')
f="$DOCKER_PS_DIR/$(printf '%s' "$port" | tr / _)"
[ -f "$f" ] && cat "$f"
exit 0
"""


@pytest.fixture
def docker(tmp_path: Path) -> dict[str, str]:
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    stub = bin_dir / "docker"
    stub.write_text(_DOCKER, encoding="utf-8")
    stub.chmod(0o755)
    (tmp_path / "ps").mkdir()
    (tmp_path / "config.yaml").write_text(_CONFIG.format(project="shop-feat-a"), encoding="utf-8")
    return {
        **os.environ,
        "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
        "DOCKER_CONFIG_FILE": str(tmp_path / "config.yaml"),
        "DOCKER_PS_DIR": str(tmp_path / "ps"),
    }


def _publish(env: dict[str, str], port: str, line: str) -> None:
    (Path(env["DOCKER_PS_DIR"]) / port.replace("/", "_")).write_text(line + "\n", encoding="utf-8")


def _check(env: dict[str, str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["sh", str(SCRIPTS / "compose-port-check.sh")],
        cwd=cwd,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )


def test_port_held_by_another_project_fails_naming_it(
    docker: dict[str, str], tmp_path: Path
) -> None:
    _publish(docker, "8680/tcp", "shop-feat-b|/work/shop/feat-b|shop-feat-b-web-1")
    r = _check(docker, tmp_path)
    assert r.returncode == 1
    assert "8680: Compose project shop-feat-b (/work/shop/feat-b)" in r.stderr
    assert "STEER_WORKTREE_OFFSET" in r.stderr
    assert "steer-worktree-offset" in r.stderr


def test_port_held_by_a_plain_container_names_the_container(
    docker: dict[str, str], tmp_path: Path
) -> None:
    _publish(docker, "5442/tcp", "||stray-pg")
    r = _check(docker, tmp_path)
    assert r.returncode == 1
    assert "5442: container stray-pg" in r.stderr


def test_own_running_stack_passes(docker: dict[str, str], tmp_path: Path) -> None:
    _publish(docker, "8680/tcp", "shop-feat-a|/work/shop/feat-a|shop-feat-a-web-1")
    assert _check(docker, tmp_path).returncode == 0


def test_free_ports_pass(docker: dict[str, str], tmp_path: Path) -> None:
    assert _check(docker, tmp_path).returncode == 0


def test_docker_failure_fails_open(docker: dict[str, str], tmp_path: Path) -> None:
    assert _check({**docker, "DOCKER_FAIL": "1"}, tmp_path).returncode == 0


def _git(*args: str, cwd: Path) -> None:
    subprocess.run([*_GIT, *args], cwd=cwd, check=True, capture_output=True)


@pytest.fixture
def linked(tmp_path: Path) -> Path:
    main = tmp_path / "shop"
    main.mkdir()
    _git("init", "-q", "-b", "main", cwd=main)
    _git("commit", "-q", "--allow-empty", "-m", "init", cwd=main)
    wt = tmp_path / "feat-a"
    _git("worktree", "add", "-q", str(wt), cwd=main)
    return wt


def _port(cwd: Path, **env: str) -> int:
    base = {k: v for k, v in os.environ.items() if k != "STEER_WORKTREE_OFFSET"}
    out = subprocess.run(
        ["sh", "-c", f'. "{SCRIPTS / "worktree-env.sh"}"; printf %s "$POSTGRES_PORT"'],
        cwd=cwd,
        env={**base, **env},
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    return int(out)


def _pin(worktree: Path, offset: str) -> None:
    gitdir = subprocess.run(
        ["git", "rev-parse", "--absolute-git-dir"],
        cwd=worktree,
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()
    Path(gitdir, "steer-worktree-offset").write_text(offset + "\n", encoding="utf-8")


def test_pinned_offset_file_overrides_the_hash(linked: Path) -> None:
    _pin(linked, "130")
    assert _port(linked) == 5432 + 130
    assert _port(linked, STEER_WORKTREE_OFFSET="40") == 5432 + 40


def test_the_readme_command_moves_a_primary_checkouts_ports(linked: Path) -> None:
    primary = linked.parent / "shop"
    readme = (SCRIPTS.parent / "README.md").read_text(encoding="utf-8")
    command = re.search(r"`(echo 10 > [^`]+)`", readme)
    assert command, "the README names no command for a port clash"
    assert _port(primary) == 5432
    subprocess.run(["sh", "-c", command.group(1)], cwd=primary, check=True)
    assert _port(primary) == 5432 + 10


def test_pinned_offset_stays_out_of_sibling_worktrees(linked: Path) -> None:
    sibling = linked.parent / "feat-b"
    _git("worktree", "add", "-q", str(sibling), cwd=linked.parent / "shop")
    before = _port(sibling)
    _pin(linked, "130")
    assert _port(sibling) == before
