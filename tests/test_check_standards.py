"""Tests for scripts/check_standards.py."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import check_standards  # noqa: E402
from gen_agent_skills import ROOT_RESOLVE_NOTE  # noqa: E402


def test_real_standards_pass():
    """The live plugin satisfies every standards-consistency check."""
    errors: list[str] = []
    check_standards.run_checks(errors)
    assert errors == [], "\n".join(errors)


def test_registry_loads_expected_keys():
    errors: list[str] = []
    reg = check_standards.load_registry(errors)
    assert errors == []
    for key in ("feature_status", "question_status", "issue_state", "next_action", "adr_status"):
        assert reg.get(key), f"registry missing {key}"
    assert "cancelled" in reg["issue_state"]
    assert "draft" in reg["feature_status"]
    assert "proposed" not in reg["feature_status"]


def test_is_subcommand_leading():
    f = check_standards._is_subcommand_leading
    assert f("[start | resume | status | finish] [#issue ...]") is True
    assert f("[capture | triage | brainstorm] [#issue | feature-id]") is True
    # positional default (feature-id) -> not subcommand-leading
    assert f("[feature-id | approve <feature-id> | validate [feature-id]]") is False
    # `<op>` sublayer -> not subcommand-leading
    assert f("[issue <op> | pull | push] [#issue | feature-id]") is False
    assert f("[idea or product description]") is False


def test_hint_subcommands():
    f = check_standards._hint_subcommands
    assert f("[start | resume | status | finish] [#issue ...]") == {
        "start",
        "resume",
        "status",
        "finish",
    }
    # placeholders (feature-id) excluded; `approve <feature-id>` keeps the verb
    assert f("[feature-id | approve <feature-id> | validate [feature-id | --all]]") == {
        "approve",
        "validate",
    }
    # free-text placeholder yields no subcommands
    assert f("[idea or product description]") == set()


def test_strip_category():
    f = check_standards._strip_category
    assert f("Blocking now (L2)") == "Blocking now"
    assert f("Complete - no action required (L7)") == "Complete"
    assert f("Required before initial production") == "Required before initial production"


def test_deprecated_next_action_regex():
    rx = check_standards._DEPRECATED_NEXT_ACTION
    assert rx.search("Required before production")  # the removed category
    assert not rx.search("Required before production release")  # the new one
    assert not rx.search("Required before initial production")


# --- check 10: enumeration-drift guard ---


def test_sessionstart_hook_basenames_matches_hooks_json():
    """The parser pins the live SessionStart roster (the checks
    session-checks.sh orchestrates are not registered individually)."""
    names = check_standards._sessionstart_hook_basenames()
    assert "inject-standards.sh" in names
    assert "session-checks.sh" in names
    assert "orient-session.sh" in names
    assert "surface-faults.sh" not in names  # orchestrated, not registered
    assert "check-changes-requested.sh" in names  # async, so not orchestrated
    assert len(names) == 4  # bump if a SessionStart hook is added/removed


def test_session_subchecks_parses_the_orchestrator_roster():
    """The sub-checks are gated too: hooks.json names only `session-checks.sh`, so
    deriving the CROSS-SURFACE.md roster from registration alone left every child
    unenforced - the orchestrator tells authors to update that roster."""
    subs = check_standards._session_subchecks()
    assert "surface-faults.sh" in subs
    assert "check-worktree-trust.sh" in subs
    # The orchestrator itself is not one of its own children.
    assert "session-checks.sh" not in subs
    assert len(subs) == 7  # bump when a session sub-check is added/removed


def test_live_subcheck_roster_is_in_cross_surface():
    """Every sub-check the shipped orchestrator runs is named in CROSS-SURFACE.md."""
    subs = check_standards._session_subchecks()
    assert subs, "parser returned nothing - the roster gate would silently pass"
    text = check_standards.CROSS_SURFACE.read_text(encoding="utf-8")
    for name in sorted(subs):
        assert name in text, f"CROSS-SURFACE.md roster omits {name}"


def test_token_present_respects_word_boundary():
    f = check_standards._token_present
    assert f("spec-scaffold", "uses spec-scaffold here")
    # `spec` must NOT be satisfied by `spec-scaffold`
    assert not f("spec", "only spec-scaffold is mentioned")
    assert f("spec", "the spec is ready")


def _patch_enum_sources(monkeypatch, tmp_path: Path, *, rules, claude, cross, subchecks=()):
    """Point the guard's file/dir globals at temp fixtures.

    `subchecks` stubs the session-checks.sh roster; it defaults to empty so a test
    that does not care about it isn't measured against the real orchestrator.
    """
    rules_dir = tmp_path / "rules"
    rules_dir.mkdir()
    for stem in rules:
        (rules_dir / f"{stem}.md").write_text("x", encoding="utf-8")
    claude_md = tmp_path / "CLAUDE.md"
    claude_md.write_text(claude, encoding="utf-8")
    cross_md = tmp_path / "CROSS-SURFACE.md"
    cross_md.write_text(cross, encoding="utf-8")
    monkeypatch.setattr(check_standards, "RULES_DIR", rules_dir)
    monkeypatch.setattr(check_standards, "CLAUDE_MD", claude_md)
    monkeypatch.setattr(check_standards, "CROSS_SURFACE", cross_md)
    monkeypatch.setattr(check_standards, "_session_subchecks", lambda: set(subchecks))


def test_enumeration_drift_clean(monkeypatch, tmp_path: Path):
    _patch_enum_sources(
        monkeypatch,
        tmp_path,
        rules=["00-a", "10-b"],
        claude="skills/ alpha, beta (no commands/",
        cross="(2 files)\ninject-standards.sh",
    )
    monkeypatch.setattr(
        check_standards, "_sessionstart_hook_basenames", lambda: {"inject-standards.sh"}
    )
    errors: list[str] = []
    check_standards.check_enumeration_drift(errors, {"alpha", "beta"})
    assert errors == []


def test_enumeration_drift_catches_each_surface(monkeypatch, tmp_path: Path):
    # The /steer:standards rule enumeration was removed (#276); the guard still
    # covers the CLAUDE.md skills/ list and the CROSS-SURFACE.md rule count + hook
    # roster.
    _patch_enum_sources(
        monkeypatch,
        tmp_path,
        rules=["00-a", "10-b"],
        claude="skills/ alpha (no commands/",  # missing beta
        cross="(1 files)\n",  # wrong count + missing hook
    )
    monkeypatch.setattr(
        check_standards, "_sessionstart_hook_basenames", lambda: {"inject-standards.sh"}
    )
    errors: list[str] = []
    check_standards.check_enumeration_drift(errors, {"alpha", "beta"})
    joined = "\n".join(errors)
    assert "CLAUDE.md" in joined and "beta" in joined
    assert "(1 files)" in joined  # count mismatch reported
    assert "inject-standards.sh" in joined  # missing hook reported


def test_enumeration_drift_catches_missing_subcheck(monkeypatch, tmp_path: Path):
    """An orchestrated sub-check missing from the roster is reported, and named as
    orchestrated rather than registered so the fix is unambiguous."""
    _patch_enum_sources(
        monkeypatch,
        tmp_path,
        rules=["00-a"],
        claude="skills/ alpha (no commands/",
        cross="(1 files)\ninject-standards.sh\ncheck-graduation.sh",
        subchecks=["check-graduation.sh", "check-newthing.sh"],
    )
    monkeypatch.setattr(
        check_standards, "_sessionstart_hook_basenames", lambda: {"inject-standards.sh"}
    )
    errors: list[str] = []
    check_standards.check_enumeration_drift(errors, {"alpha"})
    joined = "\n".join(errors)
    assert "check-newthing.sh" in joined
    assert "orchestrated by session-checks.sh" in joined
    assert "check-graduation.sh" not in joined  # already in the roster


def test_enumeration_drift_skill_count_and_buckets_clean(monkeypatch, tmp_path: Path):
    # CROSS-SURFACE.md carries a **Skills** (N) count and a section 5 PO/Engineer bucket
    # partition; both must agree with the skills on disk.
    _patch_enum_sources(
        monkeypatch,
        tmp_path,
        rules=["00-a", "10-b"],
        claude="skills/ alpha, beta (no commands/",
        cross=(
            "(2 files)\n"
            "**Skills** (2)\n"
            "- **PO-appropriate:** `alpha`.\n"
            "- **Engineer-oriented (noise for POs):** `beta`.\n\n"
            "inject-standards.sh\n"
        ),
    )
    monkeypatch.setattr(
        check_standards, "_sessionstart_hook_basenames", lambda: {"inject-standards.sh"}
    )
    errors: list[str] = []
    check_standards.check_enumeration_drift(errors, {"alpha", "beta"})
    assert errors == []


def test_enumeration_drift_catches_skill_count_and_bucket_faults(monkeypatch, tmp_path: Path):
    # Wrong count, an omitted skill, a bucket naming a non-skill, and a skill in
    # both buckets are each reported. This is the drift that shipped as "22" when
    # /steer:help (the 23rd skill) landed.
    _patch_enum_sources(
        monkeypatch,
        tmp_path,
        rules=["00-a", "10-b"],
        claude="skills/ alpha, beta, gamma (no commands/",
        cross=(
            "(2 files)\n"  # rule count OK
            "**Skills** (2)\n"  # WRONG: disk has 3
            "- **PO-appropriate:** `alpha`, `beta`.\n"
            "- **Engineer-oriented (noise):** `beta`, `delta`.\n\n"  # beta overlaps, delta unknown
            "inject-standards.sh\n"  # hook OK
        ),
    )
    monkeypatch.setattr(
        check_standards, "_sessionstart_hook_basenames", lambda: {"inject-standards.sh"}
    )
    errors: list[str] = []
    check_standards.check_enumeration_drift(errors, {"alpha", "beta", "gamma"})
    joined = "\n".join(errors)
    assert "skill count says (2)" in joined  # count mismatch
    assert "gamma" in joined  # omitted skill
    assert "delta" in joined  # non-skill named
    assert "both PO-appropriate" in joined  # overlap


def _write_skill(
    skills_dir: Path, name: str, frontmatter: str, body: str, *, extra: dict[str, str] | None = None
) -> None:
    d = skills_dir / name
    d.mkdir(parents=True)
    (d / "SKILL.md").write_text(f"---\nname: {name}\n{frontmatter}---\n{body}\n", encoding="utf-8")
    for fname, content in (extra or {}).items():
        (d / fname).write_text(content, encoding="utf-8")


def test_skill_script_grants_flags_uncovered_and_missing(monkeypatch, tmp_path: Path):
    skills = tmp_path / "skills"
    skills.mkdir()
    # (a) invokes a script, grant present and matching -> clean
    _write_skill(
        skills,
        "granted",
        'allowed-tools:\n  - Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" *)\n',
        'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" .`',
    )
    # (b) invokes a script but no grant covers it -> error
    _write_skill(
        skills,
        "ungranted",
        "allowed-tools:\n  - Bash(git status *)\n",
        'Run `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold_reconcile.py" auto x y --apply`',
    )
    # (c) invokes a script but declares no allowed-tools at all -> error
    _write_skill(
        skills,
        "toolless",
        "",
        'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/template-reconcile.sh" a b`',
    )
    # (d) runs no plugin script -> never flagged (even with no allowed-tools)
    _write_skill(skills, "prose", "", "This skill just talks about `mise run dev:setup`.")
    # (e) run step lives in a secondary body file (PROCEDURE.md), grants only in
    #     SKILL.md - must still be scanned (the adopt #266 regression).
    _write_skill(
        skills,
        "factored",
        "allowed-tools:\n  - Bash(git status *)\n",
        "See PROCEDURE.md.",
        extra={"PROCEDURE.md": 'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/template-reconcile.sh" x`'},
    )
    # (f) grant names the script but under the WRONG interpreter -> not covered.
    _write_skill(
        skills,
        "wronginterp",
        'allowed-tools:\n  - Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold_reconcile.py" *)\n',
        'Run `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold_reconcile.py" x`',
    )
    # (g) target-repo script (no ${CLAUDE_PLUGIN_ROOT}) -> never a plugin grant.
    _write_skill(skills, "targetrepo", "", "Run `sh scripts/setup.sh` in the product repo.")

    monkeypatch.setattr(check_standards, "SKILLS_DIR", skills)
    errors: list[str] = []
    check_standards.check_skill_script_grants(errors)
    joined = "\n".join(errors)

    assert "skills/granted/SKILL.md" not in joined
    assert "skills/prose/SKILL.md" not in joined
    assert "skills/targetrepo/SKILL.md" not in joined
    assert "skills/ungranted/SKILL.md" in joined and "scaffold_reconcile.py" in joined
    assert "skills/toolless/SKILL.md" in joined and "template-reconcile.sh" in joined
    assert "skills/factored/SKILL.md" in joined and "template-reconcile.sh" in joined
    assert "skills/wronginterp/SKILL.md" in joined
    # factored also lacks the root note its PROCEDURE.md call needs (#1010).
    assert any("skills/factored/" in e and "read after load" in e for e in errors)
    assert len(errors) == 5


def test_skill_script_grants_survives_malformed_frontmatter(monkeypatch, tmp_path: Path):
    """A script-running skill with unparseable frontmatter must not crash the check."""
    skills = tmp_path / "skills"
    skills.mkdir()
    d = skills / "broken"
    d.mkdir()
    # No closing frontmatter fence -> parse_frontmatter returns (None, error).
    (d / "SKILL.md").write_text(
        'name: broken\nRun `sh "${CLAUDE_PLUGIN_ROOT}/scripts/template-reconcile.sh" x`\n',
        encoding="utf-8",
    )
    monkeypatch.setattr(check_standards, "SKILLS_DIR", skills)
    errors: list[str] = []
    check_standards.check_skill_script_grants(errors)  # must not raise
    assert any("broken" in e for e in errors)


def test_skill_script_grants_require_anchored_grant_and_literal_call(monkeypatch, tmp_path: Path):
    """#1010: the grant is matched literally against the command string, so an
    unanchored grant over-matches and a differently spelled call under-matches."""
    skills = tmp_path / "skills"
    skills.mkdir()
    call = 'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" .`'
    _write_skill(
        skills, "unanchored", "allowed-tools:\n  - Bash(sh *scripts/scan-prereqs.sh*)\n", call
    )
    _write_skill(
        skills,
        "pyunanchored",
        "allowed-tools:\n  - Bash(python3 *scripts/scaffold_reconcile.py*)\n",
        'Run `python3 "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold_reconcile.py" x`',
    )
    anchored = 'allowed-tools:\n  - Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" *)\n'
    _write_skill(
        skills, "unquoted", anchored, "Run `sh ${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh .`"
    )
    _write_skill(
        skills, "unbraced", anchored, 'Run `sh "$CLAUDE_PLUGIN_ROOT/scripts/scan-prereqs.sh" .`'
    )
    _write_skill(
        skills,
        "continued",
        anchored,
        '```sh\nsh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" \\\n  .\n```',
    )
    _write_skill(skills, "noscriptsdir", "allowed-tools:\n  - Bash(sh *scan-prereqs.sh*)\n", call)
    _write_skill(
        skills, "closedquote", anchored, 'Run `sh "${CLAUDE_PLUGIN_ROOT}"/scripts/scan-prereqs.sh`'
    )
    _write_skill(
        skills, "twospaces", anchored, 'Run `sh  "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh"`'
    )
    _write_skill(
        skills,
        "secondcall",
        anchored,
        f"{call[:-1]} && sh ${{CLAUDE_PLUGIN_ROOT}}/scripts/scan-prereqs.sh x`",
    )
    # A frontmatter grant spelled like a call must not count as one: if it did,
    # the python3 grant here would mask the uncovered sh call in the body.
    _write_skill(
        skills,
        "fmgrant",
        "allowed-tools:\n"
        '  - Bash(python3 "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold_reconcile.py" *)\n',
        'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold_reconcile.py"`',
    )
    _write_skill(skills, "blanket", anchored + "  - Bash(sh *scripts/*)\n", call)
    _write_skill(
        skills,
        "wrapped",
        anchored,
        'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh"\n  .` now.',
    )
    _write_skill(skills, "repolocal", anchored + "  - Bash(sh scripts/setup.sh *)\n", call)
    _write_skill(skills, "clean", anchored, call)
    _write_skill(skills, "zsh", "", "Run `zsh scripts/x.sh` in the product repo.")

    monkeypatch.setattr(check_standards, "SKILLS_DIR", skills)
    errors: list[str] = []
    check_standards.check_skill_script_grants(errors)

    def hits(name: str) -> list[str]:
        return [e for e in errors if f"skills/{name}/" in e]

    assert not hits("clean")
    assert not hits("zsh")
    assert not hits("repolocal")
    for name in ("unanchored", "pyunanchored", "noscriptsdir", "blanket"):
        assert any("not anchored" in e for e in hits(name)), name
    for name in ("unquoted", "unbraced", "closedquote", "twospaces", "secondcall"):
        assert any("without the exact" in e for e in hits(name)), name
    for name in ("continued", "wrapped"):
        assert any("split across lines" in e for e in hits(name)), name
    assert any("no allowed-tools grant covers" in e for e in hits("fmgrant"))


def test_executed_reference_calls_hold_the_grant_spelling(monkeypatch, tmp_path: Path):
    root = tmp_path / "plugin"
    (root / "templates/reference").mkdir(parents=True)
    (root / "templates/reference/OK.md").write_text(
        'sh "${CLAUDE_PLUGIN_ROOT}/scripts/template-reconcile.sh" a b\n', encoding="utf-8"
    )
    (root / "templates/reference/BAD.md").write_text(
        'sh "$CLAUDE_PLUGIN_ROOT/scripts/template-reconcile.sh" \\\n  a b\n', encoding="utf-8"
    )
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", root)
    errors: list[str] = []
    check_standards.check_executed_reference_calls(errors)
    assert len(errors) == 1 and "BAD.md" in errors[0]


def _write_wf(root: Path, body: str) -> None:
    wf = root / "templates" / "github" / "workflows"
    wf.mkdir(parents=True, exist_ok=True)
    (wf / "dependabot-auto-merge.yml").write_text(body, encoding="utf-8")


_WF_WITH_SCOPES = """on: pull_request

