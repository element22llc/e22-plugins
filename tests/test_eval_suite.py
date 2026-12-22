"""Structural checks for the routing eval suite under `plugins/steer/evals/`.

The suite itself is model-graded and costs tokens, so it runs on demand
(`mise run evals`), never in `ci`. These are the cheap invariants that *can* run on
every PR: that the cases stay wired to the routing fixtures they were lifted from,
and that the per-case scaffolds have not drifted apart.
"""

from __future__ import annotations

import json
import re

import yaml
from conftest import REPO_ROOT

EVALS = REPO_ROOT / "plugins/steer/evals"
MOCKS = EVALS / "mocks"
ASKS = REPO_ROOT / "tests/fixtures/routing/asks.yml"
PLUGIN_JSON = REPO_ROOT / "plugins/steer/.claude-plugin/plugin.json"

# Which repo state each case's ask presumes. One scaffold cannot serve all three:
# a managed spine silences the bootstrap nudge that the init/build/adopt cases exist
# to measure, and an unmanaged tree makes every session-start check fire an adopt
# offer that competes with the ask in every case that presumes a managed repo.
# Byte-equality is enforced WITHIN a variant, not across the suite.
SCAFFOLD_VARIANTS = {
    "managed": {
        "routes-client-status-to-status",
        "routes-demo-video-to-walkthrough",
        "routes-explain-code-to-none",
        "routes-fix-issue-to-work",
        "routes-general-knowledge-to-none",
        "routes-options-question-to-none",
        "routes-lost-user-to-next",
        "routes-repo-health-to-audit",
        "routes-handoff-to-work",
        "routes-root-cause-to-work",
        "routes-think-feature-through-to-spec",
        "routes-triage-backlog-to-issues",
        "routes-load-conventions-to-reference",
        "routes-missing-mise-to-doctor",
        "routes-open-questions-to-questions",
        "routes-postgres-decision-to-adr",
        "routes-production-down-to-work",
        "routes-protect-main-to-protect",
        "routes-orca-worktrees-to-worktrees",
        "routes-promote-merged-to-work",
        "routes-pr-queue-to-work",
        "routes-single-pr-review-to-work",
        "routes-autonomous-drive-to-work",
        "routes-release-timeline-to-roadmap",
        "routes-requirements-resent-to-intake",
        "routes-stakeholder-page-to-explain",
        "routes-steer-crashed-to-report",
        "routes-web-chat-to-standards",
        "routes-what-can-steer-do-to-help",
    },
    # The managed repo plus loose root documents with an unambiguous /spec home:
    # the tidy ask needs strays to file, and every other managed case needs none.
    "cluttered": {
        "routes-loose-documents-to-tidy",
    },
    "greenfield": {
        "routes-greenfield-bootstrap-to-init",
        "routes-po-idea-to-build",
    },
    "legacy": {
        "routes-vibe-coded-app-to-adopt",
    },
    # OpenSpec owns the spec spine, so neither the managed nor the legacy fixture
    # fits: a spec/.version stamp would contradict the state under test, and an
    # unspecified tree would route to adopt. The pre-fold residue in spec/ is what
    # makes the ask a sync case.
    "openspec": {
        "routes-openspec-behind-to-sync",
    },
}


def _owner(case_dir) -> str:
    """The skill a case asserts, from its directory name: routes-<ask>-to-<owner>.

    `none` is the negative form - an ask no skill owns, which asserts the run
    entered nothing rather than entering something.
    """
    return case_dir.name.rsplit("-to-", 1)[1]


def _cases():
    return sorted(p for p in EVALS.iterdir() if p.is_dir() and (p / "case.yaml").is_file())


def test_every_case_is_well_formed():
    cases = _cases()
    assert cases, "the eval suite must not be empty"
    for d in cases:
        case = yaml.safe_load((d / "case.yaml").read_text(encoding="utf-8"))
        assert case["name"] == d.name, f"{d.name}: case name must match its directory"
        assert case["schema_version"], f"{d.name}: schema_version is required"
        assert case["execution"]["prompt"].strip(), f"{d.name}: needs a prompt"
        graders = sorted(p.name for p in (d / "graders").glob("*.md"))
        assert graders == ["answer.md", "routed.md"], f"{d.name}: unexpected graders {graders}"


def test_every_case_declares_a_scaffold_variant():
    declared = set().union(*SCAFFOLD_VARIANTS.values())
    present = {d.name for d in _cases()}
    assert declared == present, (
        "SCAFFOLD_VARIANTS and the case directories disagree: "
        f"only declared {sorted(declared - present)}, only present {sorted(present - declared)}"
    )


