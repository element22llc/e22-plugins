#!/usr/bin/env python3
"""Standards-consistency checks for the steer plugin.

Complements ``check_plugin.py`` (frontmatter/links/placeholders hygiene) with the
*semantic* contracts introduced by the audit-mitigation work:

1. when_to_use passes a restricted-grammar formatting check (NOT a YAML parse):
   folded ``>-`` or a double-quoted scalar; bare single-quotes wrapping inner
   quotes are flagged.
2. Bidirectional declared-mode check: each multi-mode skill's
   ``<!-- steer:modes ... -->`` marker agrees with its argument-hint subcommands,
   the modes documented in its body, and every cross-skill mode reference.
3. ``commands/`` is absent/empty (the shims were removed); skill names are unique.
4. Every ``/steer:<skill>`` slash reference resolves to a real skill (no phantom
   skill), and no stale ``/e22-*`` reference survives the rebrand. This one check
   also scans **root markdown** (see ``ROOT_MD_EXCLUDE``), which ships nothing but
   is read by every contributor - the asymmetry where `README.md` could keep
   slash-prefixed legacy tokens that shipped files contort their prose to avoid.
   Prose whose whole point is to show the old form opts out with
   ``<!-- steer-legacy-ok -->`` (see ``LEGACY_OK_MARKER``).
5. Every Status:/question-field/marker/next-action token in rules, skills,
   templates, and active fixtures is a member of ``enums.registry``; ENUMS.md
   agrees with the registry; the deprecated "Required before production" category
   appears nowhere.
6. MANIFEST.md install-map sources exist, and every file under scaffold/ is
   declared in the map (reverse coverage). NOTE: migration-ledger targets are
   **not** machine-checked - MIGRATIONS.md entries are prose (a rename's source
   must be absent and its destination present, expressed as `git mv` plus greps),
   which no reliable parser extracts; they are verified in review instead. Do not
   read this check as covering them.
7. README skill inventory matches the skills on disk.
8. Cross-field invariants (registry internal consistency; approval-evidence
   fields present in the intent template).
9. Installed payload (templates/scaffold, templates/spec, templates/reference)
   carries no org-specific brand - the scaffold stays client-agnostic.
10. Hand-maintained rule/skill enumerations (CLAUDE.md skills block, the
    ``standards`` skill's rule list, CROSS-SURFACE.md's rule count + SessionStart
    hook roster) stay in sync with what's actually on disk - so a new rule/skill
    can't silently desync the docs the way it did before this guard existed.
11. A skill that is ``user-invocable: false`` is never presented to a human as a
    bare imperative (``Run /steer:X``) in a user-facing surface (SessionStart hook
    notices, installed scaffold/spec docs) - typing it is rejected by the harness,
    so such surfaces must route to a callable front door or attribute it to Claude.
12. A skill that invokes a bundled plugin helper script (``scripts/*.sh|*.py`` via
    ``sh``/``bash``/``python[3]``/``uv run``, in SKILL.md *or* a factored-out body
    like PROCEDURE.md) pre-authorizes that script in its ``allowed-tools`` -
    otherwise ``/steer:<skill>`` prompts the user on every run (the prompt-spam
    class from issue #266). Scoped to the plugin-script family, the one command
    family whose mere mention is unambiguously an execution (the mise/git/gh/pnpm
    families are prose-heavy - a read-only skill *names* ``mise run dev:setup`` as
    the contract it verifies without ever running it - so they can't be classified
    mechanically without false positives).
13. The **workspace** scaffold's ``mise.toml`` defines only ``ws:``-prefixed tasks
    (plus a small allowlist of names it shares byte-identically with the core
    scaffold), every cross-boundary ``depends`` entry uses one of those names, and
    the commented ``monorepo_root`` line stays above ``[settings]``. Members are
    cloned INSIDE the workspace and mise loads every ancestor config, so this file
    is loaded in every member: an unprefixed task name silently shadows any member
    that does not define it (issue #415 - an unprefixed ``dev`` made ``mise run
    dev`` in a member boot the whole product; an unprefixed ``docker:clean`` in a
    compose-less member dropped every member's volumes), and ``monorepo_root``
    under ``[settings]`` is an unknown field mise ignores, so monorepo mode never
    turns on.

14. Every ``user-invocable: false`` skill has exactly one declared way in: a front
    door's ``<!-- steer:modes ... -->`` marker names it (annotated ``mode=owner``
    where the mode reads by function, as `capabilities=help`), or it is in one of
    two enumerated classes - a gateway an owning skill calls mid-procedure, or a
    skill an always-on rule names. Hiding a skill is one frontmatter line; giving it
    a way in is prose somewhere else, so without this the v7 seven-skill surface can
    strand one silently. The rule-reached set is also cross-checked against
    ``MODEL_ONLY`` in ``scan-invocations.sh``, the same fact in a second file.

15. No fenced shell block in a skill or reference doc passes an unquoted ``*`` or
    ``?`` glob. The agent runs these in the user's shell, and zsh's default
    ``nomatch`` aborts a command whose glob matches nothing (the whole script, for
    a special builtin like ``set --``), so a check reads clean or a step errors
    where sh and bash would not (#1034, #937). Inline code spans are not scanned:
    prose names glob patterns far more often than it runs them.

16. Every front door - a user-invocable skill that runs inline, other than
    ``standards`` itself - carries ``RULES_FIRST_NOTE``. A session whose hooks
    stopped (an idle auto compaction, #1023) or never run still loads skills, so
    the door that starts the work is where missing rules get noticed.

17. ``MID_RUN_SKILLS`` - skills a rule or a writing skill sends the model to
    while edits are still to come - declare no ``Edit`` or ``Write`` in
    ``disallowed-tools``. A subagent keeps a skill's disallowed tools for its
    whole run, so loading one strands the work it was implementing (#1079).

Usage::

    uv run python scripts/check_standards.py

Exit status is 0 when clean, 1 when any check fails.
"""

from __future__ import annotations

import fnmatch
import json
import re
import sys
import tomllib
from pathlib import Path

from check_plugin import PLUGIN_ROOT, parse_frontmatter
from gen_agent_skills import RAW_BASE, ROOT_RESOLVE_NOTE

REGISTRY_PATH = PLUGIN_ROOT / "templates/reference/enums.registry"
ENUMS_MD_PATH = PLUGIN_ROOT / "templates/reference/ENUMS.md"
ISSUE_WORKFLOW_PATH = PLUGIN_ROOT / "templates/reference/ISSUE-WORKFLOW.md"
SKILLS_DIR = PLUGIN_ROOT / "skills"
RULES_DIR = PLUGIN_ROOT / "rules"
HOOKS_JSON = PLUGIN_ROOT / "hooks/hooks.json"
README = Path("README.md")
CLAUDE_MD = Path("CLAUDE.md")
CROSS_SURFACE = Path("CROSS-SURFACE.md")

# Dirs whose markdown is scanned for tokens / command refs.
SCAN_DIRS = ["rules", "skills", "templates"]

# Root markdown is scanned by the *command-ref* check only (check 4), not by the
# token-membership checks - those are about the shipped enum contract, which root
# prose is not party to. Scanning it at all closes a real asymmetry: shipped files
# contort their prose to satisfy the stale-`/e22-*` guard while root files, which
# every contributor reads first, were never checked.
#
# CHANGELOG.md is exempt: it is a historical record whose older entries
# legitimately name the pre-rebrand skills, and it is generated by
# `changie merge` from `.changes/`, so a gate demanding edits to it would demand
# edits the next merge discards. Entry wording is reviewed at fragment time.
ROOT_MD_EXCLUDE = {"CHANGELOG.md"}

# Opt-out for prose whose whole point is to show the pre-rebrand form - a
# migration note is *less* useful without the old token. Section-scoped: the
# marker exempts the stale-token check from where it appears until the next
# Markdown heading, so it can't silently widen past the section that needs it.
# It does NOT exempt the `/steer:<skill>` resolution check - a phantom skill is a
# defect in any prose, historical or not.
LEGACY_OK_MARKER = "<!-- steer-legacy-ok -->"

# `default` denotes the no-subcommand invocation; it never appears as an
# argument-hint keyword or a documented section, so it is exempt from the
# "declared mode must be documented" direction.
EXEMPT_MODES = {"default"}


def skill_names() -> set[str]:
    return {d.name for d in SKILLS_DIR.iterdir() if (d / "SKILL.md").is_file()}