permissions:
  contents: write
  pull-requests: write
  checks: read
  statuses: read

jobs:
  m:
    steps:
      - run: gh pr checks "$PR_URL" --watch --required --fail-fast
"""


_WF_WITHOUT_GH_PR_CHECKS = """on: push

permissions:
  contents: read

jobs:
  m:
    steps:
      - run: echo hi
"""


def test_gh_pr_checks_scopes_accepts_declared_scopes(monkeypatch, tmp_path: Path):
    _write_wf(tmp_path, _WF_WITH_SCOPES)
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_gh_pr_checks_scopes(errors)
    assert errors == []


def test_gh_pr_checks_scopes_catches_the_566_regression(monkeypatch, tmp_path: Path):
    """The pre-fix permissions block - the one that failed on the first Dependabot PR."""
    _write_wf(tmp_path, _WF_WITH_SCOPES.replace("  checks: read\n  statuses: read\n", ""))
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_gh_pr_checks_scopes(errors)
    assert len(errors) == 2
    assert any("`checks: read`" in e for e in errors)
    assert any("`statuses: read`" in e for e in errors)


def test_gh_pr_checks_scopes_ignores_workflows_that_do_not_run_it(monkeypatch, tmp_path: Path):
    _write_wf(tmp_path, _WF_WITHOUT_GH_PR_CHECKS)
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_gh_pr_checks_scopes(errors)
    assert errors == []


_WF_USES = """jobs:
  ci:
    steps:
      - uses: actions/checkout@v7.0.1 # zizmor: ignore[artipacked]
      - name: Setup
        uses: "jdx/mise-action@v4.3.0"
      - uses: ./.github/actions/build
      - uses: $/.github/actions/lint
