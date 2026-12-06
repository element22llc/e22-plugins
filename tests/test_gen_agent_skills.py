"""Tests for the cross-tool `.agents/skills` generator + sync gate.

``gen_agent_skills.py`` renders ``plugins/steer/templates/agents/skills/`` from
the authored ``plugins/steer/skills/``, rewriting the three things that do not
travel outside Claude Code: intra-skill asset paths (-> relative), shared-bundle
paths (-> URLs into the public plugin repo), and ``/steer:`` invocations
(-> ``/steer-``). The gate byte-compares the committed tree against a fresh render.
"""

from __future__ import annotations

import os
import re
import subprocess
import textwrap
from pathlib import Path

import check_agent_skills
import gen_agent_skills
import yaml


def _skill(root: Path, name: str, frontmatter: str, body: str) -> Path:
    d = root / name
    d.mkdir(parents=True, exist_ok=True)
    (d / "SKILL.md").write_text(
        f"---\n{textwrap.dedent(frontmatter).strip()}\n---\n\n{textwrap.dedent(body).strip()}\n",
        encoding="utf-8",
    )
    return d


def _front(text: str) -> dict:
    return yaml.safe_load(text.split("---", 2)[1])


def _after_banner(text: str) -> str:
    """Everything past the generated banner.

    The banner deliberately keeps a literal ``/steer:sync`` - that is the Claude
    Code command a maintainer runs to refresh the tree, not a cross-reference the
    portable body expects a reader to type. Assertions about rewritten invocations
    therefore look past it.
    """
    return text.split("-->", 1)[1] if "-->" in text else text


def test_name_is_prefixed_to_match_directory(tmp_path: Path):
    # The spec requires `name` to equal the parent directory name, and the tree is
    # written to `steer-<name>/` so the slash command is `/steer-<name>`.
    _skill(tmp_path, "audit", "name: audit\ndescription: Audit things.", "# Body")
    tree = gen_agent_skills.build(tmp_path)
    assert Path("steer-audit/SKILL.md") in tree
    assert _front(tree[Path("steer-audit/SKILL.md")])["name"] == "steer-audit"


def test_intra_skill_refs_go_relative_and_shared_refs_go_to_urls(tmp_path: Path):
    d = _skill(
        tmp_path,
        "work",
        "name: work\ndescription: Do work.",
        """
        See [modes](${CLAUDE_PLUGIN_ROOT}/skills/work/modes/hotfix.md).
        Deep prose: `${CLAUDE_PLUGIN_ROOT}/templates/reference/NEXT-ACTIONS.md`.
        Another skill: ${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/backlog.md
        The rules: ${CLAUDE_PLUGIN_ROOT}/rules/
        """,
    )
    (d / "modes").mkdir()
    (d / "modes" / "hotfix.md").write_text("hotfix\n", encoding="utf-8")

    out = gen_agent_skills.build(tmp_path)[Path("steer-work/SKILL.md")]
    # 1. Own asset -> relative path, and the file travels with it.
    assert "[modes](modes/hotfix.md)" in out
    assert Path("steer-work/modes/hotfix.md") in gen_agent_skills.build(tmp_path)
    # 2. Shared bundle and other skills -> absolute URL on the public repo.
    assert f"{gen_agent_skills.RAW_BASE}/templates/reference/NEXT-ACTIONS.md" in out
    assert f"{gen_agent_skills.RAW_BASE}/skills/issues/modes/backlog.md" in out
    # A directory has no raw form - it links to the tree listing instead.
    assert f"{gen_agent_skills.TREE_BASE}/rules/" in out
    assert "/blob/" not in out
    # No unresolved plugin-root reference may survive anywhere.
    assert "CLAUDE_PLUGIN_ROOT" not in out


def test_steer_invocations_are_rewritten_everywhere(tmp_path: Path):
    d = _skill(
        tmp_path,
        "spec",
        "name: spec\ndescription: Spec things.",
        "Route through `/steer:tracker-sync`, then `/steer:work`.",
    )
    (d / "MODES.md").write_text("Also `/steer:audit`.\n", encoding="utf-8")
    tree = gen_agent_skills.build(tmp_path)
    assert "/steer-tracker-sync" in tree[Path("steer-spec/SKILL.md")]
    assert "/steer:" not in _after_banner(tree[Path("steer-spec/SKILL.md")])
    # Supporting files get the same rewrite - not just SKILL.md.
    assert "/steer-audit" in tree[Path("steer-spec/MODES.md")]