def load_registry(errors: list[str]) -> dict[str, list[str]]:
    reg: dict[str, list[str]] = {}
    if not REGISTRY_PATH.is_file():
        errors.append(f"{REGISTRY_PATH}: missing enum registry")
        return reg
    for lineno, raw in enumerate(REGISTRY_PATH.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            errors.append(f"{REGISTRY_PATH}:{lineno}: not a key=value line: {raw!r}")
            continue
        key, _, val = line.partition("=")
        reg[key.strip()] = [v.strip() for v in val.split("|") if v.strip()]
    return reg


def _iter_md(dirs: list[str]):
    for d in dirs:
        base = PLUGIN_ROOT / d
        if base.is_dir():
            yield from sorted(base.rglob("*.md"))


def _iter_root_md():
    """Repo-root markdown - ships nothing, but every contributor reads it."""
    for p in sorted(Path().glob("*.md")):
        if p.name not in ROOT_MD_EXCLUDE:
            yield p


# --- check 1: when_to_use formatting (restricted grammar, not a YAML parse) ---


def check_when_to_use_format(errors: list[str]) -> None:
    for skill_md in sorted(SKILLS_DIR.rglob("SKILL.md")):
        lines = skill_md.read_text(encoding="utf-8").splitlines()
        for i, line in enumerate(lines):
            m = re.match(r"^when_to_use:\s*(.*)$", line)
            if not m:
                continue
            val = m.group(1).rstrip()
            # Formatting check, NOT a YAML parse. Flag only genuinely fragile
            # forms: a single-quoted scalar with an inner single-quote, or a
            # double-quoted scalar that is not closed. A plain bare scalar
            # (including internal apostrophes - legal in YAML) and a folded/literal
            # block scalar are fine.
            ok = True
            if val.startswith("'"):
                ok = val.count("'") == 2 and val.endswith("'")  # no inner quote
            elif val.startswith('"'):
                ok = len(val) >= 2 and val.endswith('"')
            if not ok:
                errors.append(
                    f"{skill_md}:{i + 1}: when_to_use is a fragile quoted scalar "
                    f"(single-quoted with inner quote, or unclosed) - use a folded "
                    f"(>-) or double-quoted scalar"
                )
            break


# --- check 2: bidirectional declared-mode markers ---

_MODE_MARKER_RE = re.compile(r"<!--\s*steer:modes\s+([a-z0-9,_=-]+)\s*-->")
_HINT_RE = re.compile(r'^argument-hint:\s*"(.*)"\s*$', re.MULTILINE)
# a code-span reference to a namespaced skill, capturing an optional trailing
# bare keyword (the mode) inside the same span.
_REF_RE = re.compile(r"`/steer:([a-z][a-z-]*)((?:\s+[^`]*)?)`")


def _parse_modes(csv: str) -> dict[str, str]:
    """Marker payload -> {mode: owning skill}.

    A mode named after the skill it enters (`init`) owns itself; one named after
    what it *does* (`capabilities`, `feature`) annotates its owner explicitly
    (`capabilities=help`). Without the annotation the reachability check in
    check 14 would fail on exactly the two absorptions whose mode was renamed to
    read well, and reading the delegation prose instead would make a
    machine-readable marker depend on a sentence.
    """
    modes: dict[str, str] = {}
    for tok in csv.split(","):
        tok = tok.strip()
        if not tok:
            continue
        mode, _, owner = tok.partition("=")
        modes[mode] = owner or mode
    return modes


def _is_subcommand_leading(hint: str) -> bool:
    """True if the hint's first bracket group is entirely bare keyword
    subcommands (no positional placeholder like feature-id, no `<op>`)."""
    m = re.match(r"\s*\[([^\]]*)\]", hint)
    if not m:
        return False
    for tok in m.group(1).split("|"):
        tok = tok.strip()
        if not re.fullmatch(r"[a-z][a-z-]+", tok) or tok.endswith("-id") or tok == "idea":
            return False
    return True


def _hint_subcommands(hint: str) -> set[str]:
    """Bare keyword subcommands from an argument-hint (excluding placeholders)."""
    subs: set[str] = set()
    for tok in re.split(r"[|\[\]]", hint):
        tok = tok.strip()
        if not tok:
            continue
        # placeholders: anything with a space, <...>, #, --flag, ellipsis, or a
        # trailing -id (feature-id) / known arg words.
        if " " in tok:
            # only "verb <arg>" forms are subcommands (e.g. `approve <feature-id>`,
            # `issue <op>`); free-text placeholders like "idea or product
            # description" are not.
            first = tok.split()[0]
            if "<" in tok and re.fullmatch(r"[a-z][a-z-]+", first) and not first.endswith("-id"):
                subs.add(first)
            continue
        if (
            "<" in tok
            or "#" in tok
            or tok.startswith("--")
            or "..." in tok
            or tok.endswith("-id")
            or tok in {"idea", "report"}
        ):
            continue
        if re.fullmatch(r"[a-z][a-z-]+", tok):
            subs.add(tok)
    return subs


def check_mode_markers(errors: list[str], skills: set[str]) -> None:
    declared: dict[str, set[str]] = {}
    # Local, not module-level: repeat run_checks() calls in one process (the
    # unit-test pattern) must not carry stale entries between runs.
    subcommand_leading: set[str] = set()
    for skill_md in sorted(SKILLS_DIR.rglob("SKILL.md")):
        name = skill_md.parent.name
        text = skill_md.read_text(encoding="utf-8")
        marker = _MODE_MARKER_RE.search(text)
        hint_m = _HINT_RE.search(text)
        hint_subs = _hint_subcommands(hint_m.group(1)) if hint_m else set()
        if not marker:
            # No marker: a skill with subcommand keywords in its hint must declare them.
            if hint_subs:
                errors.append(
                    f"{skill_md}: argument-hint has subcommands {sorted(hint_subs)} "
                    f"but no <!-- steer:modes ... --> marker"
                )
            continue
        modes = set(_parse_modes(marker.group(1)))
        declared[name] = modes
        body = text[marker.end() :]
        # direction A: argument-hint subcommands subset of declared
        for sub in sorted(hint_subs - modes):
            errors.append(
                f"{skill_md}: argument-hint subcommand '{sub}' not in declared "
                f"modes {sorted(modes)}"
            )
        # direction B: each declared mode (except default) appears in the body
        for mode in sorted(modes - EXEMPT_MODES):
            if not re.search(rf"\b{re.escape(mode)}\b", body):
                errors.append(
                    f"{skill_md}: declared mode '{mode}' is not documented in the skill body"
                )
        # Only skills whose every argument-hint alternative is a bare keyword
        # (no positional placeholder like feature-id, no `<op>` sublayer) can have
        # their cross-references mode-validated - otherwise a trailing token is
        # indistinguishable from a feature-id argument. work / issues
        # qualify; spec (positional) and tracker-sync (`issue <op>`) don't.
        if hint_m and _is_subcommand_leading(hint_m.group(1)):
            subcommand_leading.add(name)
    # direction C: cross-skill mode references against subcommand-leading skills
    for md in _iter_md(SCAN_DIRS):
        text = md.read_text(encoding="utf-8")
        for ref in _REF_RE.finditer(text):
            target, rest = ref.group(1), ref.group(2).strip()
            if target not in declared or target not in subcommand_leading or not rest:
                continue
            first = rest.split()[0]
            if not re.fullmatch(r"[a-z][a-z-]+", first):
                continue  # an arg like #N / --all
            if first not in declared[target]:
                errors.append(
                    f"{md}: reference '/steer:{target} {first}' uses a "
                    f"mode not declared by {target} {sorted(declared[target])}"
                )


# --- check 3: commands/ removed; skill names unique ---


def check_commands_gone(errors: list[str]) -> None:
    cmd_dir = PLUGIN_ROOT / "commands"
    if cmd_dir.is_dir() and any(cmd_dir.glob("*.md")):
        errors.append(f"{cmd_dir}: command shims must be removed (skills are namespaced)")


# --- check 4: command refs are namespaced and resolve ---

# Skill names dropped the distinctive ``e22-`` prefix in the rebrand, so a "bare"
# skill reference (e.g. ``/spec``) is now indistinguishable from the ``/spec``
# directory and ordinary path tokens - there is no reliable bare-ref check to make.
# Instead we (a) verify every ``/steer:<skill>`` resolves to a real skill, and
# (b) reject any stale ``/e22-*`` slash reference left over from before the rebrand.
_STALE_E22_RE = re.compile(r"(?<![A-Za-z0-9])/e22-[a-z][a-z-]*")


def check_command_refs(errors: list[str], skills: set[str]) -> None:
    ns_re = re.compile(r"/steer:([a-z][a-z-]*)")
    heading_re = re.compile(r"^#{1,6} ")
    for md in [*_iter_md(SCAN_DIRS), *_iter_root_md()]:
        text = md.read_text(encoding="utf-8")
        legacy_ok = False
        for i, line in enumerate(text.splitlines(), 1):
            # A heading closes any open opt-out, so the marker can never widen
            # past the section that declared it.
            if heading_re.match(line):
                legacy_ok = False
            if LEGACY_OK_MARKER in line:
                legacy_ok = True
                continue
            if not legacy_ok:
                for m in _STALE_E22_RE.finditer(line):
                    errors.append(
                        f"{md}:{i}: stale '{m.group(0)}' - rebrand to the '/steer:' "
                        f"namespace, or mark a deliberate historical reference with "
                        f"'{LEGACY_OK_MARKER}' in its section"
                    )
            for m in ns_re.finditer(line):
                if m.group(1) not in skills:
                    errors.append(f"{md}:{i}: '/steer:{m.group(1)}' does not resolve to a skill")


# --- check 5: token membership + ENUMS.md agreement ---

_DEPRECATED_NEXT_ACTION = re.compile(r"Required before production(?!\s+(?:release))")


def check_enums_md_agrees(errors: list[str], reg: dict[str, list[str]]) -> None:
    if not ENUMS_MD_PATH.is_file():
        errors.append(f"{ENUMS_MD_PATH}: missing")
        return
    md = ENUMS_MD_PATH.read_text(encoding="utf-8")
    for key, values in reg.items():
        for v in values:
            # each value must appear verbatim somewhere in the human docs
            if v not in md:
                errors.append(f"ENUMS.md: missing documentation for {key} value '{v}'")


def check_crosswalk(errors: list[str], reg: dict[str, list[str]]) -> None:
    """The published Status<->state crosswalk in ISSUE-WORKFLOW.md must cover every
    issue_state and every feature_status token, so it can't silently drift from the
    registry when a new state/status is added."""
    if not ISSUE_WORKFLOW_PATH.is_file():
        errors.append(f"{ISSUE_WORKFLOW_PATH}: missing")
        return
    text = ISSUE_WORKFLOW_PATH.read_text(encoding="utf-8")
    heading = "### Spec `Status:` <-> issue `steer:state` crosswalk"
    start = text.find(heading)
    if start == -1:
        errors.append(f"ISSUE-WORKFLOW.md: missing the '{heading}' crosswalk section")
        return
    # The crosswalk block runs from its heading to the next level-2 heading.
    rest = text[start + len(heading) :]
    end = rest.find("\n## ")
    block = rest if end == -1 else rest[:end]
    for token in reg.get("issue_state", []):
        if f"`{token}`" not in block:
            errors.append(f"ISSUE-WORKFLOW.md crosswalk: missing issue_state '{token}'")
    for token in reg.get("feature_status", []):
        if f"`{token}`" not in block:
            errors.append(f"ISSUE-WORKFLOW.md crosswalk: missing feature_status '{token}'")


def _strip_category(cell: str) -> str:
    cell = cell.split(" (")[0]
    cell = cell.split(" - ")[0]
    return cell.strip()


def check_token_membership(errors: list[str], reg: dict[str, list[str]]) -> None:
    fstat = set(reg.get("feature_status", []))
    adrstat = set(reg.get("adr_status", []))
    qstat = set(reg.get("question_status", []))
    qimp = set(reg.get("question_impact", []))
    qkind = set(reg.get("question_kind", []))
    rbef = set(reg.get("required_before", []))
    istate = set(reg.get("issue_state", []))
    isrc = set(reg.get("issue_source", []))
    ikind = set(reg.get("issue_kind", []))
    nact = set(reg.get("next_action", []))

    def tokens(value: str) -> list[str]:
        value = value.split("#")[0]  # drop inline comment
        return [t.strip() for t in re.split(r"[|/]", value) if t.strip()]

    for md in _iter_md(SCAN_DIRS):
        rel = md.relative_to(PLUGIN_ROOT)
        # managed-block fixtures are migration test data - they intentionally
        # carry legacy/unknown markers (e.g. a deprecated kind) and are exempt.
        if "fixtures/managed-block" in rel.as_posix():
            continue
        is_adr = md.name == "adr.md" or "decisions/" in rel.as_posix()
        text = md.read_text(encoding="utf-8")
        for i, line in enumerate(text.splitlines(), 1):
            loc = f"{rel}:{i}"
            m = re.match(r"^>\s*Status:\s*(.+)$", line)
            if m:
                if is_adr:
                    for t in tokens(m.group(1)):
                        if t.split()[0] not in adrstat:
                            errors.append(f"{loc}: ADR Status token '{t}' not in registry")
                else:
                    for t in tokens(m.group(1)):
                        if t not in fstat:
                            errors.append(f"{loc}: feature Status token '{t}' not in registry")
            m = re.match(r"^\s*-\s*status:\s*(.+)$", line)
            if m:
                for t in tokens(m.group(1)):
                    if t not in qstat:
                        errors.append(f"{loc}: question status token '{t}' not in registry")
            m = re.match(r"^\s*-\s*impact:\s*(.+)$", line)
            if m:
                for t in tokens(m.group(1)):
                    if t not in qimp:
                        errors.append(f"{loc}: question impact token '{t}' not in registry")
            m = re.match(r"^\s*-\s*kind:\s*(.+)$", line)
            if m:
                for t in tokens(m.group(1)):
                    if t not in qkind:
                        errors.append(f"{loc}: question kind token '{t}' not in registry")
            m = re.match(r"^\s*-\s*required_before:\s*(.+)$", line)
            if m:
                for t in tokens(m.group(1)):
                    if t not in rbef:
                        errors.append(f"{loc}: required_before token '{t}' not in registry")
            # `created:` is optional and a date, not an enum - when present it must
            # be YYYY-MM-DD so the staleness clock can read it (empty = unset).
            m = re.match(r"^\s*-\s*created:\s*(.*)$", line)
            if m:
                val = m.group(1).split("#")[0].strip()
                if val and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", val):
                    errors.append(f"{loc}: question created '{val}' is not a YYYY-MM-DD date")
            for key, vals in (
                ("steer:state", istate),
                ("steer:source", isrc),
                ("steer:kind", ikind),
            ):
                for mm in re.finditer(rf"{key}=([a-z-]+)", line):
                    if mm.group(1) not in vals:
                        errors.append(f"{loc}: {key} value '{mm.group(1)}' not in registry")
            if _DEPRECATED_NEXT_ACTION.search(line):
                errors.append(
                    f"{loc}: deprecated category 'Required before production' - use "
                    f"'Required before initial production' / 'next production release'"
                )
        # next-action category cells inside next-action tables
        for cell in _next_action_cells(text):
            base = _strip_category(cell)
            if base and not any(base == n or base.startswith(n) for n in nact):
                errors.append(f"{rel}: next-action category '{cell}' not in registry")


def _next_action_cells(text: str) -> list[str]:
    cells: list[str] = []
    in_section = False
    for line in text.splitlines():
        if re.match(r"^#+\s", line):
            in_section = bool(re.search(r"(?i)recommend.*next action", line))
        if in_section and line.strip().startswith("|") and line.count("|") >= 3:
            parts = [p.strip() for p in line.strip().strip("|").split("|")]
            if len(parts) >= 2:
                cat = parts[1]
                if cat and cat != "Category" and not set(cat) <= {"-", ":"}:
                    cells.append(cat)
    return cells


# --- check 6: MANIFEST sources exist (+ reverse coverage) ---


def check_manifest(errors: list[str]) -> None:
    manifest = PLUGIN_ROOT / "templates/scaffold/MANIFEST.md"
    if not manifest.is_file():
        return
    scaffold = PLUGIN_ROOT / "templates/scaffold"
    for i, line in enumerate(manifest.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip().startswith("|"):
            continue
        parts = [p.strip() for p in line.strip().strip("|").split("|")]
        if len(parts) < 2 or set(parts[0]) <= {"-", ":", " "} or parts[0] in {"Source", ""}:
            continue
        # Only the FIRST column lists bundled source paths; descriptions in later
        # columns legitimately mention files (pyproject.toml, config.yml) that are
        # not bundled here.
        for src in re.findall(r"`([^`]+)`", parts[0]):
            for one in re.split(r",\s*", src):
                one = one.strip()
                if not one or "*" in one or one.endswith("...") or one.endswith("/..."):
                    continue  # globs / described dirs
                if not (scaffold / one).exists():
                    errors.append(f"{manifest}:{i}: source '{one}' not found under scaffold/")


def check_manifest_reverse(errors: list[str]) -> None:
    """Reverse of check_manifest: every file physically under scaffold/ must be
    declared in the MANIFEST first column. Without this, a new bundled file
    omitted from the install-map passes CI silently and never gets installed."""
    manifest = PLUGIN_ROOT / "templates/scaffold/MANIFEST.md"
    scaffold = PLUGIN_ROOT / "templates/scaffold"
    if not manifest.is_file() or not scaffold.is_dir():
        return
    # Collect declared sources that resolve under scaffold/. Rows whose source
    # starts with `../` point at sibling template dirs (templates/spec,
    # templates/github), not files here, so they're irrelevant to this walk.
    # Keep globs and `...` dir markers - here they're matched against files, not
    # skipped as in the forward check.
    declared: list[str] = []
    for line in manifest.read_text(encoding="utf-8").splitlines():
        if not line.strip().startswith("|"):
            continue
        parts = [p.strip() for p in line.strip().strip("|").split("|")]
        if len(parts) < 2 or set(parts[0]) <= {"-", ":", " "}:
            continue
        for src in re.findall(r"`([^`]+)`", parts[0]):
            for one in re.split(r",\s*", src):
                one = one.strip()
                if one and not one.startswith("../"):
                    declared.append(one)

    def covered(rel: str) -> bool:
        for pat in declared:
            if rel == pat or fnmatch.fnmatch(rel, pat):
                return True
            if pat.endswith("..."):  # described dir, e.g. `infra/...`
                # removesuffix, not rstrip: the marker used to be a single ellipsis
                # character, where rstrip was exact. "..." is three characters, and
                # rstrip would strip any run of dots - including a legitimate one.
                prefix = pat.removesuffix("...").rstrip("/")
                if prefix and rel.startswith(prefix + "/"):
                    return True
        return False

    for path in sorted(scaffold.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(scaffold).as_posix()
        if rel == "MANIFEST.md":  # the map itself is not a payload file
            continue
        if not covered(rel):
            errors.append(
                f"{manifest}: scaffold file '{rel}' is not listed in the MANIFEST "
                "install-map - add a row so it gets installed"
            )


# --- check 7: README skill inventory matches skills on disk ---


def check_readme_inventory(errors: list[str], skills: set[str]) -> None:
    if not README.is_file():
        return
    text = README.read_text(encoding="utf-8")
    # whole-token match so spec is not satisfied by spec-scaffold
    missing = {s for s in skills if not re.search(rf"/steer:{re.escape(s)}(?![a-z-])", text)}
    if missing:
        errors.append(
            f"README.md: skill inventory missing {sorted(missing)} "
            f"(every skill should appear as /steer:<skill>)"
        )


# --- check 10: hand-maintained enumerations stay in sync with disk ---


# Whole-token boundary: the same guard used by check_readme_inventory so that,
# e.g., `spec` is not satisfied by `spec-scaffold`.
def _token_present(name: str, haystack: str) -> bool:
    return re.search(rf"(?<![a-z-]){re.escape(name)}(?![a-z-])", haystack) is not None


def _sessionstart_hook_basenames() -> set[str]:
    """Basenames of every SessionStart hook script *registered* in hooks.json.

    Registration only - the checks `session-checks.sh` orchestrates are not here.
    Use `_session_subchecks()` for those; the roster check asserts both.
    """
    data = json.loads(HOOKS_JSON.read_text(encoding="utf-8"))
    names: set[str] = set()
    for entry in data.get("hooks", {}).get("SessionStart", []):
        for hook in entry.get("hooks", []):
            for m in re.finditer(r"hooks/([a-z0-9-]+\.sh)", hook.get("command", "")):
                names.add(m.group(1))
    return names


def _session_subchecks() -> set[str]:
    """Basenames of the checks `session-checks.sh` sequences in its dispatch loop.

    hooks.json names only the orchestrator, so deriving the roster from it alone
    leaves every child ungated - and `session-checks.sh` instructs authors to add
    each new check to the CROSS-SURFACE.md roster, an instruction nothing enforced.
    Parsed from the `for _check in \\ ... ; do` list, the one place the roster lives.
    """
    orchestrator = PLUGIN_ROOT / "hooks/session-checks.sh"
    if not orchestrator.is_file():
        return set()
    text = orchestrator.read_text(encoding="utf-8")
    m = re.search(r"for\s+_check\s+in\s+(.*?);\s*do", text, re.DOTALL)
    if not m:
        return set()
    return set(re.findall(r"([a-z0-9-]+\.sh)", m.group(1)))


def check_enumeration_drift(errors: list[str], skills: set[str]) -> None:
    rules = {p.stem for p in RULES_DIR.glob("*.md")}

    # CLAUDE.md: the `skills/` layout comment must name every skill. Scope to the
    # block (skill names are common English words elsewhere in the file).
    if CLAUDE_MD.is_file():
        text = CLAUDE_MD.read_text(encoding="utf-8")
        m = re.search(r"skills/.*?\(no commands/", text, re.DOTALL)
        block = m.group(0) if m else ""
        missing = {s for s in skills if not _token_present(s, block)}
        if missing:
            errors.append(
                f"CLAUDE.md: Layout skills/ block missing {sorted(missing)} "
                f"(list every skill under plugins/steer/skills/)"
            )

    # NOTE: the /steer:standards skill no longer enumerates the rule filenames -
    # it instructs "read every *.md under rules/ in lexical order", which fully
    # specifies the behavior without a hand-maintained list to keep in sync (the
    # maintenance trap this check used to guard). See #276.

    # CROSS-SURFACE.md: rule count, skill count, skill buckets, and SessionStart
    # hook roster all match disk. The counts/roster are hand-maintained numbers in
    # an advisory strategy doc; only the mechanically-derivable facts are gated
    # here (the prose analysis stays a judgement call). See the section 5 bucket check
    # below for why the count alone is not enough.
    if CROSS_SURFACE.is_file():
        text = CROSS_SURFACE.read_text(encoding="utf-8")
        m = re.search(r"\((\d+) files\)", text)
        if m and int(m.group(1)) != len(rules):
            errors.append(
                f"CROSS-SURFACE.md: rule count says ({m.group(1)} files) "
                f"but rules/ has {len(rules)}"
            )
        skill_m = re.search(r"\*\*Skills\*\*\s*\((\d+)\)", text)
        if skill_m and int(skill_m.group(1)) != len(skills):
            errors.append(
                f"CROSS-SURFACE.md: skill count says ({skill_m.group(1)}) "
                f"but skills/ has {len(skills)}"
            )
        # section 5 support matrix sorts every skill into exactly one of two buckets.
        # A count check alone misses the case where the number is right but a
        # skill is in the wrong bucket or none, so partition the buckets against
        # disk: every skill named once, no bucket naming a non-skill, no overlap.
        buckets: dict[str, set[str]] = {}
        for label, pat in (
            ("PO-appropriate", r"\*\*PO-appropriate:\*\*(.*?)(?:\n- |\n\n)"),
            ("Engineer-oriented", r"\*\*Engineer-oriented[^:]*:\*\*(.*?)(?:\n- |\n\n)"),
        ):
            bm = re.search(pat, text, re.DOTALL)
            buckets[label] = set(re.findall(r"`([a-z][a-z-]*)`", bm.group(1))) if bm else set()
        listed = buckets["PO-appropriate"] | buckets["Engineer-oriented"]
        if listed:  # only enforce when the section 5 buckets are present
            unlisted = skills - listed
            unknown = listed - skills
            overlap = buckets["PO-appropriate"] & buckets["Engineer-oriented"]
            if unlisted:
                errors.append(
                    f"CROSS-SURFACE.md: section 5 skill buckets omit {sorted(unlisted)} "
                    f"(every skill must appear in exactly one bucket)"
                )
            if unknown:
                errors.append(
                    f"CROSS-SURFACE.md: section 5 skill buckets name non-skills "
                    f"{sorted(unknown)} (renamed or removed?)"
                )
            if overlap:
                errors.append(
                    f"CROSS-SURFACE.md: section 5 skill buckets list {sorted(overlap)} in "
                    f"both PO-appropriate and Engineer-oriented (pick one)"
                )
        missing_hooks = {h for h in _sessionstart_hook_basenames() if h not in text}
        if missing_hooks:
            errors.append(
                f"CROSS-SURFACE.md: SessionStart hook roster missing "
                f"{sorted(missing_hooks)} (registered in hooks.json)"
            )
        # The orchestrated sub-checks too: hooks.json names only session-checks.sh,
        # so without this every child is ungated and a seventh would land unnoticed.
        missing_subchecks = {h for h in _session_subchecks() if h not in text}
        if missing_subchecks:
            errors.append(
                f"CROSS-SURFACE.md: SessionStart hook roster missing "
                f"{sorted(missing_subchecks)} (orchestrated by session-checks.sh)"
            )


# --- check 8: cross-field invariants ---


def check_cross_field(errors: list[str], reg: dict[str, list[str]]) -> None:
    # registry internal consistency
    for term in ("done", "cancelled"):
        if term not in reg.get("issue_state", []):
            errors.append(f"enums.registry: issue_state must include '{term}'")
    if "cancelled" not in reg.get("question_status", []):
        errors.append("enums.registry: question_status must include 'cancelled'")
    # intent template carries structural approval evidence
    intent = PLUGIN_ROOT / "templates/spec/feature-intent.md"
    if intent.is_file():
        t = intent.read_text(encoding="utf-8")
        for field in ("> Approved by:", "> Approved at:"):
            if field not in t:
                errors.append(f"{intent}: missing approval-evidence field '{field}'")


# --- check 9: git-authorization + workflow-ownership coherence ---

# The contradictory "do not commit until approval" phrasing that Rule 45 (commit
# autonomy) forbids - init/adopt must not reintroduce it.
_NO_COMMIT_RE = re.compile(
    r"(?i)(nothing\s+(?:is\s+)?committed|commit\s+nothing|do\s+not\s+commit)"
    r"[^.\n]*until[^.\n]*approv"
)


def _inner_wildcard_allows(allow: set[str]) -> list[str]:
    """Bash allow entries that are bare, all-wildcard, or carry a ``*`` anywhere
    but a trailing ``:*`` / ``*``."""
    hits = []
    for entry in allow:
        if entry.strip() == "Bash":
            hits.append(entry)
            continue
        m = re.fullmatch(r"Bash\((.*)\)", entry.strip())
        if not m:
            continue
        inner = m.group(1)
        inner = (inner[:-2] if inner.endswith(":*") else inner.removesuffix("*")).strip()
        if not inner or "*" in inner:
            hits.append(entry)
    return hits


# Commands that run arbitrary input. An allow rule on one of these skips the
# auto-mode classifier for anything it is handed, so the scaffold leaves them
# with the classifier however hot the verb is. A rule matches a prefix and never
# sees later flags, so an interpreter, or a reader whose own flags write or
# execute (`sed -n 'w f'`, `rg --pre`, `git grep -O`, `sort --compress-program`),
# is banned with any arguments; a wrapper is banned only bare, since a named verb
# after it (`uv run pytest`) is the safe form.
_EXEC_ANY_ARGS = frozenset(
    {
        "awk",
        "bash",
        "env",
        "eval",
        "exec",
        "find",
        "git grep",
        "node",
        "perl",
        "python",
        "python3",
        "rg",
        "ruby",
        "sed",
        "sh",
        "sort",
        "timeout",
        "xargs",
        "zsh",
    }
)
_EXEC_WRAPPERS = frozenset(
    {
        "git -C",
        "mise exec",
        "npm exec",
        "npm run",
        "npx",
        "pnpm",
        "pnpm dlx",
        "pnpm exec",
        "pnpm run",
        "uv run",
        "uvx",
    }
)


def _arbitrary_exec_allows(allow: set[str]) -> list[str]:
    """Bash allow entries that hand an interpreter or wrapper arbitrary input."""
    hits = []
    for entry in allow:
        m = re.fullmatch(r"Bash\((.*)\)", entry.strip())
        if not m:
            continue
        inner = m.group(1)
        inner = (inner[:-2] if inner.endswith(":*") else inner.removesuffix("*")).strip()
        head = next((h for h in _EXEC_ANY_ARGS if inner == h or inner.startswith(h + " ")), None)
        if head or inner in _EXEC_WRAPPERS:
            hits.append(entry)
    return hits


GIT_RM_ASKS = (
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
)

# Each spelling of a forced push or a remote-branch delete. Without them the
# `Bash(git push origin:*)` allow runs the short flags and the two refspec forms
# (`+branch`, `:branch`) unprompted. `:**` because a rule ending in `:*` is a prefix.
GIT_PUSH_DENIES = (
    "Bash(git push*--force*)",
    "Bash(git push* -f*)",
    "Bash(git push* -uf*)",
    "Bash(git push*+*)",
    "Bash(git push*--delete*)",
    "Bash(git push* -d*)",
    "Bash(git push* :**)",
    "Bash(git push*--mirror*)",
)


def check_authorization(errors: list[str]) -> None:
    import json

    # 1. Rule 45 states the model: commit + push + PR-open autonomous, merge gated.
    rule = PLUGIN_ROOT / "rules/45-delivery.md"
    if not rule.is_file():
        errors.append(f"{rule}: commit-autonomy rule is missing")
    else:
        # Collapse whitespace so the invariant phrases survive markdown reflow.
        t = " ".join(rule.read_text(encoding="utf-8").split())
        if "Commit without asking" not in t:
            errors.append(f"{rule}: must state 'Commit without asking' (commit autonomy)")
        if "Merging the PR is the one step that waits for the dev" not in t:
            errors.append(
                f"{rule}: must state the merge gate - 'Merging the PR is the one step "
                f"that waits for the dev' (two-state delivery autonomy)"
            )
        if "Merge and deploy stay" not in t:
            errors.append(f"{rule}: must keep merge and deploy human-gated in every mode")
        if "propose opening the PR" in t:
            errors.append(
                f"{rule}: 'propose opening the PR' is the retired pre-push human "
                f"checkpoint - pushing and opening the PR are autonomous; the merge "
                f"review is the gate"
            )

    # 2. init/adopt prose must NOT contradict Rule 45.
    for rel in (
        "skills/init/SKILL.md",
        "skills/adopt/SKILL.md",
        "skills/adopt/PROCEDURE.md",
    ):
        p = PLUGIN_ROOT / rel
        if p.is_file() and _NO_COMMIT_RE.search(p.read_text(encoding="utf-8")):
            errors.append(
                f"{p}: contradicts Rule 45 - drop 'nothing committed until approval'; "
                f"commit, push, and the PR are autonomous, only the merge waits for the dev"
            )

    # 3. Scaffold settings enforce the gate: delivery (`git push`, `gh pr create`)
    #    is autonomous under `allow`; the merge (`gh pr merge`) stays under `ask`;
    #    commit stays autonomous.
    settings = PLUGIN_ROOT / "templates/scaffold/claude/settings.json"
    if settings.is_file():
        try:
            perms = json.loads(settings.read_text(encoding="utf-8")).get("permissions", {})
        except json.JSONDecodeError as exc:
            errors.append(f"{settings}: invalid JSON ({exc})")
            perms = {}
        allow = set(perms.get("allow", []))
        ask = set(perms.get("ask", []))
        for delivery_op in ("Bash(git push)", "Bash(gh pr create:*)"):
            if delivery_op not in allow:
                errors.append(
                    f"{settings}: '{delivery_op}' must be under permissions.allow - "
                    f"push + PR-open are autonomous delivery (rule 45); the merge "
                    f"review is the human gate"
                )
            if delivery_op in ask:
                errors.append(
                    f"{settings}: '{delivery_op}' must not also sit under "
                    f"permissions.ask (ask outranks allow and would re-gate delivery)"
                )
        merge = "Bash(gh pr merge:*)"
        if merge in allow:
            errors.append(f"{settings}: '{merge}' must be under permissions.ask, not allow")
        if merge not in ask:
            errors.append(
                f"{settings}: '{merge}' must be listed under permissions.ask - the "
                f"merge is the one human delivery gate (rule 45)"
            )
        if "Bash(git commit:*)" not in allow:
            errors.append(f"{settings}: 'Bash(git commit:*)' should stay under permissions.allow")
        if "Bash(git rev-parse:*)" not in allow:
            errors.append(
                f"{settings}: 'Bash(git rev-parse:*)' should stay under permissions.allow "
                f"(read-only; steer machinery invokes it constantly - see issue #170)"
            )
        # Issue-first (rule 36) authorizes autonomous tracker-metadata writes on an
        # explicit implement/capture request. Some hosts' auto-mode classifiers block
        # an unprompted `gh issue create` as an external write, making the documented
        # find-or-create path unreachable - so the scaffold pre-authorizes the `gh`
        # tracker-metadata write verbs under `allow` (see issue #180). The merge
        # (`gh pr merge`) stays human-gated under `ask`; these are metadata only.
        #
        # The MCP write tools (`issue_write`/`sub_issue_write`) are NOT session-allowed:
        # a bare/ad-hoc MCP issue write is a prompt-injection-reachable escape a
        # consumer's security review flags, so the scaffold keeps them under `ask`
        # (#294). The governed autonomous path stays silent regardless - the
        # `/steer:tracker-sync` and `/steer:report` skills pre-authorize those tools in
        # their own `allowed-tools`, which grants them for the skill's turns even when
        # the session default prompts. The `gh issue` verbs above cover the CLI-first
        # find-or-create silently too. Read/dedup MCP tools (`issue_read`, `list`,
        # `search`, `add_issue_comment`) stay under `allow` so find-before-create is
        # silent. `gh api`/`gh api graphql` (a mutation vector for
        # fields/milestones/relationships) and delivery stay prompted by omission.
        autonomous_issue_ops = (
            # gh path - write verbs (#180) + dedup/capability reads
            "Bash(gh issue create:*)",
            "Bash(gh issue edit:*)",
            "Bash(gh issue comment:*)",
            "Bash(gh issue list:*)",
            "Bash(gh issue view:*)",
            "Bash(gh auth status:*)",
            # MCP-first path - read/dedup tools stay session-allowed. The hosted GitHub
            # MCP server consolidated the issue verbs: create_issue/update_issue ->
            # issue_write, get_issue -> issue_read, add_sub_issue -> sub_issue_write
            # (#264). The write tools (issue_write/sub_issue_write) sit under `ask`
            # (#294) and are re-granted per-skill via allowed-tools - see the forbidden
            # check below.
            "mcp__github__issue_read",
            "mcp__github__add_issue_comment",
            "mcp__github__list_issues",
            "mcp__github__search_issues",
            # The plugin's own server surfaces under the plugin-scoped name; the bare
            # names above match only a user-configured `github` server.
            "mcp__plugin_steer_github__issue_read",
            "mcp__plugin_steer_github__add_issue_comment",
            "mcp__plugin_steer_github__list_issues",
            "mcp__plugin_steer_github__search_issues",
        )
        for issue_op in autonomous_issue_ops:
            if issue_op not in allow:
                errors.append(
                    f"{settings}: '{issue_op}' should stay under permissions.allow "
                    f"(issue-first autonomous tracker-metadata path; host classifiers "
                    f"otherwise prompt on every find-or-create - see issue #180 and the "
                    f"MCP-first create path in /steer:tracker-sync)"
                )
        # Read-only inspection the skills run constantly (git status/diff/log/show,
        # gh pr/run/repo/label reads, the named verify tasks). These are non-mutating
        # and the read-heavy skills (/steer:next, /audit, /issues, /sync, /work, ...)
        # invoke them on every step - leaving them prompted made the whole experience
        # feel gated even though nothing risky was happening. They stay under `allow`
        # so inspection is silent; the human-gated delivery surface (push/PR/merge/
        # deploy) stays prompted by `ask`/`deny` and the `gh api`/`gh:*` ban below.
        # `mise run` is allowed ONLY for the named verify tasks `check`/`ci` - never
        # the wildcard, which would silently green-light `mise run deploy`.
        read_only_ops = (
            "Bash(git status:*)",
            "Bash(git diff:*)",
            "Bash(git log:*)",
            "Bash(git show:*)",
            "Bash(git branch:*)",
            "Bash(git remote -v)",
            "Bash(git remote show:*)",
            "Bash(git remote get-url:*)",
            "Bash(gh pr view:*)",
            "Bash(gh pr checks:*)",
            "Bash(gh pr list:*)",
            "Bash(gh pr diff:*)",
            "Bash(gh run view:*)",
            "Bash(gh run list:*)",
            "Bash(gh run watch:*)",
            "Bash(gh repo view:*)",
            "Bash(gh label list:*)",
            "Bash(mise tasks:*)",
            "Bash(mise run check:*)",
            "Bash(mise run ci:*)",
        )
        for ro_op in read_only_ops:
            if ro_op not in allow:
                errors.append(
                    f"{settings}: '{ro_op}' should stay under permissions.allow "
                    f"(read-only inspection the skills run constantly; prompting on it "
                    f"is the friction this allowlist removes - keep it silent)"
                )
        # Rule-45-autonomous workflow moves the skills make on every unit of work:
        # branching (switch/checkout -b - never committing to `main`), fetching to
        # branch off latest, local file moves, and the toolchain setup + run-the-app
        # tasks the PO/build flow drives itself. None reach the human-gated
        # merge/deploy surface, so leaving them prompted was pure friction -
        # sharpest in `/steer:build`, where a non-technical PO cannot answer the
        # prompt. `mise run dev` is a NAMED task, not the banned `mise run:*` wildcard,
        # so `mise run deploy` stays prompted. `git switch`/`checkout -b` are the safe
        # branch moves (bare `git checkout -- <file>` stays prompted - it discards work).
        autonomous_workflow_ops = (
            "Bash(git switch:*)",
            "Bash(git checkout -b:*)",
            "Bash(git fetch:*)",
            "Bash(git mv:*)",
            "Bash(mise install:*)",
            "Bash(mise lock:*)",
            "Bash(mise run dev:*)",
        )
        for wf_op in autonomous_workflow_ops:
            if wf_op not in allow:
                errors.append(
                    f"{settings}: '{wf_op}' should stay under permissions.allow "
                    f"(Rule-45-autonomous branch/fetch/move + PO-flow toolchain; "
                    f"prompting on it is the friction this allowlist removes - it never "
                    f"reaches the human-gated delivery surface)"
                )
        # A broad `mise run:*` would let `mise run deploy` through the human gate.
        for forbidden_mise in ("Bash(mise run:*)", "Bash(mise:*)"):
            if forbidden_mise in allow:
                errors.append(
                    f"{settings}: '{forbidden_mise}' must not be under permissions.allow - "
                    f"it green-lights `mise run deploy`/arbitrary tasks; allow only the "
                    f"named verify tasks (`mise run check`/`ci`)"
                )
        # `gh api`/`gh api graphql` must NOT be blanket-allowed: it is the mutation
        # vector for repo delete, PR merge, branch protection, and arbitrary writes
        # that the human-gated delivery boundary depends on (see the tooling-permission
        # constraints). Field/milestone/relationship writes that go through it stay
        # prompted by design.
        for forbidden in ("Bash(gh api:*)", "Bash(gh api)", "Bash(gh:*)"):
            if forbidden in allow:
                errors.append(
                    f"{settings}: '{forbidden}' must not be under permissions.allow - "
                    f"it grants the human-gated delivery surface (repo delete, PR merge, "
                    f"branch protection); keep `gh api` prompted"
                )
        # Least-privilege scaffold posture (#294): these over-broad/write forms must
        # NOT sit in `allow` - a consumer's security review flags them as allowlist
        # escapes / prompt-injection-reachable writes on every `/steer:sync`. The broad
        # `git remote:*` permits silent `set-url`/`add` (origin repoint -> exfil); the
        # MCP write tools are re-granted per-skill via allowed-tools instead. Keep them
        # under `ask`/`deny`.
        for forbidden in (
            "Bash(git remote:*)",
            "mcp__github__issue_write",
            "mcp__github__sub_issue_write",
            "mcp__plugin_steer_github__issue_write",
            "mcp__plugin_steer_github__sub_issue_write",
        ):
            if forbidden in allow:
                errors.append(
                    f"{settings}: '{forbidden}' must not be under permissions.allow - "
                    f"it is a security-review allowlist escape (#294); keep read-only "
                    f"forms in `allow` and move the write/destructive form to `ask`/`deny`"
                )
        # The mutating `git remote` subcommands must be explicitly denied so a stale
        # consumer `allow: git remote:*` (additive reconcile never removes it) still
        # can't repoint origin - deny outranks allow at eval time.
        deny = perms.get("deny", [])
        for required_deny in (
            "Bash(git remote set-url:*)",
            "Bash(git remote add:*)",
            "Bash(git remote remove:*)",
            "Bash(git remote rename:*)",
        ):
            if required_deny not in deny:
                errors.append(
                    f"{settings}: '{required_deny}' should stay under permissions.deny "
                    f"(#294 - blocks origin-repoint exfil even if a stale `git remote:*` "
                    f"allow survives a consumer reconcile)"
                )
        for required_deny in GIT_PUSH_DENIES:
            if required_deny not in deny:
                errors.append(
                    f"{settings}: '{required_deny}' must stay under permissions.deny - "
                    f"without it the `git push origin` allow rewrites or deletes a "
                    f"remote branch unprompted"
                )
        # Plain `git rm` is allowed (#735); these asks outrank that allow and keep the
        # recursive/forced forms #294 flagged gated. git rm's short flags (f, n, r, q)
        # cluster into one token, so `-n`/`-q` are what catch `-qr` and `-nf`. In auto
        # mode a brace or `$` expansion (`-{r,f}`, `$'-rf'`) skips the flag asks and
        # reaches the classifier, so `{` and `$` ask too; so does a backslash-newline
        # inside a word (`-\<newline>r`), which the newline asks catch. `--sparse` (and
        # `--spa`, `--s`) deletes a skip-worktree file's local edits.
        for required_ask in GIT_RM_ASKS:
            if required_ask not in ask:
                errors.append(
                    f"{settings}: '{required_ask}' must stay under permissions.ask - "
                    f"without it the `Bash(git rm:*)` allow runs a recursive, forced or "
                    f"sparse `git rm` unprompted (#294, #735)"
                )
        for entry in sorted(_arbitrary_exec_allows(allow)):
            errors.append(
                f"{settings}: '{entry}' must not be under permissions.allow - it runs "
                f"arbitrary input, so in auto mode it would skip the classifier for "
                f"anything; allow a named verb instead (`uv run pytest:*`)"
            )
        for entry in sorted(_inner_wildcard_allows(allow)):
            errors.append(
                f"{settings}: '{entry}' must not be under permissions.allow - a "
                f"wildcard before the command's fixed tail also matches "
                f"`sh -c '<anything>' ...`, and a bare `Bash` or `Bash(*)` "
                f"allows every command (#924); allow only a fixed prefix + `:*`"
            )

    # 4. build documents both modes and delegates governed implementation to
    #    work (the sole execution owner).
    build = PLUGIN_ROOT / "skills/build/SKILL.md"
    if build.is_file():
        bt = build.read_text(encoding="utf-8")
        if "/steer:work" not in bt:
            errors.append(f"{build}: governed implementation must delegate to /steer:work")
        if "prototype" not in bt.lower():
            errors.append(f"{build}: must document the prototype/local build mode")


# --- check 10: scaffold policy/governance copies stay in sync ---

# Files the scaffold ships verbatim from the plugin so a consumer repo carries
# the same scanner/policy/parser the plugin would apply (consumer CI can run
# them without the plugin checked out; the same policy seeds the repo).
# They MUST stay byte-identical.
_SCAFFOLD_COPIES = [
    ("templates/scaffold/scripts/spec-questions.sh", "hooks/lib/questions.sh"),
    ("templates/scaffold/scripts/scan-version-pins.sh", "scripts/scan-version-pins.sh"),
    ("templates/scaffold/scripts/promote.sh", "scripts/promote.sh"),
    ("templates/scaffold/scripts/version-policy.sh", "hooks/lib/version-policy.sh"),
    ("templates/scaffold/policy/versions.yml", "policy/versions.yml"),
    ("templates/scaffold/policy/eol.yml", "policy/eol.yml"),
    ("templates/scaffold/policy/branch-protection.yml", "policy/branch-protection.yml"),
]


def check_scaffold_version_copies(errors: list[str]) -> None:
    for copy_rel, src_rel in _SCAFFOLD_COPIES:
        copy = PLUGIN_ROOT / copy_rel
        src = PLUGIN_ROOT / src_rel
        if not src.is_file():
            errors.append(f"{src}: scaffold copy source is missing")
            continue
        if not copy.is_file():
            errors.append(f"{copy}: scaffold copy is missing (ship it from {src_rel})")
            continue
        if copy.read_bytes() != src.read_bytes():
            errors.append(
                f"{copy}: scaffold copy drifted from {src_rel} - re-copy so consumer CI "
                f"runs the same scanner/policy/parser"
            )


# ci-spec.sh runs in consumer CI with no enums.registry to read, so it embeds the
# `required_before` gate order. It must be the registry's order, or CI ranks a
# question's gate differently from the session hook.
_CI_SPEC = "templates/scaffold/scripts/ci-spec.sh"


def check_ci_spec_gate_order(errors: list[str], reg: dict[str, list[str]]) -> None:
    path = PLUGIN_ROOT / _CI_SPEC
    if not path.is_file():
        return
    m = re.search(r"^STEER_SPEC_RB_ORDER='([^']*)'$", path.read_text(encoding="utf-8"), re.M)
    want = reg.get("required_before", [])
    got = m.group(1).split() if m else None
    if got != want:
        errors.append(
            f"{_CI_SPEC}: STEER_SPEC_RB_ORDER is {got} but enums.registry "
            f"required_before is {want} - keep them equal"
        )
    m = re.search(r"^STEER_SPEC_KINDS='([^']*)'$", path.read_text(encoding="utf-8"), re.M)
    want = reg.get("question_kind", [])
    got = m.group(1).split() if m else None
    if got != want:
        errors.append(
            f"{_CI_SPEC}: STEER_SPEC_KINDS is {got} but enums.registry "
            f"question_kind is {want} - keep them equal"
        )


# --- check 11: installed payload carries no org-specific branding ---

# Files under these dirs are copied verbatim into consumer repos by
# /steer:init / /steer:adopt, so they must stay client-agnostic. The company
# brand is always written with a separator ("element-22" / "Element 22"); the
# marketplace org "element22llc" has none, so this never flags the legitimate
# `element22llc/e22-plugins` repo reference, and the author email retained in
# the manifests lives outside these payload dirs. `templates/github` is the
# single home for GitHub templates: the Issue Forms / workflows / PR template
# under it are installed payload, and the `issue-bodies/` are plugin-internal
# (read at runtime, not installed) - both are kept brand-free regardless.
_PAYLOAD_DIRS = [
    "templates/scaffold",
    "templates/spec",
    "templates/github",
    "templates/reference",
    # Instantiated per deployable app by /steer:build and /steer:adopt, so it
    # lands in consumer repos like the rest - gate it identically.
    "templates/docker",
    # Instantiated per feature by /steer:work walkthrough, same reason.
    "templates/demo",
    # Generated cross-tool skill surface, installed verbatim as `.agents/skills/`
    # (scaffold MANIFEST.md) - so a brand string in a `skills/` source regenerates
    # straight into the client repo.
    "templates/agents",
]
_BRAND_RE = re.compile(r"element[\s-]22", re.IGNORECASE)


def check_payload_debranded(errors: list[str]) -> None:
    for d in _PAYLOAD_DIRS:
        base = PLUGIN_ROOT / d
        if not base.is_dir():
            continue
        for path in sorted(base.rglob("*")):
            if not path.is_file():
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except (UnicodeDecodeError, OSError):
                continue
            for lineno, line in enumerate(text.splitlines(), 1):
                if _BRAND_RE.search(line):
                    rel = path.relative_to(PLUGIN_ROOT)
                    errors.append(
                        f"{rel}:{lineno}: org-specific brand in installed payload "
                        f"({line.strip()!r}) - keep the scaffold client-agnostic"
                    )


# --- check 11: non-callable skills are never surfaced as a user imperative ---

# A skill declared `user-invocable: false` is reachable only when the model
# invokes it (a front door routes to it). A user who *types* `/steer:<that-skill>`
# is rejected by the harness ("This skill can only be invoked by Claude"). So any
# surface a human reads as a to-do - a SessionStart hook notice, or the
# human-readable docs installed into a managed repo - must not present such a skill
# as a bare imperative ("Run /steer:X"). Either route the user to a callable front
# door, or attribute the action to Claude. Guards against the regression in #219;
# generalizes to whatever set is `user-invocable: false` at any given time.

_IMPERATIVE_CUE = re.compile(r"\b(?:run|type|use)\b", re.IGNORECASE)


def _noncallable_skills() -> set[str]:
    out: set[str] = set()
    for skill_dir in sorted(p for p in SKILLS_DIR.iterdir() if p.is_dir()):
        skill_md = skill_dir / "SKILL.md"
        if not skill_md.is_file():
            continue
        fm, _ = parse_frontmatter(skill_md.read_text(encoding="utf-8"))
        if fm and fm.get("user-invocable") is False:
            out.add(skill_dir.name)
    return out


def _user_facing_surfaces() -> list[Path]:
    """Files whose text a human reads as instructions: SessionStart hook notices
    (their stdout is shown to the user) and the docs installed into a repo."""
    surfaces: list[Path] = []
    for name in _sessionstart_hook_basenames():
        surfaces.append(PLUGIN_ROOT / "hooks" / name)
    surfaces.append(PLUGIN_ROOT / "templates/scaffold/README.md")
    surfaces.append(PLUGIN_ROOT / "templates/scaffold/CLAUDE.template.md")
    surfaces.extend(sorted((PLUGIN_ROOT / "templates/spec").glob("*.md")))
    # The PR template is read by a human in the GitHub compose box, and
    # scan-invocations.sh already scans its installed copy in consumer repos -
    # keep the two detectors' surface lists in agreement so a non-callable
    # gateway can't leak into it here and be flagged downstream instead.
    surfaces.append(PLUGIN_ROOT / "templates/github/pull_request_template.md")
    return [p for p in surfaces if p.is_file()]


def _output_blob(path: Path) -> str:
    """Collapse a file to one whitespace-normalized string for proximity scanning.
    A hook splits a single notice across many `printf` calls, so a line-based scan
    would miss a verb and its `/steer:X` token landing on different lines - join
    first. For shell hooks, drop whole-line comments (`# ...`): they are not emitted
    to the user, so a `# /steer:sync runs on its own branch` note is not output."""
    lines = path.read_text(encoding="utf-8").splitlines()
    if path.suffix == ".sh":
        lines = [ln for ln in lines if not ln.lstrip().startswith("#")]
    return re.sub(r"\s+", " ", " ".join(lines))


def check_noncallable_imperatives(errors: list[str]) -> None:
    noncallable = _noncallable_skills()
    if not noncallable:
        return
    alt = "|".join(re.escape(s) for s in sorted(noncallable))
    ref_re = re.compile(rf"/steer:({alt})(?![a-z-])")
    for path in _user_facing_surfaces():
        blob = _output_blob(path)
        for m in ref_re.finditer(blob):
            window = blob[max(0, m.start() - 80) : m.start()]
            # A bare imperative ("Run /steer:X") traps the user; an action
            # attributed to Claude ("ask Claude to run /steer:X") does not.
            if _IMPERATIVE_CUE.search(window) and "laude" not in window:
                snippet = blob[max(0, m.start() - 40) : m.start() + 30].strip()
                errors.append(
                    f"{path}: '/steer:{m.group(1)}' is presented as a user "
                    f"imperative, but that skill is user-invocable: false - route "
                    f"users to a callable front door, or attribute it to Claude. "
                    f"Near: ...{snippet}..."
                )


# A skill body that invokes a *bundled* plugin helper script
# (``${CLAUDE_PLUGIN_ROOT}/scripts/*.sh|*.py`` via sh/bash/python[3]/uv run)
# *executes* it - unlike a product task (`mise run dev:*`) it only authors into the
# target repo, or a command it merely names in prose. So a mention here is an
# execution, and the skill's allowed-tools must cover it or /steer:<skill> prompts
# the user on every run (issue #266). Anchored on ${CLAUDE_PLUGIN_ROOT} so a skill
# documenting a *target-repo* script (`sh scripts/setup.sh`) is not mis-flagged.
# The interpreter is captured so the grant is matched interpreter-aware, not by a
# bare filename substring (a `Bash(sh ...x.py)` grant must not satisfy a
# `python3 ...x.py` run).
#
# The harness matches a grant against the command string literally - quotes are
# not stripped, and a backslash-continued line never matches the anchored grant -
# so the canonical invocation is quoted, braced and on one line. Looser spellings
# are still captured so they can be flagged rather than silently ignored.
_SCRIPT_INVOCATION = re.compile(
    r"(?<![\w-])(?P<interp>sh|bash|python3?|uv[ \t]+run(?:[ \t]+python3?)?)(?P<sep>[ \t]+)"
    r"(?P<root>[\"']?\$\{?CLAUDE_PLUGIN_ROOT\}?[\"']?)/scripts/"
    r"(?P<script>[A-Za-z0-9_.-]+\.(?:sh|py))"
    # A lookahead, so a second call on the same line is still found.
    r"(?=(?P<rest>[^\n]*))"
)
_CANONICAL_ROOT = '"${CLAUDE_PLUGIN_ROOT}'
# Files outside skills/ whose helper calls a skill runs as written.
_EXECUTED_REFERENCE_GLOBS = ("templates/reference/*.md", "templates/scaffold/MANIFEST.md")

# A helper grant must be anchored to the plugin root (#1010): the old
# `Bash(sh *scripts/<name>*)` shape also matched `sh -c '<anything>' x
# scripts/<name>` and a same-named script anywhere in the repo.
_ANCHORED_GRANT = re.compile(
    r'Bash\((?:sh|bash|python3?|uv run(?: python3?)?) "\$\{CLAUDE_PLUGIN_ROOT\}/scripts/'
    r'(?P<script>[A-Za-z0-9_.-]+\.(?:sh|py))" \*\)'
)


# A blanket grant over the helper directory names no helper; a repo-relative
# `Bash(sh scripts/x.sh *)` is the product's own script and stays allowed.
_PLUGIN_SCRIPTS_GRANT = re.compile(r"CLAUDE_PLUGIN_ROOT|\*[^)]*scripts/")


def _markdown_body(text: str) -> str:
    """Drop a leading frontmatter block: an anchored grant spells the same
    command as the invocation it covers, so it must not be scanned as one."""
    lines = text.splitlines(keepends=True)
    if lines and lines[0].strip() == "---":
        for idx in range(1, len(lines)):
            if lines[idx].strip() == "---":
                return "".join(lines[idx + 1 :])
    return text


def _expected_grant(interp: str, script: str) -> str:
    return f'Bash({" ".join(interp.split())} "${{CLAUDE_PLUGIN_ROOT}}/scripts/{script}" *)'


def _grant_covers(interp: str, script: str, grants: list[str]) -> bool:
    return _expected_grant(interp, script) in (g.strip() for g in grants if isinstance(g, str))


def _helper_names() -> set[str]:
    scripts = PLUGIN_ROOT / "scripts"
    return {p.name for p in scripts.iterdir() if p.suffix in (".sh", ".py")}


def _invocation_shape_errors(text: str, rel: str) -> list[str]:
    errors = []
    body = _markdown_body(text)
    for m in _SCRIPT_INVOCATION.finditer(body):
        script = m.group("script")
        line_start = body.rfind("\n", 0, m.start()) + 1
        line = body[line_start : m.end()] + m.group("rest")
        if (
            m.group("root") != _CANONICAL_ROOT
            or m.group("sep") != " "
            or not m.group("rest").startswith('"')
        ):
            errors.append(
                f"{rel}: runs scripts/{script} without the exact `<interp> "
                f'"${{CLAUDE_PLUGIN_ROOT}}/scripts/<name>"` spelling - the grant matches '
                f"the command string literally, so this spelling prompts (#1010)"
            )
        elif m.group("rest").rstrip().endswith("\\") or line.count("`") % 2:
            errors.append(
                f"{rel}: runs scripts/{script} split across lines (a backslash "
                f"continuation, or an inline code span that wraps) - the anchored grant "
                f"never matches a multi-line command, so keep the call on one line (#1010)"
            )
    return errors


def _executed_reference_files() -> list[Path]:
    return [md for pattern in _EXECUTED_REFERENCE_GLOBS for md in sorted(PLUGIN_ROOT.glob(pattern))]


def check_executed_reference_calls(errors: list[str]) -> None:
    """Hold helper calls in reference files skills execute to the grant's spelling."""
    for md in _executed_reference_files():
        rel = str(md.relative_to(PLUGIN_ROOT))
        errors.extend(_invocation_shape_errors(md.read_text(encoding="utf-8"), rel))


def check_skill_script_grants(errors: list[str]) -> None:
    """Assert every skill grants the bundled plugin scripts its body runs.

    Regression guard for the issue #266 class: an ``allowed-tools`` list that
    doesn't cover a command the skill actually executes, so the pre-approval
    silently never matches and the user is prompted mid-run. Scans **every**
    ``*.md`` in the skill directory (SKILL.md *and* factored-out bodies like
    ``PROCEDURE.md``), since a run step can live in a secondary file while the
    grants live only in SKILL.md frontmatter.
    """
    helpers = _helper_names()
    reference_calls = {
        m.group("script")
        for md in _executed_reference_files()
        for m in _SCRIPT_INVOCATION.finditer(md.read_text(encoding="utf-8"))
    }
    for skill_dir in sorted(p for p in SKILLS_DIR.iterdir() if p.is_dir()):
        skill_md = skill_dir / "SKILL.md"
        if not skill_md.is_file():
            continue
        rel = f"skills/{skill_dir.name}/SKILL.md"
        fm, _ = parse_frontmatter(skill_md.read_text(encoding="utf-8"))
        grants = (fm or {}).get("allowed-tools")
        grants = grants if isinstance(grants, list) else ([grants] if grants else [])
        for grant in grants:
            if (
                isinstance(grant, str)
                and grant.startswith("Bash(")
                and (any(name in grant for name in helpers) or _PLUGIN_SCRIPTS_GRANT.search(grant))
                and not _ANCHORED_GRANT.fullmatch(grant.strip())
            ):
                errors.append(
                    f"{rel}: allowed-tools grant {grant!r} names a plugin helper but is "
                    f'not anchored to the plugin root - use Bash(<interp> "${{CLAUDE_PLUGIN_'
                    f'ROOT}}/scripts/<name>" *); a leading wildcard also matches '
                    f"`sh -c '<anything>' x scripts/<name>` (#1010)"
                )
        # Collect (interpreter, script) invocations across all body files.
        invocations: dict[str, str] = {}
        raw_read = set()
        for md in sorted(skill_dir.rglob("*.md")):
            text = md.read_text(encoding="utf-8")
            for m in _SCRIPT_INVOCATION.finditer(_markdown_body(text)):
                invocations.setdefault(m.group("script"), m.group("interp"))
                if md != skill_md:
                    raw_read.add(m.group("script"))
            md_rel = f"skills/{skill_dir.name}/{md.relative_to(skill_dir)}"
            errors.extend(_invocation_shape_errors(text, md_rel))
        granted = {
            m.group("script")
            for g in grants
            if isinstance(g, str) and (m := _ANCHORED_GRANT.fullmatch(g.strip()))
        }
        raw_read |= granted & reference_calls
        if raw_read and ROOT_RESOLVE_NOTE not in skill_md.read_text(encoding="utf-8"):
            errors.append(
                f"{rel}: helper(s) {sorted(raw_read)} are called from a file read after "
                f"load, where ${{CLAUDE_PLUGIN_ROOT}} is not filled in - add "
                f"gen_agent_skills.ROOT_RESOLVE_NOTE to the body (#1010)"
            )
        if not invocations:
            continue
        if not grants:
            errors.append(
                f"{rel}: runs bundled plugin script(s) {sorted(invocations)} but "
                f"declares no allowed-tools - add a Bash(<interp> "
                f'"${{CLAUDE_PLUGIN_ROOT}}/scripts/<name>" *) grant so '
                f"/steer:{skill_dir.name} does not prompt on every run (#266)"
            )
            continue
        for script, interp in sorted(invocations.items()):
            if not _grant_covers(interp, script, grants):
                errors.append(
                    f"{rel}: runs scripts/{script} (via {interp.split()[0]}) but no "
                    f"allowed-tools grant covers it - add "
                    f"{_expected_grant(interp, script)} so "
                    f"/steer:{skill_dir.name} does not prompt mid-run (#266)"
                )


# A skill body that `.`-sources a hook helper reaches the right function by a form
# that is not pre-approvable in practice: the source is only useful alongside the
# calls to the functions it defines, and a permission rule matches a SINGLE command
# string - so the compound snippet matches no rule even when its parts would (the
# same reason `git status && git diff` prompts). No skill grants a dot-source in any
# form, and the check above cannot see one either, since it only recognises
# `scripts/` calls. That combination is how /steer:setup shipped from v3.0.0 with a
# prompt on its very first action. Wrap the reads in a bundled `scripts/` helper
# (scan-spine-state.sh is the worked example) and grant that instead.
_HELPER_SOURCING = re.compile(
    r"(?:^|[;&|(]|\s)(?:\.|source)\s+"
    r"[\"']?\$\{CLAUDE_PLUGIN_ROOT\}/hooks/lib/(?P<helper>[A-Za-z0-9_.-]+\.sh)",
    re.MULTILINE,
)


def check_skill_helper_sourcing(errors: list[str]) -> None:
    """Assert no skill body dot-sources a ``hooks/lib/*.sh`` helper directly.

    Sibling of :func:`check_skill_script_grants` covering the half of the #266
    class that grant-matching can never reach: an ungrantable command form.
    Scans every ``*.md`` under each skill directory, since the run step may live
    in a factored-out body file while the grants live in SKILL.md frontmatter.
    """
    for skill_dir in sorted(p for p in SKILLS_DIR.iterdir() if p.is_dir()):
        for md in sorted(skill_dir.rglob("*.md")):
            body = md.read_text(encoding="utf-8")
            helpers = sorted({m.group("helper") for m in _HELPER_SOURCING.finditer(body)})
            if not helpers:
                continue
            rel = f"skills/{skill_dir.name}/{md.relative_to(skill_dir)}"
            errors.append(
                f"{rel}: dot-sources hooks/lib helper(s) {helpers} - a permission "
                f"rule matches one command string, so the source plus the calls it "
                f"enables match none, and /steer:{skill_dir.name} prompts on this "
                f"step regardless of its grants. Wrap the reads in a "
                f"bundled scripts/*.sh helper (see scripts/scan-spine-state.sh) and "
                f'grant it with Bash(sh "${{CLAUDE_PLUGIN_ROOT}}/scripts/<name>.sh" *) (#266)'
            )


# --- check 13: the workspace scaffold cannot shadow a member's tasks ---

_WS_MISE = PLUGIN_ROOT / "templates/scaffold/profiles/workspace/mise.toml"
_CORE_MISE = PLUGIN_ROOT / "templates/scaffold/mise.toml"

# Unprefixed task names the workspace config is allowed to define, because a
# member falling through to them is a NO-OP: the workspace's `run` is identical to
# the core scaffold's, so the member gets the behaviour it would have had anyway.
# Identity is asserted below, not assumed - a divergent copy is a silent shadow.
_WS_SHARED_TASKS = {"convert:doc"}


def _mise_tasks(path: Path) -> dict[str, dict]:
    """The ``[tasks.*]`` table of a mise config, or {} when absent/unparseable."""
    if not path.is_file():
        return {}
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except tomllib.TOMLDecodeError:
        return {}
    tasks = data.get("tasks")
    if not isinstance(tasks, dict):
        return {}
    return {k: v for k, v in tasks.items() if isinstance(v, dict)}


def check_workspace_task_namespace(errors: list[str]) -> None:
    """Assert the workspace scaffold's mise tasks cannot shadow a member's (#415).

    Members are cloned INSIDE the workspace at the ``path:`` each declares, and mise
    loads every ANCESTOR config - so the workspace's ``mise.toml`` is loaded in every
    member and every member worktree. A name the member also defines resolves to the
    member's (nearest config wins); a name it does NOT define falls through to the
    workspace's, with nothing in the output saying the task came from another repo.
    ``ws:``-prefixing every task removes the fall-through by construction.
    """
    rel = "templates/scaffold/profiles/workspace/mise.toml"
    if not _WS_MISE.is_file():
        errors.append(f"{rel}: workspace profile mise.toml is missing")
        return

    text = _WS_MISE.read_text(encoding="utf-8")
    ws_tasks = _mise_tasks(_WS_MISE)
    if not ws_tasks:
        errors.append(f"{rel}: no [tasks.*] parsed - the namespace check cannot verify this file")
        return
    core_tasks = _mise_tasks(_CORE_MISE)

    allowed = set()
    for name, body in sorted(ws_tasks.items()):
        if name.startswith("ws:"):
            allowed.add(name)
            continue
        if name not in _WS_SHARED_TASKS:
            errors.append(
                f"{rel}: task `{name}` is not ws:-prefixed - the workspace config is an "
                f"ancestor config in every member, so this shadows any member that does "
                f"not define `{name}` (#415). Rename it `ws:{name}`."
            )
            continue
        # A shared name is only safe while it stays identical to the core scaffold's.
        core = core_tasks.get(name)
        if core is None:
            errors.append(
                f"{rel}: task `{name}` is allowlisted as shared with the core scaffold, but "
                f"the core scaffold defines no `{name}` - either rename it `ws:{name}` or "
                f"drop it from _WS_SHARED_TASKS"
            )
        elif core.get("run") != body.get("run"):
            errors.append(
                f"{rel}: task `{name}` is allowlisted as shared with the core scaffold but "
                f"its `run` has drifted from it - a member falling through to this no longer "
                f"gets the behaviour it would have had, so it is a silent shadow. Re-align "
                f"the two or rename it `ws:{name}`."
            )
        allowed.add(name)

    # `depends` resolves by NAME in the caller's task set, so an unprefixed entry
    # binds to the MEMBER's task whenever a ws:* task is invoked from inside a
    # member. Monorepo addresses (`//frontend:dev`) are explicit and fine.
    for name, body in sorted(ws_tasks.items()):
        deps = body.get("depends")
        deps = deps if isinstance(deps, list) else ([deps] if isinstance(deps, str) else [])
        for dep in deps:
            if not isinstance(dep, str) or dep.startswith("//") or dep in allowed:
                continue
            errors.append(
                f"{rel}: task `{name}` depends on `{dep}` - `depends` resolves by name in the "
                f"CALLER's task set, so from inside a member this binds to the member's "
                f"`{dep}`, not this file's. Use the ws: name or a //member:task address (#415)."
            )

    # `monorepo_root` is a TOP-LEVEL key. TOML puts a bare key in the table above
    # it, so the commented line must stay above `[settings]` - uncommented in place
    # under `[settings]` mise reports `unknown field: settings.monorepo_root` and
    # monorepo mode silently never turns on.
    lines = text.splitlines()
    mono = next((i for i, ln in enumerate(lines) if re.match(r"^#?\s*monorepo_root\s*=", ln)), None)
    settings = next((i for i, ln in enumerate(lines) if ln.strip() == "[settings]"), None)
    if mono is None:
        errors.append(
            f"{rel}: no `monorepo_root =` line (commented or live) - the monorepo-mode block "
            f"the polyrepo reference tells consumers to uncomment is missing"
        )
    elif settings is not None and mono > settings:
        errors.append(
            f"{rel}: the `monorepo_root =` line (line {mono + 1}) sits below `[settings]` "
            f"(line {settings + 1}) - TOML would make it `settings.monorepo_root`, an unknown "
            f"field mise ignores, so uncommenting it never enables monorepo mode (#415). "
            f"Keep it above `[settings]`."
        )


def check_migration_precondition_converges(errors: list[str]) -> None:
    """Assert the bundled ``ci.yml`` cannot make the history migration self-matching.

    The ``spec/HISTORY.md`` -> ``spec/history/`` ledger entry decides "still pending?"
    by grepping the consumer's live instruction surfaces - ``.github/workflows/ci.yml``
    among them - for an *unescaped* mention of the old path. That same entry instructs
    copying this template's ``spec-drift`` block verbatim into the consumer. So if the
    template mentions the legacy path anywhere OTHER than the deliberate regex literal
    (``^spec/HISTORY\\.md$``, which the backslash exempts), every migrated repo carries a
    file that satisfies the precondition forever: the entry reports ``pending`` on every
    ``/steer:sync`` and its step 4 mints a duplicate history entry each run.
    """
    rel = "templates/github/workflows/ci.yml"
    path = PLUGIN_ROOT / rel
    if not path.is_file():
        errors.append(f"{rel}: bundled CI template is missing")
        return

    # The ledger's own precondition pattern, verbatim: an unescaped `spec/HISTORY.md`.
    bare = re.compile(r"/?spec/HISTORY\.md")
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if bare.search(line):
            errors.append(
                f"{rel}:{lineno}: mentions `spec/HISTORY.md` as a bare token - the history "
                f"migration's precondition greps a consumer's ci.yml for exactly this, and "
                f"that entry copies this block verbatim, so the migration would report "
                f"`pending` forever and duplicate its history entry on every /steer:sync. "
                f"Keep the legacy path only as the escaped regex literal "
                f"`^spec/HISTORY\\.md$`; re-word any prose (see "
                f"templates/reference/MIGRATIONS.md)."
            )


# --- check 14: every internal skill has exactly one declared way in ---

# A `user-invocable: false` skill cannot be typed, so the only thing that makes it
# reachable is something naming it. The v7 surface has three such somethings, and a
# skill that belongs to none of them is dead weight nobody can route to - the failure
# the seven-skill fold makes easy, because hiding a skill is one frontmatter line
# while giving it a way in is prose somewhere else.

# (1) Absorbed modes are derived, not listed: a front door's `<!-- steer:modes -->`
#     marker names them. Only a *front door's* marker counts, and only an internal
#     name in it - mode names collide with skill names (`work status`, `audit spec`),
#     and a public skill is reachable on its own.

# (2) Gateways: invoked by an owning skill mid-procedure, never entered as a mode, so
#     no marker can name them. Enumerated with the caller that reaches each.
GATEWAY_SKILLS = {
    "spec-scaffold": "instantiated by spec / build / init / adopt / intake with a feature id",
    "tracker-sync": "the tracker I/O gateway every tracker-touching skill routes through",
}

# (3) Rule-reached: named by an always-on rule, which is how the model gets there -
#     no front door absorbed them and no skill calls them. The reason is checked, not
#     just recorded: each name must actually appear in rules/, so retiring the rule
#     line that reaches one fails here instead of stranding it silently. Keep this set
#     equal to `MODEL_ONLY` in plugins/steer/scripts/scan-invocations.sh - asserted
#     below, because steps 6 and 7 of #584 each had to edit both by hand.
RULE_REACHED_SKILLS = {
    "reference": "rule 00, plus the /steer:reference cross-references in rules 10/30/45/61/85",
    "report": "rule 00's self-report passage",
    "weekly-update": "rule 00's weekly-update routing line",
}

_MODEL_ONLY_RE = re.compile(r'^MODEL_ONLY="\s*([a-z0-9 _-]*?)\s*"', re.MULTILINE)


def _front_door_claims(
    front_doors: set[str], internal: set[str], errors: list[str]
) -> dict[str, list[str]]:
    """{internal skill: front doors whose mode marker names it}."""
    claims: dict[str, list[str]] = {}
    for door in sorted(front_doors):
        skill_md = SKILLS_DIR / door / "SKILL.md"
        if not skill_md.is_file():
            continue
        marker = _MODE_MARKER_RE.search(skill_md.read_text(encoding="utf-8"))
        if not marker:
            continue
        for mode, owner in _parse_modes(marker.group(1)).items():
            if owner == mode:
                # An unannotated mode claims a skill only when one shares its name.
                if owner in internal:
                    claims.setdefault(owner, []).append(door)
                continue
            # An explicit `mode=owner` is a deliberate claim: it must land on a real
            # internal skill, or the annotation is stale rather than merely unused.
            if owner in internal:
                claims.setdefault(owner, []).append(door)
            else:
                errors.append(
                    f"skills/{door}/SKILL.md: mode marker annotates '{mode}={owner}' but "
                    f"'{owner}' is not a user-invocable: false skill - the annotation names "
                    f"the internal skill the mode enters."
                )
    return claims


def check_internal_skill_reachability(errors: list[str], skills: set[str]) -> None:
    internal = _noncallable_skills()
    if not internal:
        return
    front_doors = skills - internal
    claims = _front_door_claims(front_doors, internal, errors)

    for name, where in sorted({**GATEWAY_SKILLS, **RULE_REACHED_SKILLS}.items()):
        if name not in internal:
            errors.append(
                f"check_standards: '{name}' is exempted from the reachability check "
                f"({where}) but is not a user-invocable: false skill - drop the "
                f"exemption, or the set has gone stale."
            )

    rules_blob = "\n".join(p.read_text(encoding="utf-8") for p in sorted(RULES_DIR.glob("*.md")))
    for name, where in sorted(RULE_REACHED_SKILLS.items()):
        if name in internal and f"/steer:{name}" not in rules_blob:
            errors.append(
                f"rules/: no rule names '/steer:{name}', but it is exempted as "
                f"rule-reached ({where}) - nothing can route to it now."
            )

    for name in sorted(internal):
        doors = claims.get(name, [])
        exempt = name in GATEWAY_SKILLS or name in RULE_REACHED_SKILLS
        if len(doors) > 1:
            errors.append(
                f"skills/{name}/SKILL.md: named as a mode by {sorted(doors)} - an internal "
                f"skill states one front door in its description, so two doors make that "
                f"description wrong whichever one it names."
            )
        elif doors and exempt:
            errors.append(
                f"skills/{name}/SKILL.md: reached both as a mode of '{doors[0]}' and by the "
                f"hardcoded exemption in check_standards.py - a skill with a front door needs "
                f"no exemption; drop it."
            )
        elif not doors and not exempt:
            errors.append(
                f"skills/{name}/SKILL.md: user-invocable: false and unreachable - no front "
                f"door's <!-- steer:modes --> marker names it (annotate the mode as "
                f"`<mode>={name}` where the mode reads by function), and it is in neither "
                f"exempt class in check_standards.py."
            )

    scan = PLUGIN_ROOT / "scripts/scan-invocations.sh"
    if scan.is_file():
        m = _MODEL_ONLY_RE.search(scan.read_text(encoding="utf-8"))
        if not m:
            errors.append(f'{scan}: no MODEL_ONLY="..." line to cross-check against')
        elif set(m.group(1).split()) != set(RULE_REACHED_SKILLS):
            errors.append(
                f"{scan}: MODEL_ONLY is {sorted(set(m.group(1).split()))} but the rule-reached "
                f"set here is {sorted(RULE_REACHED_SKILLS)} - a model-only skill needs both, "
                f"or scan-invocations.sh reports an unfixable finding against correct prose."
            )


def check_gh_pr_checks_scopes(errors: list[str]) -> None:
    """Assert a bundled workflow running ``gh pr checks`` declares the read scopes it needs.

    ``gh pr checks`` resolves the GraphQL ``statusCheckRollup`` field, which reads check
    runs (``checks: read``) and commit statuses (``statuses: read``). A Dependabot-triggered
    run gets exactly the permissions its workflow declares, so omitting either makes the
    field inaccessible and the step exits 1 - a red Actions run on a freshly bootstrapped
    repo's first Dependabot PR (#566).
    """
    wf_dir = PLUGIN_ROOT / "templates" / "github" / "workflows"
    for path in sorted(wf_dir.glob("*.yml")):
        text = path.read_text(encoding="utf-8")
        if "gh pr checks" not in text:
            continue
        rel = f"templates/github/workflows/{path.name}"
        block = re.search(r"^permissions:\n((?:[ \t]+\S.*\n)*)", text, re.MULTILINE)
        declared = block.group(1) if block else ""
        for scope in ("checks", "statuses"):
            if not re.search(rf"^\s+{scope}:\s*(read|write)\b", declared, re.MULTILINE):
                errors.append(
                    f"{rel}: runs `gh pr checks` but its top-level `permissions:` omits "
                    f"`{scope}: read` - the command resolves `statusCheckRollup`, which "
                    f"needs both `checks` and `statuses`, and a Dependabot-triggered run "
                    f"gets only the declared scopes, so the step fails outright (#566)."
                )


_TEMPLATE_USES = re.compile(r"^\s*(?:-\s+)?uses:\s*[\"']?(?P<ref>[^\s\"'#]+)", re.MULTILINE)
_EXACT_TAG_REF = re.compile(r"[\w.-]+/[\w./-]+@v\d+\.\d+\.\d+")


def check_template_action_refs(errors: list[str]) -> None:
    """Assert every shipped workflow ``uses:`` is an exact ``owner/repo@vX.Y.Z`` tag.

    A consumer locks the commit in its own ``actions.lock`` (scaffold MANIFEST ->
    "Lock every workflow you install or change"). A SHA hides the release from
    Dependabot's lockfile sync, and a partial tag like ``@v4`` drifts between
    installs - zizmor's ref-pin policy for this tier accepts both, so this is the gate.
    """
    wf_dir = PLUGIN_ROOT / "templates" / "github" / "workflows"
    for path in sorted(wf_dir.glob("*.yml")):
        text = path.read_text(encoding="utf-8")
        for m in _TEMPLATE_USES.finditer(text):
            ref = m.group("ref")
            if ref.startswith(("./", "$/")) or _EXACT_TAG_REF.fullmatch(ref):
                continue
            lineno = text.count("\n", 0, m.start("ref")) + 1
            errors.append(
                f"templates/github/workflows/{path.name}:{lineno}: `uses: {ref}` is not an "
                f"exact `owner/repo@vX.Y.Z` tag - shipped workflows reference actions by "
                f"exact tag and each consumer locks the commit in its actions.lock."
            )


_ROUTER_RULE = RULES_DIR / "00-router.md"
_NO_HELPER_ARM = "**No helper on disk**"
# Helpers whose op is a guarded tracker write: a host that ships only the skills
# (#944) has no copy, so the op must say how to do it without one or it has no
# legal path at all.
_GUARDED_HELPERS = ("issue-body.sh",)


def check_skills_only_fallback(errors: list[str]) -> None:
    """Assert skills-only hosts keep a legal path when the bundle is missing (#944)."""
    if RAW_BASE not in _ROUTER_RULE.read_text(encoding="utf-8"):
        errors.append(
            f"rules/{_ROUTER_RULE.name}: the skills-only fallback must name {RAW_BASE}, "
            f"the base gen_agent_skills.py rewrites shared files to"
        )
    for md in sorted(SKILLS_DIR.rglob("*.md")):
        body = md.read_text(encoding="utf-8")
        invoked = {m.group("script") for m in _SCRIPT_INVOCATION.finditer(_markdown_body(body))}
        for helper in sorted(invoked.intersection(_GUARDED_HELPERS)):
            if _NO_HELPER_ARM not in body:
                errors.append(
                    f"{md.relative_to(PLUGIN_ROOT)}: runs {helper} with no "
                    f"{_NO_HELPER_ARM} arm - a host without scripts/ has no path left"
                )


# --- check 15: fenced shell commands carry no unquoted glob ---

_SHELL_FENCE = re.compile(r"^[ \t]*```(sh|bash|shell|zsh)[ \t]*\n(.*?)^[ \t]*```", re.M | re.S)
_SHELL_GLOB_DOCS = ("skills/**/*.md", "templates/reference/**/*.md")


def unquoted_globs(script: str) -> list[tuple[int, str]]:
    """(line, word) for each word with a ``*`` or ``?`` outside quotes.

    Quote state carries across lines, so a multi-line single-quoted awk program is
    one word. ``[...]`` is not flagged: in this prose it is a placeholder (``[id]``).
    ``$?``, ``$*`` and ``${...}`` are parameters, not globs. Known gaps, absent
    today: ``case`` arms, ``$((a*b))`` and heredoc bodies would be flagged, and a
    glob inside ``"$(...)"`` reads as quoted, so it is missed.
    """
    hits: list[tuple[int, str]] = []
    quote = ""
    start = -1
    glob = False
    braces = 0
    i = 0
    while i < len(script):
        c = script[i]
        prev = script[i - 1] if i else ""
        if quote:
            if c == quote:
                quote = ""
            elif c == "\\" and quote == '"':
                i += 1
        elif braces:
            braces += {"{": 1, "}": -1}.get(c, 0)
        elif c.isspace() or c in ";|&()<>`":
            if glob:
                hits.append((script.count("\n", 0, start) + 1, script[start:i]))
            start, glob = -1, False
        elif c == "#" and start < 0:
            end = script.find("\n", i)
            i = len(script) if end < 0 else end
            continue
        else:
            if start < 0:
                start = i
            if c in "'\"":
                quote = c
            elif c == "\\":
                i += 1
            elif c == "{" and prev == "$":
                braces = 1
            elif c in "*?" and prev != "$":
                glob = True
        i += 1
    if glob:
        hits.append((script.count("\n", 0, start) + 1, script[start:]))
    return hits


def check_fenced_shell_globs(errors: list[str]) -> None:
    for pattern in _SHELL_GLOB_DOCS:
        for md in sorted(PLUGIN_ROOT.glob(pattern)):
            text = md.read_text(encoding="utf-8")
            for m in _SHELL_FENCE.finditer(text):
                first = text.count("\n", 0, m.start(2)) + 1
                for offset, word in unquoted_globs(m.group(2)):
                    errors.append(
                        f"{md.relative_to(PLUGIN_ROOT)}:{first + offset - 1}: unquoted glob "
                        f"`{word}` in a shell block - zsh's default nomatch aborts the command "
                        f"when it matches nothing. Test the directory and grep it with -r, or "
                        f"use find with a quoted -name pattern (#1034)"
                    )


# --- check 16: front doors load the rules when the session has none ---

RULES_FIRST_NOTE = (
    "**Rules first.** Check that your context holds the operating manual itself:\n"
    "the rules text headed `# Engineering Standards - Operating Manual`, with\n"
    "sections such as `## You are the router`. A mention of it, here or in a\n"
    "compaction summary, does not count. If it is absent (a host that runs no hooks,\n"
    "or hooks that stopped after a compaction), run `/steer:standards` before\n"
    "anything else, then continue here."
)


def check_front_doors_load_rules(errors: list[str]) -> None:
    """A forked skill never sees the session's rules, so it would load them every run."""
    for skill_md in sorted(SKILLS_DIR.glob("*/SKILL.md")):
        text = skill_md.read_text(encoding="utf-8")
        fm, _ = parse_frontmatter(text)
        if not fm or fm.get("user-invocable") is False or fm.get("context") == "fork":
            continue
        if skill_md.parent.name != "standards" and RULES_FIRST_NOTE not in text:
            errors.append(
                f"skills/{skill_md.parent.name}/SKILL.md: a front door without "
                f"check_standards.RULES_FIRST_NOTE - a session whose hooks stopped "
                f"runs it with no rules (#1023)"
            )


# --- check 17: skills loaded mid-run keep Edit and Write ---

MID_RUN_SKILLS = {
    "standards": "every inline front door and each queue/drive worker loads it first",
    "reference": "rules name /steer:reference <topic> for a session mid-implementation",
    "report": "rule 00 files a steer defect even when the work carries on",
    "doctor": "init and build run it, then keep writing the scaffold and spec",
    "audit": "roadmap from-gap runs /steer:audit spec, then edits intents",
}


def check_mid_run_skills_keep_edit(errors: list[str]) -> None:
    for name, why in sorted(MID_RUN_SKILLS.items()):
        fm, _ = parse_frontmatter((SKILLS_DIR / name / "SKILL.md").read_text(encoding="utf-8"))
        value = (fm or {}).get("disallowed-tools") or ""
        listed = value if isinstance(value, list) else str(value).split(",")
        blocked = {str(t).strip() for t in listed}
        for tool in sorted(blocked & {"Edit", "Write"}):
            errors.append(
                f"skills/{name}/SKILL.md: disallowed-tools removes {tool}, but {why} - "
                f"a subagent loses it for the rest of its run (#1079)"
            )


def run_checks(errors: list[str]) -> None:
    reg = load_registry(errors)
    skills = skill_names()
    check_when_to_use_format(errors)
    check_mode_markers(errors, skills)
    check_commands_gone(errors)
    check_command_refs(errors, skills)
    if reg:
        check_enums_md_agrees(errors, reg)
        check_token_membership(errors, reg)
        check_cross_field(errors, reg)
        check_crosswalk(errors, reg)
        check_ci_spec_gate_order(errors, reg)
    check_manifest(errors)
    check_manifest_reverse(errors)
    check_readme_inventory(errors, skills)
    check_enumeration_drift(errors, skills)
    check_authorization(errors)
    check_scaffold_version_copies(errors)
    check_payload_debranded(errors)
    check_noncallable_imperatives(errors)
    check_skill_script_grants(errors)
    check_executed_reference_calls(errors)
    check_skill_helper_sourcing(errors)
    check_workspace_task_namespace(errors)
    check_migration_precondition_converges(errors)
    check_gh_pr_checks_scopes(errors)
    check_template_action_refs(errors)
    check_internal_skill_reachability(errors, skills)
    check_skills_only_fallback(errors)
    check_fenced_shell_globs(errors)
    check_front_doors_load_rules(errors)
    check_mid_run_skills_keep_edit(errors)


def main() -> int:
    errors: list[str] = []
    run_checks(errors)
    if errors:
        print(f"check_standards: {len(errors)} problem(s) found:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1
    print("check_standards: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