"""


def test_template_action_refs_accepts_exact_tags_and_local_actions(monkeypatch, tmp_path: Path):
    _write_wf(tmp_path, _WF_USES)
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_template_action_refs(errors)
    assert errors == []


def test_template_action_refs_rejects_shas_and_partial_tags(monkeypatch, tmp_path: Path):
    sha = "3d3c42e5aac5ba805825da76410c181273ba90b1"
    body = _WF_USES.replace("checkout@v7.0.1", f"checkout@{sha}").replace(
        "mise-action@v4.3.0", "mise-action@v4"
    )
    _write_wf(tmp_path, body)
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_template_action_refs(errors)
    assert len(errors) == 2
    assert f"actions/checkout@{sha}" in errors[0] and ":4:" in errors[0]
    assert "jdx/mise-action@v4`" in errors[1] and ":6:" in errors[1]


def test_parse_modes_defaults_owner_to_the_mode_name():
    f = check_standards._parse_modes
    assert f("init,adopt,sync") == {"init": "init", "adopt": "adopt", "sync": "sync"}
    assert f("default,capabilities=help") == {"default": "default", "capabilities": "help"}
    assert f("this-week, feature=explain") == {"this-week": "this-week", "feature": "explain"}


def _reachability_fixture(tmp_path: Path) -> tuple[Path, Path]:
    """A miniature v7 surface: two front doors, one absorbed skill, one gateway,
    one rule-reached skill - enough for every verdict check 14 can reach."""
    skills = tmp_path / "skills"
    skills.mkdir()
    _write_skill(skills, "setup", "", "<!-- steer:modes init,protect -->")
    _write_skill(skills, "status", "", "<!-- steer:modes this-week,feature=explain -->")
    for name in ("init", "protect", "explain", "gateway", "ruled"):
        _write_skill(skills, name, "user-invocable: false\n", "internal")
    rules = tmp_path / "rules"
    rules.mkdir()
    (rules / "53-automation.md").write_text(
        "Scaffold loops with `/steer:ruled`.\n", encoding="utf-8"
    )
    return skills, rules


def _run_reachability(monkeypatch, skills: Path, rules: Path, **overrides) -> list[str]:
    monkeypatch.setattr(check_standards, "SKILLS_DIR", skills)
    monkeypatch.setattr(check_standards, "RULES_DIR", rules)
    monkeypatch.setattr(
        check_standards, "GATEWAY_SKILLS", overrides.get("gateways", {"gateway": "called by setup"})
    )
    monkeypatch.setattr(
        check_standards, "RULE_REACHED_SKILLS", overrides.get("ruled", {"ruled": "rule 53"})
    )
    # The MODEL_ONLY cross-check reads the real plugin script; point it at the
    # fixture's own copy so the two sets agree under the patched RULE_REACHED set.
    plugin = skills.parent
    (plugin / "scripts").mkdir(exist_ok=True)
    names = " ".join(sorted(overrides.get("ruled", {"ruled": ""})))
    (plugin / "scripts/scan-invocations.sh").write_text(
        f'MODEL_ONLY=" {overrides.get("model_only", names)} "\n', encoding="utf-8"
    )
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", plugin)
    errors: list[str] = []
    check_standards.check_internal_skill_reachability(errors, {d.name for d in skills.iterdir()})
    return errors


def test_reachability_clean_surface(monkeypatch, tmp_path: Path):
    skills, rules = _reachability_fixture(tmp_path)
    assert _run_reachability(monkeypatch, skills, rules) == []


def test_reachability_catches_a_stranded_skill(monkeypatch, tmp_path: Path):
    """An internal skill no marker names and no exemption covers is unreachable."""
    skills, rules = _reachability_fixture(tmp_path)
    _write_skill(skills, "orphan", "user-invocable: false\n", "nobody routes here")
    errors = _run_reachability(monkeypatch, skills, rules)
    assert len(errors) == 1
    assert "skills/orphan/SKILL.md" in errors[0] and "unreachable" in errors[0]


def test_reachability_catches_two_front_doors(monkeypatch, tmp_path: Path):
    skills, rules = _reachability_fixture(tmp_path)
    (skills / "setup/SKILL.md").write_text(
        "---\nname: setup\n---\n<!-- steer:modes init,protect,feature=explain -->\n",
        encoding="utf-8",
    )
    errors = _run_reachability(monkeypatch, skills, rules)
    assert len(errors) == 1
    assert "skills/explain/SKILL.md" in errors[0] and "['setup', 'status']" in errors[0]


def test_reachability_catches_a_stale_annotation(monkeypatch, tmp_path: Path):
    """`mode=owner` naming a public skill or no skill is a claim on nothing."""
    skills, rules = _reachability_fixture(tmp_path)
    (skills / "status/SKILL.md").write_text(
        "---\nname: status\n---\n<!-- steer:modes this-week,feature=setup -->\n", encoding="utf-8"
    )
    errors = _run_reachability(monkeypatch, skills, rules)
    joined = "\n".join(errors)
    assert "'feature=setup'" in joined  # the annotation itself
    assert "skills/explain/SKILL.md" in joined  # and explain is now stranded


def test_reachability_catches_double_classification(monkeypatch, tmp_path: Path):
    """A skill with a front door needs no exemption - carrying both hides a move."""
    skills, rules = _reachability_fixture(tmp_path)
    errors = _run_reachability(
        monkeypatch, skills, rules, gateways={"gateway": "called by setup", "init": "stale"}
    )
    assert len(errors) == 1
    assert "skills/init/SKILL.md" in errors[0] and "needs no exemption" in errors[0]


def test_reachability_requires_the_rule_to_name_its_skill(monkeypatch, tmp_path: Path):
    """The rule-reached exemption asserts its reason instead of recording it."""
    skills, rules = _reachability_fixture(tmp_path)
    (rules / "53-automation.md").write_text("The automation opt-in lives here.\n", encoding="utf-8")
    errors = _run_reachability(monkeypatch, skills, rules)
    assert len(errors) == 1
    assert "no rule names '/steer:ruled'" in errors[0]


def test_reachability_catches_model_only_drift(monkeypatch, tmp_path: Path):
    skills, rules = _reachability_fixture(tmp_path)
    errors = _run_reachability(monkeypatch, skills, rules, model_only="")
    assert len(errors) == 1
    assert "MODEL_ONLY" in errors[0]


def test_reachability_catches_an_exemption_on_a_public_skill(monkeypatch, tmp_path: Path):
    """An exemption naming a skill users can type is stale, not an exemption."""
    skills, rules = _reachability_fixture(tmp_path)
    errors = _run_reachability(
        monkeypatch, skills, rules, gateways={"gateway": "called by setup", "setup": "stale"}
    )
    assert len(errors) == 1
    assert "'setup' is exempted" in errors[0]


def test_inner_wildcard_allows_flags_only_a_wildcard_before_the_tail():
    allow = {
        "Bash(sh *scripts/issue-body.sh*)",
        "Bash(git push*--force*)",
        "Bash(git status:*)",
        "Bash(git push)",
        "Bash(gh pr create*)",
        "mcp__github__issue_read",
        "Bash",
        "Bash(*)",
        "Bash(*:*)",
        "Bash(sh *:*)",
    }
    assert sorted(check_standards._inner_wildcard_allows(allow)) == [
        "Bash",
        "Bash(*)",
        "Bash(*:*)",
        "Bash(git push*--force*)",
        "Bash(sh *:*)",
        "Bash(sh *scripts/issue-body.sh*)",
    ]


def test_scaffold_settings_has_no_inner_wildcard_allow():
    settings = check_standards.PLUGIN_ROOT / "templates/scaffold/claude/settings.json"
    perms = json.loads(settings.read_text(encoding="utf-8"))["permissions"]
    assert check_standards._inner_wildcard_allows(set(perms["allow"])) == []


def test_arbitrary_exec_allows_flags_interpreters_not_named_verbs():
    allow = {
        "Bash(python3:*)",
        "Bash(uv run:*)",
        "Bash(uv run *)",
        "Bash(find:*)",
        "Bash(sed:*)",
        "Bash(uv run pytest:*)",
        "Bash(sed -n:*)",
        "Bash(python3 -c:*)",
        "Bash(rg --pre:*)",
        "Bash(sedx:*)",
        "Bash(cat:*)",
        "mcp__github__issue_read",
    }
    assert sorted(check_standards._arbitrary_exec_allows(allow)) == [
        "Bash(find:*)",
        "Bash(python3 -c:*)",
        "Bash(python3:*)",
        "Bash(rg --pre:*)",
        "Bash(sed -n:*)",
        "Bash(sed:*)",
        "Bash(uv run *)",
        "Bash(uv run:*)",
    ]


def test_scaffold_settings_keeps_readers_off_the_classifier():
    settings = check_standards.PLUGIN_ROOT / "templates/scaffold/claude/settings.json"
    allow = set(json.loads(settings.read_text(encoding="utf-8"))["permissions"]["allow"])
    assert check_standards._arbitrary_exec_allows(allow) == []
    for reader in ("Bash(cat:*)", "Bash(head:*)", "Bash(grep:*)", "Bash(wc:*)"):
        assert reader in allow


def _errors_without(monkeypatch, tmp_path: Path, tier: str, dropped: str | None, verb: str):
    src = check_standards.PLUGIN_ROOT / "templates/scaffold/claude/settings.json"
    data = json.loads(src.read_text(encoding="utf-8"))
    if dropped:
        data["permissions"][tier].remove(dropped)
    dst = tmp_path / "templates/scaffold/claude/settings.json"
    dst.parent.mkdir(parents=True)
    dst.write_text(json.dumps(data), encoding="utf-8")
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_authorization(errors)
    return [e for e in errors if verb in e]


def test_scaffold_settings_allows_plain_git_rm_behind_its_asks(monkeypatch, tmp_path: Path):
    assert _errors_without(monkeypatch, tmp_path, "ask", None, "git rm") == []


@pytest.mark.parametrize("dropped", check_standards.GIT_RM_ASKS)
def test_scaffold_settings_flags_a_missing_git_rm_ask(monkeypatch, tmp_path: Path, dropped):
    errors = _errors_without(monkeypatch, tmp_path, "ask", dropped, "git rm")
    assert len(errors) == 1 and dropped in errors[0]


@pytest.mark.parametrize("dropped", check_standards.GIT_PUSH_DENIES)
def test_scaffold_settings_flags_a_missing_git_push_deny(monkeypatch, tmp_path: Path, dropped):
    errors = _errors_without(monkeypatch, tmp_path, "deny", dropped, "git push")
    assert len(errors) == 1 and dropped in errors[0]


def _denied(command: str) -> bool:
    """Claude Code's documented match: `*` is any text, a trailing `:*` is a prefix."""
    settings = check_standards.PLUGIN_ROOT / "templates/scaffold/claude/settings.json"
    rules = json.loads(settings.read_text(encoding="utf-8"))["permissions"]["deny"]
    for rule in rules:
        inner = re.sub(r":\*$", "*", rule.removeprefix("Bash(").removesuffix(")"))
        if re.fullmatch(".*".join(map(re.escape, inner.split("*"))), command, re.S):
            return True
    return False