def test_when_to_use_is_folded_into_the_body(tmp_path: Path):
    # `when_to_use` is a Claude Code extension, not an Agent Skills spec field, so
    # it must not survive as a key - but its routing signal must not be lost.
    _skill(
        tmp_path,
        "next",
        "name: next\ndescription: What next.\nwhen_to_use: Use when picking work up.",
        "# Body",
    )
    out = gen_agent_skills.build(tmp_path)[Path("steer-next/SKILL.md")]
    assert "when_to_use" not in _front(out)
    assert "**When to use.** Use when picking work up." in out


def test_tool_grants_are_dropped_and_restrictions_restated_as_instruction(tmp_path: Path):
    # Claude tool syntax means nothing to another agent, so the fields are dropped -
    # but a body that says "these tools are unavailable" would then be lying.
    _skill(
        tmp_path,
        "audit",
        """
        name: audit
        description: Read-only audit.
        allowed-tools: Read Grep
        disallowed-tools: Edit, NotebookEdit
        """,
        "The in-place edit tools are unavailable while this skill runs.",
    )
    out = gen_agent_skills.build(tmp_path)[Path("steer-audit/SKILL.md")]
    front = _front(out)
    assert "allowed-tools" not in front and "disallowed-tools" not in front
    assert "enforced by instruction, not by tooling" in out
    assert "`Edit`, `NotebookEdit`" in out


def test_declarative_fields_are_kept(tmp_path: Path):
    _skill(
        tmp_path,
        "spec-scaffold",
        """
        name: spec-scaffold
        description: Internal gateway.
        argument-hint: '[id]'
        user-invocable: false
        """,
        "# Body",
    )
    front = _front(gen_agent_skills.build(tmp_path)[Path("steer-spec-scaffold/SKILL.md")])
    assert front["argument-hint"] == "[id]"
    assert front["user-invocable"] is False


def test_gate_reports_missing_extra_and_changed(tmp_path: Path, monkeypatch, capsys):
    src = tmp_path / "skills"
    src.mkdir()
    _skill(src, "alpha", "name: alpha\ndescription: A.", "# A")
    out = tmp_path / "out"
    monkeypatch.setattr(check_agent_skills, "SKILLS_DIR", src)
    monkeypatch.setattr(check_agent_skills, "OUT_DIR", out)
    monkeypatch.setattr(gen_agent_skills, "SKILLS_DIR", src)

    gen_agent_skills.main(["--write", "--skills-dir", str(src), "--out", str(out)])
    assert check_agent_skills.main() == 0

    (out / "steer-alpha" / "SKILL.md").write_text("tampered\n", encoding="utf-8")
    assert check_agent_skills.main() == 1
    assert "changed" in capsys.readouterr().err

    (out / "steer-alpha" / "SKILL.md").unlink()
    assert check_agent_skills.main() == 1
    assert "missing" in capsys.readouterr().err


def test_write_prunes_a_removed_skill(tmp_path: Path):
    # A renamed or deleted skill must not leave a stale directory behind, or the
    # consumer keeps a skill the plugin no longer ships.
    src = tmp_path / "skills"
    src.mkdir()
    _skill(src, "alpha", "name: alpha\ndescription: A.", "# A")
    _skill(src, "beta", "name: beta\ndescription: B.", "# B")
    out = tmp_path / "out"
    gen_agent_skills.main(["--write", "--skills-dir", str(src), "--out", str(out)])
    assert (out / "steer-beta").is_dir()

    (src / "beta" / "SKILL.md").unlink()
    gen_agent_skills.main(["--write", "--skills-dir", str(src), "--out", str(out)])
    assert not (out / "steer-beta").exists()


def test_real_plugin_tree_is_in_sync_and_fully_resolved():
    from conftest import REPO_ROOT

    skills_dir = REPO_ROOT / gen_agent_skills.SKILLS_DIR
    tree = gen_agent_skills.build(skills_dir)
    authored = len(list(skills_dir.glob("*/SKILL.md")))
    assert len({p.parts[0] for p in tree}) == authored, "every authored skill must ship"
    for rel, text in tree.items():
        assert "CLAUDE_PLUGIN_ROOT" not in text, f"unresolved plugin-root path in {rel}"
        body = _after_banner(text)
        assert "/steer:" not in body, f"unrewritten /steer: invocation in {rel}"