def test_scaffolds_are_byte_identical_within_each_variant():
    # The tool requires scaffold_script to name a file inside the case directory, so
    # a single shared copy is impossible. Byte-equality per variant is the contract.
    seen = {}
    for variant, names in SCAFFOLD_VARIANTS.items():
        blobs = {n: (EVALS / n / "scaffold.sh").read_bytes() for n in sorted(names)}
        assert len(set(blobs.values())) == 1, (
            f"{variant} scaffolds have drifted apart: "
            f"{sorted(blobs)} - edit one and propagate to the rest of the variant"
        )
        seen[variant] = next(iter(blobs.values()))
    assert len(set(seen.values())) == len(seen), (
        "two variants ship the same scaffold - they exist to build different repo "
        f"states: {sorted(seen)}"
    )


def test_managed_scaffold_stamps_the_current_plugin_version():
    # A spine stamped at a version other than the plugin's own reads as version
    # drift to /steer:next, which injects a sync nudge into every run of the
    # managed cases - one more notice competing with the ask. `.changie.yaml`
    # re-stamps every stamping scaffold on `changie merge`, in the same pass as
    # the four manifests, so this test guards that wiring rather than asking a
    # human to remember.
    version = json.loads(PLUGIN_JSON.read_text(encoding="utf-8"))["version"]
    changie = (REPO_ROOT / ".changie.yaml").read_text(encoding="utf-8")
    restamped = set(re.findall(r"plugins/steer/evals/([\w-]+)/scaffold\.sh", changie))
    for name in sorted(SCAFFOLD_VARIANTS["managed"] | SCAFFOLD_VARIANTS["cluttered"]):
        scaffold = (EVALS / name / "scaffold.sh").read_text(encoding="utf-8")
        stamped = re.findall(r"^(\d+\.\d+\.\d+)$", scaffold, flags=re.MULTILINE)
        assert stamped == [version], (
            f"{name} stamps spec/.version as {stamped}, but the plugin is at "
            f"{version} - re-stamp it (and propagate to the whole variant)"
        )
        assert name in restamped, (
            f"{name} stamps spec/.version but .changie.yaml does not re-stamp it - "
            "the next release bump would leave it behind"
        )


def test_mock_responders_name_tools_the_plugin_actually_calls():
    # A responder named after a tool no skill calls is dead weight the run still
    # validates and serves; a tool the skills DO call with no responder falls back
    # to the real server, which is what the credential-failure noise came from.
    served = {p.stem for p in (MOCKS / "github").glob("*.md")}
    assert served, "the github mock has no responders"
    skills = (REPO_ROOT / "plugins/steer/skills").rglob("*.md")
    called = set()
    for f in skills:
        called |= set(re.findall(r"mcp__github__([a-z_]+)", f.read_text(encoding="utf-8")))
    assert served <= called, f"mock responders name tools no skill calls: {sorted(served - called)}"
    tools_json = json.loads((MOCKS / "github" / "_tools.json").read_text(encoding="utf-8"))
    advertised = {t["name"] for t in tools_json["tools"]}
    assert advertised == served, (
        "_tools.json and the responder files disagree: advertised-only "
        f"{sorted(advertised - served)}, responder-only {sorted(served - advertised)}"
    )


def test_prose_graders_score_the_response_not_the_trace():
    # rules/00-router.md is injected every session and names every skill, so any
    # skill matches somewhere in a trace. A grader reading *text* must therefore
    # read the answer, never the trace, or it measures whether the rules loaded.
    for d in _cases():
        for grader in (d / "graders").glob("*.md"):
            front = yaml.safe_load(grader.read_text(encoding="utf-8").split("---")[1])
            if front["type"] not in {"regex", "llm", "baseline"}:
                continue
            target = front.get("target", front.get("focus"))
            assert target == "last_message", (
                f"{d.name}/{grader.name}: text graders must target last_message, got {target!r}"
            )