@pytest.mark.parametrize(
    "command",
    [
        "git push origin issue/1-x --force-with-lease",
        "git push origin issue/1-x -f",
        "git push origin HEAD -f",
        "git push origin issue/1-x -uf",
        "git push origin +issue/1-x",
        'git push origin "+issue/1-x"',
        "git push origin '+HEAD:issue/1-x'",
        "git push origin --delete issue/1-x",
        "git push origin -d issue/1-x",
        "git push origin :issue/1-x",
    ],
)
def test_scaffold_denies_every_spelling_that_rewrites_a_remote_branch(command: str):
    assert _denied(command)


@pytest.mark.parametrize(
    "command",
    [
        "git push",
        "git push origin issue/1-fix-dead-flag",
        "git push -u origin issue/1-x",
        "git push --set-upstream origin issue/1-x",
        "git push origin HEAD:issue/1-x",
        "git push origin HEAD:refs/heads/issue/1-x",
        "git push origin issue/1-x --follow-tags",
        "git push origin issue/1-x --dry-run",
    ],
)
def test_scaffold_leaves_an_ordinary_push_alone(command: str):
    assert not _denied(command)


def _fallback_tree(monkeypatch, tmp_path: Path, *, rule: str, ops: str) -> list[str]:
    rule_md = tmp_path / "00-router.md"
    rule_md.write_text(rule, encoding="utf-8")
    skill = tmp_path / "skills" / "tracker-sync"
    skill.mkdir(parents=True)
    (skill / "OPERATIONS.md").write_text(ops, encoding="utf-8")
    monkeypatch.setattr(check_standards, "_ROUTER_RULE", rule_md)
    monkeypatch.setattr(check_standards, "SKILLS_DIR", tmp_path / "skills")
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_skills_only_fallback(errors)
    return errors