def test_review_recall_marker_is_identical_in_the_portable_copy():
    from conftest import REPO_ROOT

    skills_dir = REPO_ROOT / gen_agent_skills.SKILLS_DIR
    source = (skills_dir / "work" / "modes" / "review.md").read_text(encoding="utf-8")
    markers = set(re.findall(r"`(Changes requested in a [^`]*)`", source))
    assert len(markers) == 1, markers
    portable = gen_agent_skills.build(skills_dir)[Path("steer-work/modes/review.md")]
    assert set(re.findall(r"`(Changes requested in a [^`]*)`", portable)) == markers


def test_helper_commands_run_from_a_local_copy_never_a_url(tmp_path: Path):
    """#721: `sh "https://..."` is a missing file on every surface."""
    _skill(
        tmp_path,
        "sync",
        "name: sync\ndescription: Sync.",
        'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-spine-state.sh"`.',
    )
    d = _skill(tmp_path, "questions", "name: questions\ndescription: Q.", "See LEGACY.md.")
    (d / "LEGACY.md").write_text(
        'python3 "${CLAUDE_PLUGIN_ROOT}/scripts/x.py" --apply\n', encoding="utf-8"
    )
    _skill(
        tmp_path,
        "spec",
        "name: spec\ndescription: S.",
        "Read `${CLAUDE_PLUGIN_ROOT}/templates/spec/intent.md`.",
    )
    tree = gen_agent_skills.build(tmp_path)
    sync = tree[Path("steer-sync/SKILL.md")]
    assert 'sh "${STEER_PLUGIN_ROOT}/scripts/scan-spine-state.sh"' in sync
    assert gen_agent_skills.HELPER_NOTE in sync
    # A helper invoked only from a supporting file still puts the note in SKILL.md.
    assert 'python3 "${STEER_PLUGIN_ROOT}/scripts/x.py"' in tree[Path("steer-questions/LEGACY.md")]
    assert gen_agent_skills.HELPER_NOTE in tree[Path("steer-questions/SKILL.md")]
    # A skill with no helper command gets no note, and a read stays a URL.
    spec = tree[Path("steer-spec/SKILL.md")]
    assert gen_agent_skills.HELPER_NOTE not in spec
    assert f"{gen_agent_skills.RAW_BASE}/templates/spec/intent.md" in spec
    for text in tree.values():
        assert not re.search(r"\b(?:sh|python3) \"?https?://", text)


def test_quoted_plugin_paths_in_commands_stay_local(tmp_path: Path):
    """A helper's file argument, or a plugin dir handed to grep/find, is a path too."""
    _skill(
        tmp_path,
        "build",
        "name: build\ndescription: B.",
        """\
        ```sh
        sh "${CLAUDE_PLUGIN_ROOT}/scripts/template-reconcile.sh" \\
          spec/BUILD-STATUS.md "${CLAUDE_PLUGIN_ROOT}/templates/spec/build-status.md"
        grep -rl x "${CLAUDE_PLUGIN_ROOT}/hooks"
        find "${CLAUDE_PLUGIN_ROOT}" -type f
        ```
        Template: `${CLAUDE_PLUGIN_ROOT}/templates/spec/build-status.md`.
        """,
    )
    build = gen_agent_skills.build(tmp_path)[Path("steer-build/SKILL.md")]
    assert '"${STEER_PLUGIN_ROOT}/templates/spec/build-status.md"' in build
    assert 'grep -rl x "${STEER_PLUGIN_ROOT}/hooks"' in build
    assert 'find "${STEER_PLUGIN_ROOT}" -type f' in build
    assert gen_agent_skills.HELPER_NOTE in build
    # Unquoted prose still links to the public repo.
    assert f"`{gen_agent_skills.RAW_BASE}/templates/spec/build-status.md`" in build
    assert not re.search(r"\"https?://", build)


