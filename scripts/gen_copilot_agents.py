#!/usr/bin/env python3
"""Generate GitHub Copilot custom-agent artifacts from steer's subagents.

steer's subagents live at ``plugins/steer/agents/<name>.md`` and reach Claude
Code as plugin-scoped subagents (spawned by ``/steer:audit``
and ``/steer:work --reviewed``). GitHub Copilot has a native analog -
**custom agents** (``.github/agents/<name>.agent.md`` in VS Code, formerly "custom
chat modes"/``.chatmode.md``; the CLI loads the same files from the plugin, named
by its Copilot manifest), selectable in the Chat agent picker and invocable as
subagents. This script ports each steer subagent into that format so a Copilot
teammate gets the same specialized, tool-restricted worker (e.g. the read-only
``steer-reviewer``) rather than only the always-on standards.

It renders one artifact per subagent into
``plugins/steer/templates/github/agents/<name>.agent.md`` - the committed files
``/steer:init`` / ``/steer:adopt`` install into a consumer repo's
``.github/agents/``. The single source of truth stays the ``agents/*.md`` files;
``check_copilot_agents.py`` fails the build if a committed artifact drifts.

Claude tool names (``Read``/``Grep``/``Glob``/``Bash``/``Edit``/``Write``) do not
exist in VS Code, so the subagent's ``tools`` frontmatter is mapped to Copilot's
built-in tool *set names* (a read-only agent maps to ``read``/``search`` with no
``edit``/``execute`` sets). ``model: inherit`` maps to omitting ``model``
(the agent inherits the picker's model).

Run from the repo root::

    uv run python scripts/gen_copilot_agents.py            # list what would be written
    uv run python scripts/gen_copilot_agents.py --write    # write the artifacts
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

import yaml

AGENTS_DIR = Path("plugins/steer/agents")
OUT_DIR = Path("plugins/steer/templates/github/agents")

# Map each Claude subagent tool to the equivalent VS Code Copilot built-in tool
# set.
_CLAUDE_MODEL_ALIASES = {"inherit", "sonnet", "opus", "haiku", "fable"}

_TOOL_MAP: dict[str, list[str]] = {
    "Read": ["read"],
    "Grep": ["search"],
    "Glob": ["search"],
    "LS": ["search"],
    "Edit": ["edit"],
    "Write": ["edit"],
    "MultiEdit": ["edit"],
    "Bash": ["execute"],
}


def _parse_frontmatter(text: str) -> tuple[dict | None, str]:
    """Return (frontmatter mapping or None, body-after-frontmatter)."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return None, text
    for idx in range(1, len(lines)):
        if lines[idx].strip() == "---":
            try:
                data = yaml.safe_load("\n".join(lines[1:idx]))
            except yaml.YAMLError:
                return None, text
            body = "\n".join(lines[idx + 1 :])
            return (data if isinstance(data, dict) else None), body
    return None, text


def _copilot_tools(claude_tools: str) -> list[str]:
    """Translate a Claude ``tools:`` value into Copilot built-in tool set names."""
    out: list[str] = []
    for raw in str(claude_tools).split(","):
        tool = raw.strip()
        for mapped in _TOOL_MAP.get(tool, []):
            if mapped not in out:
                out.append(mapped)
    return out


def iter_agents(agents_dir: Path) -> list[tuple[str, dict, str]]:
    """Return (name, frontmatter, body) for every subagent, name-sorted."""
    out: list[tuple[str, dict, str]] = []
    if not agents_dir.is_dir():
        return out
    for agent_md in sorted(agents_dir.glob("*.md")):
        fm, body = _parse_frontmatter(agent_md.read_text(encoding="utf-8"))
        if not fm or not fm.get("name"):
            continue
        out.append((str(fm["name"]), fm, body))
    return out


def _emitted_prompt_names() -> frozenset[str]:
    """Skill names a `/steer-<name>` slash-command actually resolves to.

    Every skill now ships to `.agents/skills/steer-<name>/`, but the
    `user-invocable: false` gateways (`spec-scaffold`, `tracker-sync`) keep that
    field in the portable copy - so an agent still never offers them as a typed
    command, and a rewritten ref to one would assert something the user cannot
    type. They stay excluded for that reason, not because the file is missing.
    """
    skills_dir = Path("plugins/steer/skills")
    names: set[str] = set()
    if not skills_dir.is_dir():
        return frozenset()
    for skill_dir in sorted(p for p in skills_dir.glob("*") if p.is_dir()):
        skill_md = skill_dir / "SKILL.md"
        if not skill_md.is_file():
            continue
        fm, _ = _parse_frontmatter(skill_md.read_text(encoding="utf-8"))
        if not fm or not fm.get("name") or fm.get("user-invocable") is False:
            continue
        names.add(str(fm["name"]))
    return frozenset(names)


def _to_copilot_refs(text: str, emitted: frozenset[str]) -> str:
    """Rewrite `/steer:<skill>` -> `/steer-<skill>`, but only where that resolves."""

    def _sub(m: re.Match[str]) -> str:
        return f"/steer-{m.group(1)}" if m.group(1) in emitted else m.group(0)

    return re.sub(r"/steer:([a-z][a-z0-9-]*)", _sub, text)