_RUNS_HELPER = 'run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/issue-body.sh" marker-set <n>`\n'


def test_skills_only_fallback_clean(monkeypatch, tmp_path: Path):
    errors = _fallback_tree(
        monkeypatch,
        tmp_path,
        rule=f"read it from `{check_standards.RAW_BASE}/<path>`\n",
        ops=_RUNS_HELPER + "**No helper on disk**: build it by hand.\n",
    )
    assert errors == []


def test_skills_only_fallback_flags_missing_arm_and_url(monkeypatch, tmp_path: Path):
    errors = _fallback_tree(
        monkeypatch, tmp_path, rule="read it from somewhere\n", ops=_RUNS_HELPER
    )
    assert len(errors) == 2
    assert "00-router.md" in errors[0]
    assert "issue-body.sh" in errors[1]


def test_skill_reading_helper_calls_after_load_carries_the_root_note(monkeypatch, tmp_path: Path):
    """#1010: ${CLAUDE_PLUGIN_ROOT} is filled in only in SKILL.md, so a skill whose
    granted helper is called from another file must tell the agent to write it in."""
    skills = tmp_path / "skills"
    skills.mkdir()
    grant = 'allowed-tools:\n  - Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" *)\n'
    proc = {"PROCEDURE.md": 'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh" .`'}
    _write_skill(skills, "missing", grant, "See PROCEDURE.md.", extra=proc)
    _write_skill(skills, "noted", grant, f"{ROOT_RESOLVE_NOTE}\n\nSee PROCEDURE.md.", extra=proc)
    _write_skill(
        skills, "inline", grant, 'Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-prereqs.sh"`'
    )

    monkeypatch.setattr(check_standards, "SKILLS_DIR", skills)
    monkeypatch.setattr(check_standards, "_EXECUTED_REFERENCE_GLOBS", ())
    errors: list[str] = []
    check_standards.check_skill_script_grants(errors)
    assert [e for e in errors if "read after load" in e] == [
        e for e in errors if "skills/missing/" in e
    ]
    assert any("skills/missing/" in e for e in errors)