def _resolve(cwd: Path, **env: str) -> str:
    base = {"PATH": os.environ["PATH"], "HOME": str(cwd / "home"), **env}
    result = subprocess.run(
        ["sh", "-c", gen_agent_skills.HELPER_RESOLVE],
        cwd=cwd,
        env=base,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == (0 if result.stdout else 1), result.stderr
    return result.stdout.strip()


def _steer_copy(root: Path) -> Path:
    (root / "hooks/lib").mkdir(parents=True)
    (root / "hooks/lib/repo-root.sh").write_text("", encoding="utf-8")
    return root.resolve()


def test_helper_probe_finds_the_copilot_install_with_the_variable_unset(tmp_path: Path):
    """#993: Copilot CLI exports no plugin root, so the note must find the install."""
    home = tmp_path / "copilot"
    plugin = _steer_copy(home / "installed-plugins/e22-plugins/steer")
    assert gen_agent_skills.HELPER_RESOLVE in gen_agent_skills.HELPER_NOTE
    assert _resolve(tmp_path, COPILOT_HOME=str(home)) == str(plugin)
    default = _steer_copy(tmp_path / "home/.copilot/installed-plugins/e22-plugins/steer")
    assert _resolve(tmp_path) == str(default)


def test_helper_probe_prefers_the_variable_and_prints_nothing_without_a_copy(tmp_path: Path):
    assert _resolve(tmp_path) == ""
    (tmp_path / "decoy/scripts").mkdir(parents=True)
    assert _resolve(tmp_path, STEER_PLUGIN_ROOT=str(tmp_path / "decoy")) == ""
    explicit = _steer_copy(tmp_path / "mine")
    _steer_copy(tmp_path / "home/.copilot/installed-plugins/e22-plugins/steer")
    assert _resolve(tmp_path, STEER_PLUGIN_ROOT=str(explicit)) == str(explicit)
    checkout = _steer_copy(tmp_path / "repo/plugins/steer")
    assert _resolve(tmp_path / "repo", HOME=str(tmp_path / "nohome")) == str(checkout)


def test_helper_probe_prefers_the_official_marketplace_and_ignores_cdpath(tmp_path: Path):
    installs = tmp_path / "home/.copilot/installed-plugins"
    _steer_copy(installs / "e22-plugins-dev/steer")
    official = _steer_copy(installs / "e22-plugins/steer")
    assert _resolve(tmp_path, STEER_PLUGIN_ROOT="") == str(official)
    elsewhere = tmp_path / "elsewhere"
    _steer_copy(elsewhere / "plugins/steer")
    checkout = _steer_copy(tmp_path / "repo/plugins/steer")
    got = _resolve(tmp_path / "repo", HOME=str(tmp_path / "nohome"), CDPATH=str(elsewhere))
    assert got == str(checkout)


def test_the_documented_invocation_runs_the_helper(tmp_path: Path):
    """#993 review: a `VAR=x sh "${VAR}/..."` prefix expands before it assigns."""
    plugin = _steer_copy(tmp_path / "home/.copilot/installed-plugins/e22-plugins/steer")
    (plugin / "scripts").mkdir()
    (plugin / "scripts/hello.sh").write_text("echo ran\n", encoding="utf-8")
    path = _resolve(tmp_path)
    assert gen_agent_skills.HELPER_ASSIGN in gen_agent_skills.HELPER_NOTE
    command = gen_agent_skills.HELPER_ASSIGN.replace("<path>", path)
    command += f'sh "{gen_agent_skills.HELPER_VAR}/scripts/hello.sh"'
    env = {"PATH": os.environ["PATH"]}
    result = subprocess.run(["sh", "-c", command], env=env, capture_output=True, text=True)
    assert result.stdout == "ran\n", result.stderr


def test_root_resolve_note_is_dropped_from_the_portable_render(tmp_path: Path):
    # The note tells Claude Code to write in the path it filled in; the portable
    # tree has its own helper note, and a bare root reference would become a URL.
    note = gen_agent_skills.ROOT_RESOLVE_NOTE
    _skill(tmp_path, "work", "name: work\ndescription: Do work.", f"# Work\n\n{note}\n\nBody.")
    _skill(tmp_path, "last", "name: last\ndescription: Note last.", f"# Last\n\nBody.\n\n{note}")
    tree = gen_agent_skills.build(tmp_path)
    for name in ("work", "last"):
        out = tree[Path(f"steer-{name}/SKILL.md")]
        assert "Helper calls outside this file" not in out, name
        assert "Body." in out