def render_agent(name: str, fm: dict, body: str) -> str:
    """Render one Copilot custom-agent artifact from a steer subagent."""
    # Rewrite `/steer:<skill>` -> `/steer-<skill>` in the description too, not just
    # the body: the description is what Copilot's agent picker shows, and this file
    # carries no `/steer:` -> `/steer-` mapping preamble. Scoped to emitted names for
    # the same reason `gen_agent_skills.py` is - an unscoped rewrite would ship a
    # dangling `/steer-tracker-sync` the moment an agent references a gateway.
    emitted = _emitted_prompt_names()
    description = _to_copilot_refs(
        " ".join(str(fm.get("description", "")).split()).strip(), emitted
    )

    front: dict[str, object] = {"description": description}
    tools = _copilot_tools(fm.get("tools", "")) if fm.get("tools") else []
    if tools:
        front["tools"] = tools
    model = str(fm.get("model", "")).strip()
    # Claude aliases name no Copilot model; omitting `model` uses the picker's.
    if model and model not in _CLAUDE_MODEL_ALIASES:
        front["model"] = model

    front_yaml = yaml.safe_dump(
        front,
        default_flow_style=False,
        sort_keys=False,
        allow_unicode=True,
        width=10**9,
    ).rstrip("\n")

    # `/steer:sync` (colon), deliberately NOT rewritten: the refresh is a verbatim
    # re-copy from ${CLAUDE_PLUGIN_ROOT}, which VS Code does not have, so this names
    # an action taken from Claude Code rather than a command this reader types.
    header = (
        f"<!-- Generated from the steer plugin's agents/{name}.md - do not edit by "
        f"hand. Refresh with /steer:setup sync from Claude Code in a managed repo, or mise "
        f"run gen:copilot in the plugin repo. -->"
    )

    # The source body is Claude-oriented; rewrite /steer:<skill> references to the
    # /steer-<skill> prompt-file names Copilot surfaces in VS Code so cross-links
    # resolve. The tool-name prose ("Read, Grep, Glob") stays descriptive of the
    # read-only intent; the frontmatter `tools` is what actually constrains Copilot.
    ported = _to_copilot_refs(body, emitted).strip()

    claude_tools = [t.strip() for t in str(fm.get("tools", "")).split(",") if t.strip()]
    read_only = "" if {"edit", "execute"} & set(tools) else " (read-only)"
    tools_note = (
        f" On Copilot its tools are {', '.join(f'`{t}`' for t in tools)}{read_only} -"
        f" the Claude tool names in the body below"
        f" ({'/'.join(f'`{t}`' for t in claude_tools)}) map to these."
        if tools
        else ""
    )
    preamble = (
        "This is the GitHub Copilot (CLI and VS Code) port of steer's "
        f"`{name}` subagent. Select it from the agent picker, or a "
        "delegating `/steer-*` skill (`/steer:*` on the CLI) will hand it work. Apply "
        "the org engineering standards already loaded from "
        f"`.github/copilot-instructions.md`.{tools_note}"
    )

    # Frontmatter must open the file: Copilot parses none behind a leading comment.
    return f"---\n{front_yaml}\n---\n{header}\n\n{preamble}\n\n{ported}\n"


def render_all(agents_dir: Path = AGENTS_DIR) -> dict[str, str]:
    """Return {artifact_filename: rendered_text} for every subagent."""
    return {
        f"{name}.agent.md": render_agent(name, fm, body)
        for name, fm, body in iter_agents(agents_dir)
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Generate the Copilot custom-agent artifacts.")
    parser.add_argument(
        "--write",
        action="store_true",
        help=f"Write the artifacts to {OUT_DIR} (default: list filenames to stdout).",
    )
    parser.add_argument(
        "--agents-dir",
        type=Path,
        default=AGENTS_DIR,
        help=f"Subagents directory to render (default: {AGENTS_DIR}).",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=OUT_DIR,
        help=f"Output directory when --write is set (default: {OUT_DIR}).",
    )
    args = parser.parse_args(argv)

    if not args.agents_dir.is_dir():
        print(f"gen_copilot_agents: agents dir not found: {args.agents_dir}", file=sys.stderr)
        return 1

    artifacts = render_all(args.agents_dir)
    if not artifacts:
        print(f"gen_copilot_agents: no subagents in {args.agents_dir}", file=sys.stderr)
        return 1

    if args.write:
        args.out_dir.mkdir(parents=True, exist_ok=True)
        # Prune stale artifacts (a subagent renamed/removed) so the committed set
        # always matches the current subagents exactly.
        keep = set(artifacts)
        for existing in args.out_dir.glob("*.agent.md"):
            if existing.name not in keep:
                existing.unlink()
        for filename, text in artifacts.items():
            (args.out_dir / filename).write_text(text, encoding="utf-8")
        print(f"gen_copilot_agents: wrote {len(artifacts)} agent file(s) to {args.out_dir}")
    else:
        for filename in artifacts:
            print(filename)
    return 0


if __name__ == "__main__":
    sys.exit(main())