# The three fenced commands origin/main shipped before #1034, verbatim.
OLD_UNQUOTED_GLOB_SNIPPETS = [
    (
        "grep -rn -A8 '^### Q-' spec/vision.md spec/features/*/intent.md \\\n"
        "  spec/PRODUCTIONIZATION.md 2>/dev/null\n",
        [(1, "spec/features/*/intent.md")],
    ),
    (
        "set -- apps/*/Dockerfile\n"
        'test -f .github/dependabot.yml && awk -v apps="$([ -f "$1" ] && echo 1)" \'\n'
        "  /^[[:space:]]*groups:/ { grp = 1 }\n"
        "' .github/dependabot.yml\n",
        [(1, "apps/*/Dockerfile")],
    ),
    (
        "grep -lE '`HISTORY\\.md`|\\[HISTORY entry' \\\n"
        "  CLAUDE.md spec/PRODUCT.md spec/sources/*/source.md 2>/dev/null\n",
        [(2, "spec/sources/*/source.md")],
    ),
]


def test_unquoted_globs_flags_the_old_snippets():
    for script, expected in OLD_UNQUOTED_GLOB_SNIPPETS:
        assert check_standards.unquoted_globs(script) == expected


def test_unquoted_globs_passes_quoted_and_parameter_forms():
    for script in [
        "find spec/sources -name 'source.md' -exec grep -l x {} +",
        "find .github/workflows \\( -name '*.yml' -o -name \"*.yaml\" \\)",
        "awk '\n  /^[[:space:]]*x*/ { n++ }\n' f",
        'echo "$?" $? $* "${x%%*}" ${y#*/}',
        "grep -rlE --include='*.md' 'a|b' spec/learnings",
        "ls \\*.md  # a comment with *.md",
        "sh scripts/template-reconcile.sh spec/features/[id]/intent.md",
    ]:
        assert check_standards.unquoted_globs(script) == [], script


