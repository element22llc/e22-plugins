"""The shipped Dockerfile templates parse, and their runtime stage applies the hardening."""

from __future__ import annotations

import tomllib
from pathlib import Path

import pytest

DOCKER = Path(__file__).resolve().parent.parent / "plugins/steer/templates/docker"
TEMPLATES = sorted(DOCKER.glob("Dockerfile.*"))
INSTRUCTIONS = {
    "ADD", "ARG", "CMD", "COPY", "ENTRYPOINT", "ENV", "EXPOSE", "FROM", "HEALTHCHECK",
    "LABEL", "ONBUILD", "RUN", "SHELL", "STOPSIGNAL", "USER", "VOLUME", "WORKDIR",
}  # fmt: skip


def logical_lines(text: str) -> list[str]:
    """Docker's line model: comment lines drop out, even inside a continuation."""
    lines, current = [], ""
    for raw in text.splitlines():
        stripped = raw.strip()
        if not stripped or stripped.startswith("#"):
            continue
        current += " " + stripped.removesuffix("\\")
        if not stripped.endswith("\\"):
            lines.append(current.strip())
            current = ""
    assert not current, "file ends inside a line continuation"
    return lines


@pytest.mark.parametrize("path", TEMPLATES, ids=lambda p: p.name)
def test_every_line_starts_with_an_instruction(path: Path) -> None:
    for line in logical_lines(path.read_text(encoding="utf-8")):
        assert line.split()[0].upper() in INSTRUCTIONS, f"{path.name}: {line[:80]}"


@pytest.mark.parametrize("path", TEMPLATES, ids=lambda p: p.name)
def test_runtime_stage_applies_security_updates(path: Path) -> None:
    lines = logical_lines(path.read_text(encoding="utf-8"))
    runtime = lines[next(i for i, line in enumerate(lines) if line.endswith("AS runtime")) :]
    assert any(line.startswith("RUN apt-get update && apt-get upgrade") for line in runtime)


SCAFFOLD = DOCKER.parent / "scaffold"


def test_node_docs_stage_builds_from_scaffold_files_and_holds_no_pin() -> None:
    lines = logical_lines((DOCKER / "Dockerfile.node").read_text(encoding="utf-8"))
    start = next(i for i, line in enumerate(lines) if line.endswith("AS docs"))
    end = next(i for i in range(start + 1, len(lines)) if lines[i].startswith("FROM "))
    copies = [line.split()[1] for line in lines[start:end] if line.startswith("COPY ")]
    for src in copies:
        if not src.startswith(("--from", "spec/")):
            assert (SCAFFOLD / src).is_file(), src
    assert "RUN sh scripts/docs-build.sh build" in lines[start:end]
    assert not any("zensical==" in line or "zensical@" in line for line in lines)


def test_help_nav_lists_only_pages_bootstrap_installs() -> None:
    config = tomllib.loads((SCAFFOLD / "zensical.toml").read_text(encoding="utf-8"))
    manifest = (SCAFFOLD / "MANIFEST.md").read_text(encoding="utf-8")
    pages = [v for entry in config["project"]["nav"] for v in entry.values() if v.endswith(".md")]
    assert pages
    for page in pages:
        assert f"| `spec/app/{page}` |" in manifest, page