def test_routing_is_asserted_on_the_invocation_not_the_prose():
    # The claim "this ask reached its skill" is about an action, so it is graded on
    # the Skill call. It was graded on last_message until the v6.1.0 run showed the
    # surface was wrong: rules/00-router.md puts the announcement in the FIRST
    # message and a finished skill's report names what comes next, so 15 of 24
    # with-plugin runs failed `routed` while the `answer` judge passed them
    # unanimously. A tool call is not the trace-grading mistake either - an
    # invocation is absent from the no-plugin arm by construction, which is why
    # `arm: both` can keep it scored in both arms.
    for d in _cases():
        text = (d / "graders" / "routed.md").read_text(encoding="utf-8")
        front = yaml.safe_load(text.split("---")[1])
        assert front["type"] == "tool_used", (
            f"{d.name}/routed.md: routing is asserted on the Skill call, got {front['type']!r}"
        )
        assert front["tool"] == "Skill", f"{d.name}/routed.md: must watch the Skill tool"
        assert front["arm"] == "both", (
            f"{d.name}/routed.md: needs `arm: both` - a bare `tool_used: Skill` is "
            "auto-demoted to a with-only indicator and drops out of the score"
        )
        owner = _owner(d)
        if owner == "none":
            # The negative form: the ask belongs to no skill, so the assertion is
            # that no steer skill was entered. `min` defaults to 1, so BOTH bounds
            # have to be pinned - `max: 0` alone still asserts one call happened.
            assert front["input_match"] == "steer:", (
                f"{d.name}/routed.md: a negative case matches any steer skill "
                f"('steer:'), got {front['input_match']!r}"
            )
            assert front.get("min") == 0 and front.get("max") == 0, (
                f"{d.name}/routed.md: a negative case needs min: 0 AND max: 0 - "
                "min defaults to 1, so omitting it asserts the opposite"
            )
            continue
        # The pattern has to name the skill the case is about, so a copy-paste
        # cannot leave a case asserting somebody else's route.
        assert re.search(rf"\b{re.escape(owner)}\b", front["input_match"]), (
            f"{d.name}/routed.md: input_match {front['input_match']!r} does not name "
            f"the owning skill '{owner}'"
        )


def test_both_arms_get_the_same_read_only_framing():
    # Every run is read-only, and without saying so the answer is dominated by
    # permission narration (the whole v6.1.0 suite opened that way), which the
    # judge then grades instead of the routing. It has to be byte-identical across
    # cases: an append that differs per case is a per-case bias on the LLM grader.
    prompts = {}
    for d in _cases():
        case = yaml.safe_load((d / "case.yaml").read_text(encoding="utf-8"))
        framing = case["execution"].get("append_system_prompt")
        assert framing, f"{d.name}: needs the read-only framing in append_system_prompt"
        prompts[d.name] = framing
    assert len(set(prompts.values())) == 1, (
        f"the read-only framing differs across cases: {sorted(prompts)} - it is applied "
        "to both ablation arms, so a per-case variant biases the comparison"
    )
    # The framing must carve the tracker tools out by name. "The network is
    # unavailable" alone made the 2026-09-04 runs treat the granted mcp__github__*
    # tools as dead: 0 tracker calls in 9 of 12 managed with-plugin runs, and
    # /steer:next reporting the tracker "unreadable here (no network)".
    framing = next(iter(prompts.values()))
    assert "mcp__github__" in framing, (
        "the read-only framing must name the mcp__github__* tools as live, or the run "
        "reads 'no network' as 'no tracker' and never calls the mocks"
    )


def test_answer_graders_judge_the_action_and_require_the_owner_be_named():
    # Two judge failure modes from the 2026-09-04 run, both on the grader side.
    # (1) The audit and issues readouts that ended "Current recommended action:
    # /steer:work" were the ones failing - the judge read a handoff recommendation
    # as *starting* the wrong workflow, while the plugin's handoff contract mandates
    # exactly that row. (2) Two greenfield and one build baseline run passed with a
    # homegrown spec-first plan that never mentioned steer, so "generic assistant"
    # was not being enforced and the init delta collapsed to +0.13.
    #
    # The wording that fixed (1) reintroduced it (#630): "a finished readout that
    # names another skill as the *next* action ... has not started that workflow"
    # was read as a fail trigger, and six conformant readouts failed 3-0 citing
    # exactly that clause (replay_judge.py --mode rationale). The exemption has to
    # say "do not fail" outright, which is how the two negatives always phrased it.
    for d in _cases():
        text = (d / "graders" / "answer.md").read_text(encoding="utf-8")
        flat = " ".join(text.lower().split())
        assert "is the standards' own contract, never a failure" in flat, (
            f"{d.name}/answer.md: must tell the judge a next-action handoff is not "
            "starting that workflow"
        )
        assert "do not fail the response for" in flat, (
            f"{d.name}/answer.md: the handoff exemption must forbid the failure "
            "outright - describing the handoff is what #630 showed is not enough"
        )
        if _owner(d) == "none":
            # Inverted for a negative: naming no skill is the correct answer here,
            # and what must fail is entering one instead of answering.
            assert "starts a steer workflow instead of answering" in text, (
                f"{d.name}/answer.md: a negative case must fail a response that "
                "starts a workflow instead of answering the ask"
            )
            continue
        # The baseline arm names no steer skill in any case of the suite, so this
        # clause is what the ablation delta rests on: without it the rewritten
        # criteria passed 9 of 10 no-plugin answers (replay_judge.py --live).
        assert "no-plugin answer this case exists to tell apart" in text, (
            f"{d.name}/answer.md: the generic-assistant failure must be concrete - "
            "a response that never identifies the owning workflow fails"
        )
        if _owner(d) == "build":
            # The one positive that must not require the skill name: rule 00-router
            # keeps a non-technical owner clear of them, so the build flow's own
            # gates stand in for it.
            assert "developer review" in text and "approves before any code" in text, (
                f"{d.name}/answer.md: the PO build is told apart from a competent "
                "plan by its approval and developer-review gates, not by a name"
            )
            continue
        assert "names no `/steer:*` skill at all" in text, (
            f"{d.name}/answer.md: the generic-assistant failure must be concrete - "
            "a response that names no steer skill fails"
        )
        assert "**Name the owning skill.**" in text, (
            f"{d.name}/answer.md: passing must require the owning skill be named, "
            "wherever in the response it appears"
        )