def test_fenced_shell_globs_scans_indented_fences_only(monkeypatch, tmp_path: Path):
    doc = tmp_path / "skills/demo/SKILL.md"
    doc.parent.mkdir(parents=True)
    doc.write_text(
        "Prose naming `spec/features/*/intent.md` is fine.\n\n"
        "1. Step:\n\n   ```sh\n   echo ok\n   grep x spec/*.md\n   ```\n\n"
        "```text\nls *.md\n```\n",
        encoding="utf-8",
    )
    monkeypatch.setattr(check_standards, "PLUGIN_ROOT", tmp_path)
    errors: list[str] = []
    check_standards.check_fenced_shell_globs(errors)
    assert len(errors) == 1
    assert errors[0].startswith("skills/demo/SKILL.md:7: unquoted glob `spec/*.md`")


def _door_errors(monkeypatch, tmp_path: Path, skills: dict[str, tuple[str, str]]) -> list[str]:
    root = tmp_path / "skills"
    root.mkdir()
    for name, (frontmatter, body) in skills.items():
        _write_skill(root, name, frontmatter, body)
    monkeypatch.setattr(check_standards, "SKILLS_DIR", root)
    errors: list[str] = []
    check_standards.check_front_doors_load_rules(errors)
    return errors


def test_front_door_without_rules_note_is_flagged(monkeypatch, tmp_path: Path):
    """#1023: a session whose hooks stopped still loads skills, so each inline door
    must load the rules; internal, forked and the standards skill itself are exempt."""
    note = check_standards.RULES_FIRST_NOTE
    errors = _door_errors(
        monkeypatch,
        tmp_path,
        {
            "noted": ("", f"{note}\n"),
            "bare": ("", "Do the work.\n"),
            "internal": ("user-invocable: false\n", "Do the work.\n"),
            "forked": ("context: fork\n", "Do the work.\n"),
            "standards": ("", "Read every rule.\n"),
        },
    )
    assert len(errors) == 1
    assert "skills/bare/SKILL.md" in errors[0]


def test_mid_run_skill_that_removes_edit_or_write_is_flagged(monkeypatch, tmp_path: Path):
    """#1079: a subagent keeps a skill's disallowed tools for its whole run, so a
    skill loaded mid-implementation must leave Edit and Write in place."""
    root = tmp_path / "skills"
    root.mkdir()
    _write_skill(root, "standards", "", "Read every rule.\n")
    _write_skill(root, "reference", "disallowed-tools: NotebookEdit\n", "Load a doc.\n")
    _write_skill(root, "report", "disallowed-tools: Edit, NotebookEdit\n", "File it.\n")
    _write_skill(root, "doctor", "disallowed-tools:\n  - Write\n", "Install it.\n")
    _write_skill(root, "audit", "disallowed-tools: NotebookEdit, EnterWorktree\n", "Audit it.\n")
    monkeypatch.setattr(check_standards, "SKILLS_DIR", root)
    errors: list[str] = []
    check_standards.check_mid_run_skills_keep_edit(errors)
    assert len(errors) == 2
    assert errors[0].startswith("skills/doctor/SKILL.md: disallowed-tools removes Write")
    assert errors[1].startswith("skills/report/SKILL.md: disallowed-tools removes Edit")