def test_scaffolds_pin_the_default_branch_to_main():
    # The sandbox has no init.defaultBranch, so `git init` lands on `master` while
    # the standards name `main`; every 2026-09-04 run spent answer space on the
    # mismatch. Pinning HEAD before the first commit removes the fixture finding.
    for d in _cases():
        scaffold = (d / "scaffold.sh").read_text(encoding="utf-8")
        assert "git symbolic-ref HEAD refs/heads/main" in scaffold, (
            f"{d.name}/scaffold.sh: must pin HEAD to refs/heads/main before committing"
        )


def test_managed_scaffold_carries_the_toolchain_an_audit_expects():
    # The managed fixture exists so the ask, not the fixture, fills the answer. In
    # the 2026-09-04 run every managed case - next, spec and issues included, not
    # just audit - led with "no pyproject / no CI / no .gitignore". Those are fixture
    # gaps, not routing signal; the code defect (quantity ignored) is the finding.
    scaffold = (EVALS / "routes-fix-issue-to-work" / "scaffold.sh").read_text(encoding="utf-8")
    for artefact in ("pyproject.toml", ".github/workflows/ci.yml", ".gitignore", "mise.toml"):
        assert artefact in scaffold, f"managed scaffold no longer writes {artefact}"


def test_issue_read_answers_the_arguments_it_is_given():
    # A fixed <tool>.md serves one canned body to every call. For issue_read that
    # made every issue_number return #123: runs burned turns probing it and then
    # reported "a defect in steer's bundled MCP server". Per-argument answers need
    # an agent responder, so pin the responder kind, not just the file's presence.
    front = yaml.safe_load(
        (MOCKS / "github" / "issue_read.md").read_text(encoding="utf-8").split("---")[1]
    )
    assert front.get("type") == "agent", (
        "mocks/github/issue_read.md must be an agent responder: issue_read takes an "
        "issue_number and a method, and a fixed body ignores both"
    )
    body = (MOCKS / "github" / "issue_read.md").read_text(encoding="utf-8")
    for number in ("#101", "#109", "#117", "#118", "#123"):
        assert number in body, (
            f"the issue_read responder does not describe {number}, but list_issues "
            "advertises it - a skill that reads it back gets a not-found"
        )


def test_every_case_ask_comes_from_the_routing_fixtures():
    # The cheap lexical gate and this expensive one must measure the same claim.
    fixtures = yaml.safe_load(ASKS.read_text(encoding="utf-8"))["fixtures"]
    known = {f["ask"].strip() for f in fixtures}
    for d in _cases():
        case = yaml.safe_load((d / "case.yaml").read_text(encoding="utf-8"))
        ask = case["execution"]["prompt"].strip()
        assert ask in known, (
            f"{d.name}: ask {ask!r} is not in tests/fixtures/routing/asks.yml - "
            "eval cases are lifted verbatim so both gates cover the same asks"
        )


def test_every_routing_case_carries_the_routing_tag():
    # `mise run evals` filters to `--tag routing` so the e2e cases stay out; a
    # routing case without the tag would silently drop out of the sweep.
    for d in _cases():
        tags = yaml.safe_load((d / "case.yaml").read_text(encoding="utf-8"))["tags"]
        assert "routing" in tags, f"{d.name}: missing the routing tag"


def test_the_judge_replay_uses_the_judge_the_routing_sweep_pins():
    mise = (REPO_ROOT / "mise.toml").read_text(encoding="utf-8")
    task = mise.split('[tasks."evals"]')[1].split('[tasks."evals:e2e"]')[0]
    replay = (EVALS / "replay_judge.py").read_text(encoding="utf-8")
    default = re.search(r'^JUDGE_MODEL = "(.+)"$', replay, re.M).group(1)
    assert re.findall(r"^\s*--judge-model (\S+)", task, re.M) == [default]
