---
name: release
description: >-
  Cut a steer plugin release - first run a deep, read-only pre-release audit of
  the plugin codebase (computed preconditions + deterministic gate + strict docs
  build + the pre-release-audit workflow's judgment review, its reviewer fan-out
  sized to the delta) and BLOCK on any release-stopping finding; then confirm
  the semver bump with the user and cut the release with scripts/release_cut.py
  (heading rename, manifest bumps, re-gate) and open the release PR. Repo-local
  dev helper for e22-plugins; does not ship.
argument-hint: "[full]"
disable-model-invocation: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Glob
  - Grep
  - Agent
  - Workflow
  - WebFetch
  - Bash(git status*)
  - Bash(git diff*)
  - Bash(git branch*)
  - Bash(git log*)
  - Bash(git fetch*)
  - Bash(git tag*)
  - Bash(git rev-list*)
  - Bash(git describe*)
  - Bash(git worktree*)
  - Bash(git checkout*)
  - Bash(grep*)
  - Bash(gh run list*)
  - Bash(gh run view*)
  - Bash(gh api*)
  - Bash(mise trust*)
  - Bash(uv run python scripts/*)
  - Bash(sh plugins/steer/scripts/scan-version-pins.sh*)
  - Bash(sh plugins/steer/scripts/check-policy-freshness.sh*)
  - Bash(mise run ci)
  - Bash(mise run check)
  - Bash(mise run docs:build*)
---

# /release - cut a steer plugin release

A repo-local wrapper around the documented release flow (see `CLAUDE.md` ->
"Working in this repo" and `AUTHORING.md` -> version policy). It runs in two
phases:

- **Phase A - deep pre-release audit (read-only).** Before touching a single
  file, prove the codebase is coherent and release-ready: read the computed
  preconditions below, run the full deterministic gate *and* the strict docs
  build, run the `pre-release-audit` workflow for the judgment review, and record
  the round in the ledger. This phase is a **gate** - any blocker-severity finding
  stops the release before the version is bumped.
- **Phase B - cut the release.** Only once Phase A is clean: confirm the bump,
  run `scripts/release_cut.py`, re-gate, and open the release PR. The version
  bump happens **once**, here, in a dedicated release PR; implementation PRs only
  accumulate fragments under `.changes/unreleased/`.

The invariant `check_changelog.py` enforces (and this skill upholds): the
`version` in `plugin.json` equals the newest `.changes/vX.Y.Z.md`, and the
generated `CHANGELOG.md` carries exactly those versions in descending order.

This skill is read-only until Step B2. Phase A only reads, runs gates, and
dispatches read-only reviewers - it never edits, branches, or commits. That is
deliberate: the audit must reflect the exact tree a reviewer will see, and a
release that can't pass its own audit shouldn't have a branch at all.

**This skill is user-invoked only** (`disable-model-invocation: true`). A release
is a timing decision the human makes; the model never starts one because the
tree "looks ready".

---

## Computed preconditions - fresh at invocation

The block below is produced by `scripts/release_preflight.py` **when you invoke
this skill**, not recalled from prose. It is procedure Step 1, the CI-status half
of Step 2, and Step 4b, computed: tree cleanliness, base currency, pending
fragment count, manifest agreement, the `$LAST_RELEASE` anchor, the delta's worst
severity ceiling, the audit scope that delta earns, the ledger gate, whether the
cut owes a routing-eval sweep or an end-to-end sweep, deployed-docs freshness,
and the upstream
`validator-compat` job. Read the markers, not the prose around them.

```!
uv run python scripts/release_preflight.py --report --caller release
```

If the block above is missing or aborted, run the command yourself before
anything else. Any `[blocker]` line stops the release here; `[high]` is reported
in the PR body and never halts; `[warn]` means "not verified here" - close it by
hand and say so. `LAST_RELEASE=` is the anchor every diff-scoped check uses.

---

## Phase A - deep pre-release audit (read-only gate)

**The audit procedure is single-sourced in
[`.claude/audit/PRE-RELEASE-AUDIT.md`](../../audit/PRE-RELEASE-AUDIT.md).** Open
it and execute **Steps 1-5 in full** - every dimension, no subset (that subset is
`/quick-release`'s job). If that file and the index below ever disagree, the
procedure file is authoritative.

**The review is sized to the delta, and the size is computed.** The
`audit-scope` line above reads `light` or `full`, from the path and line counts
of what the dimensions read (`release_preflight.audit_scope`; tooling, tests
and fragments do not count): `light` is one combined reviewer
working through every dimension, `full` is one reviewer per dimension. Coverage
is the same either way - what scales is the number of agents. You do not pick
the tier and you do not downgrade it; a delta that "looks small" but reads
`full` gets the full fan-out. The one override runs upward: invoked as
`/release full` (arguments: `$ARGUMENTS`), add `--full` to the plan command in
Step 3.

As the `/release` caller, you supply these pre/post-conditions around it:

- **Base contract (procedure Step 1).** The base must be current `main` - the
  computed block must show `tree-clean`, `base-current` and `unreleased` as `[ok]`
  (a branch ahead of `main` is a blocker for a release, unlike `/audit-loop`).
- **Bump input (procedure Step 3, dimension 1).** Carry forward the
  `changelog-coherence` finding, if any, that says the highest-impact bullet
  implies a larger bump than a naive reading - it is input to Step B1.
- **Timing note (procedure Step 4b).** State honestly that *this release's own*
  docs changes deploy only after this PR merges; Phase A proves the docs source
  is current and that *prior* docs changes are live. The post-merge deploy is a
  Phase-B follow-up the user owns (Step B8).
- **Routing evals, when the `evals` line says this cut owes a sweep.** The
  model-graded suite (`mise run evals`, ~$27) is steer's only check
  that a plain-language ask still lands on its skill. It reads
  `rules/00-router.md` and every skill's frontmatter (`description`,
  `when_to_use`, tier), so the preflight diffs exactly that surface against
  the tree the newest recorded sweep ran on: changed, and the line reads
  `[warn] ... this cut owes a sweep`; unchanged, `[ok] ... owes no sweep` -
  whatever the bump level, and however many cuts ago that sweep ran. It is
  not in `mise run ci` because it spends real tokens, so **this is its declared
  cadence** (`plugins/steer/evals/README.md` -> "When it runs"). When owed, run
  it here in Phase A, before cutting, report `aggregates.overallScore` against
  the previous sweep's `score` in
  the release PR (B6), record the sweep with `ledger.py add --latest` in the
  release commit, and treat a case scoring
  below `--threshold` as a Phase-A finding rather than a footnote. Once the
  sweep is recorded, re-run the preflight command above and read its `evals`
  line, which at invocation described the previous cut's sweep and now
  describes this one: each case it names gets the 6-run recheck it prints, with
  the result in the release PR. (While the recorded row is uncommitted,
  `tree-clean` reads `[blocker]` on that re-run; only the `evals` line is being
  read.) When it is not owed, say so in the PR with the line's reason rather
  than leaving the reader guessing. The suite needs `plugin eval` early access;
  where the machine does not have it, say the cadence could not be honoured
  instead of recording a pass.
- **End-to-end evals, when the `e2e` line says this cut owes a sweep.**
  `mise run evals:e2e` (every case x 3 runs, under the task's cost cap) checks
  that a task still reaches the state the standards require. The always-on rules are what
  every session is told, so the preflight diffs `rules/*.md` against the tree
  the newest recorded sweep ran on: a rule changed, and the line reads
  `[warn] ... this cut owes an e2e sweep`; none did, `[ok] ... owes no e2e
  sweep`. When owed, run it here in Phase A, compare it case by case with the
  previous sweep (`plugins/steer/evals/e2e/README.md`), name each case that
  dropped in the release PR (B6), and record it with `ledger.py --suite e2e add
  --latest` in the release commit. The cases grade delivered state, so a level
  sweep says the changed rule broke no graded behavior, never that the rule
  works. A skipped sweep is named in the PR with its reason and stays owed at
  the next cut.

The one-line index, for orientation only:

- **Step 1 - base preconditions.** Computed above.
- **Step 2 - deterministic gate.** `mise run ci` + the strict `mise run
  docs:build`, up front and blocking. The `validator-compat` status is computed
  above (`[high]`, not a blocker - it tracks upstream Claude Code, not the diff).
- **Step 3 + 4a - judgment review.** Run
  `uv run python scripts/release_preflight.py --plan` and pass the JSON it
  prints, unedited, as the `args` of the saved **`pre-release-audit`** workflow
  (Workflow tool, `name: "pre-release-audit"`). The plan carries the tier, the
  delta (generated mirrors left out - their sources are in it) and the open
  ledger rows whose file changed, so the workflow dispatches no scout. It
  re-verifies those rows one file at a time, reviews all five coherence
  dimensions plus docs accuracy at the plan's tier, retries a failed dispatch
  once, dedupes, and verifies every in-delta finding against its cited line. It
  returns ledger-ready `candidates`, `reconcile` verdicts for the ledger, the
  `tier`, and a `coverage` map - a dimension marked `unverified` means the round
  is not clean, at either tier.
- **Step 4b - deployed-site freshness.** Computed above.
- **Step 5 - compile, rank, classify.** Severity is **capped** from the path by
  `scripts/audit_severity.py` when the candidates are recorded (never judged,
  never escalated); everything lands in `.claude/audit/findings.jsonl`.

### A6. Audit gate - decide.

The gate is **mechanical**. Severity comes from `scripts/audit_severity.py`, which
computes a ceiling from the finding's `path` (procedure Step 5); you do not grade
findings by how serious the prose sounds, and you may not escalate one above its
ceiling: escalation discretion makes the gate non-deterministic.

- **If any `[blocker]` exists, STOP.** After capping, that means exactly one of:
  a red deterministic check from Step 2 (or the computed block), or a finding on
  a release-critical manifest (`CHANGELOG.md`, the four version-bearing
  manifests, `.claude-plugin/marketplace.json`). Both mis-publish the release
  itself, and neither is a matter of opinion. Do not branch, do not bump.
- **`[high]` / `[medium]` / `[low]` never halt the release.** Report them, record
  them in the ledger, and let the user decide whether to fold a quick fix in.
  Do **not** ask the user to "defer a blocker" - if it is not release-critical it
  was never a blocker, and framing it as one is how a routine cut turns into a
  judgment call the user has to overrule.
- **Reconcile, then record the round, before deciding.** Write the workflow's
  `reconcile` list to a JSON file and run
  `uv run python scripts/audit_ledger.py reconcile --verdicts <file>` so rows the
  tree already repaired are closed; then write its `candidates` (and,
  conservatively, its `unverified` list) and run
  `uv run python scripts/audit_ledger.py new --candidates <file>` then `record`,
  so the next release does not rediscover them. Report what `new` calls new, and
  any recurrence it lists (a fixed row reported again is a regression).

Only when there are **zero blockers** proceed to Phase B.

---

## Phase B - cut the release

### B1. Determine the new version.

Run `uv run python scripts/release_cut.py propose`. It prints the current
version, every pending fragment as `<kind> <slug>`, the bump those kinds imply
(each kind declares its level in `.changie.yaml`), and the candidate `X.Y.Z` for
each level. It is a **suggestion**: read the fragments (and the dimension-1 bump
note from Phase A) and decide by nature:

- **major** - a breaking change to plugin behavior (renamed/removed skill, rule,
  hook, or template; changed invocation; anything a consuming repo must react to).
- **minor** - new backward-compatible capability (new skill, rule, scaffold file,
  or option).
- **patch** - fixes, wording, and internal changes only.

When entries are mixed, the highest-impact one wins. State the proposed `X.Y.Z`
and the one reason, and **confirm with the user before editing**.

**The `allowed-tools` grant does not survive the user's reply.** Per the Claude
Code skills reference, a skill's `allowed-tools` grants permission *for the turn
that invokes the skill*, and **the grant clears when the user sends their next
message** - the skill body stays in context, the permissions do not. So every
tool call after this confirmation is governed by the project's own permission
settings alone. `.claude/settings.json` covers the common ones (`mise run *`,
`uv run python scripts/*`, the read-only `git` verbs); anything outside it will
prompt. That is not a failure - approve and continue - but do not read a prompt
for a command this skill pre-authorized as a sign something is wrong, and do not
abandon a step because it started prompting. Durable rules belong in
`.claude/settings.json`, not in frontmatter.

### B2. Isolate, *then* branch - before editing any file.

This skill now edits tracked files, so the checkout must be isolated first;
editing the shared checkout in a background session is rejected by the isolation
guard. Do this **before** the cut, never after a rejection.

- **Background / isolated session** (or any time an edit to the shared checkout
  is refused): create a worktree with the **EnterWorktree** tool. Its name cannot
  contain `/`, so it lands on a branch like `worktree-release-x-y-z`; rename it to
  the convention right away with `git branch -m chore/release-X.Y.Z`. Run
  `mise trust` once in the fresh worktree before the first `mise` command.
- **Interactive session in a clean checkout:** `git checkout -b
  chore/release-X.Y.Z` off the up-to-date `main` is enough.
- Either way, all later steps, the gate, and the PR run from this isolated branch.

### B3. Cut - one command, then read its diff.

```sh
uv run python scripts/release_cut.py cut X.Y.Z --dry-run   # review the exact edits
uv run python scripts/release_cut.py cut X.Y.Z             # apply + validate
```

The script performs the whole cut and refuses to start if a precondition fails:

- The changelog, via `changie`: `batch` folds every pending fragment into
  `.changes/vX.Y.Z.md` and empties `.changes/unreleased/`; `merge` reassembles
  `CHANGELOG.md` from the version files. `merge` is also what rewrites the four
  manifests, so skipping it would leave the release unpublishable -
  `release-publish.yml` fires on the `plugin.json` version diff.
- `plugins/steer/templates/reference/MIGRATIONS.md`: renames every
  `### [Unreleased] - <what>` **inside `## Entries`** to `### vX.Y.Z - <what>` and
  never touches the authoring stub in the trailing `<!-- Template for a new entry
  -->` comment (stamping it would reinstate the guessed-version pattern, and no
  gate catches that). Zero renames is the normal case, not a skipped step. An
  entry keyed below the release it ships in is silently skipped by consumers, so
  this is correctness, not tidiness.
- The four version-bearing manifests move to `X.Y.Z` with a one-line textual
  edit each: `plugins/steer/.claude-plugin/plugin.json` (source of truth),
  `plugins/steer/.github/plugin/plugin.json`,
  `plugins/steer/.codex-plugin/plugin.json`, and the `steer` entry in
  `.github/plugin/marketplace.json` - leaving that file's `metadata.version` (the
  marketplace's own) alone. `.changie.yaml`'s `replacements` do this on `merge`,
  anchored on each line's indentation, which is what keeps the marketplace's two
  `"version"` keys apart; `validate_cut` re-asserts it afterwards.
- The same `replacements` pass re-stamps `spec/.version` in every **managed
  eval scaffold**. A fixture spine stamped at the old version reads as drift to
  `/steer:next` and injects a sync nudge into every run of those cases;
  `test_managed_scaffold_stamps_the_current_plugin_version` fails until they
  agree, so this is wiring, not a step anyone performs.
- Afterwards it asserts the release invariant (all manifests equal `X.Y.Z`,
  `metadata.version` did not move, `.changes/vX.Y.Z.md` exists, no fragment
  survived the cut, `CHANGELOG.md` carries the new heading, no `[Unreleased]`
  entry survived in the ledger, the stub was not stamped) and exits non-zero if
  any fails.

Do not hand-edit around the script. If it refuses, the refusal is the finding:
fix the cause (or stop), then re-run.

### B4. Validate the release invariant independently.

`uv run python scripts/check_changelog.py` (no `--base`, so it runs the release
validator only). It must report clean - version equals the newest heading and
headings descend.

### B5. Re-gate after the bump.

Phase A's gate ran on the **pre-bump** tree, so re-run **`mise run ci`** - the
full gate, not `mise run check`. Run it **unpiped** (a `| tail` reports `tail`'s
exit status, not the gate's; under zsh `${PIPESTATUS[0]}` is empty - the array is
`pipestatus` and 1-indexed, so a piped run reports nothing at all). Report a
per-gate result; do not proceed past a red gate.

**`check` is not sufficient here, and the reason is specific.** It excludes
`test`, and the suite asserts things *about the version that was just bumped*:
the managed routing-eval scaffolds stamp `spec/.version` into their fixture
repos, and `test_managed_scaffold_stamps_the_current_plugin_version` fails until
the bump is propagated to all of them. A green `check` says nothing about that.

A fixture the bump invalidated is part of the cut, not a follow-up: re-stamp it,
re-run `ci`, and fold the fix into the release branch before opening the PR.

### B6. Commit, push, open the PR.

These steps are intentionally **not** pre-authorized - they prompt, preserving
the human gate on outbound actions:

- Commit the changed files with the message `chore(release): steer X.Y.Z`.
- Generate the PR body:

  ```sh
  uv run python scripts/release_cut.py pr-body X.Y.Z --via release --audit <verdict-file>
  ```

  where `<verdict-file>` holds the Phase-A verdict you wrote (gates green; the
  audit tier and its computed reason; coherence/doc dimensions clean or the
  non-blocking `[high]/[medium]/[low]` findings the user chose to defer; the
  `coverage` map; whether a routing sweep was owed). The command pastes the
  released bullets so reviewers see the scope, embeds that verdict so the reviewer
  inherits the audit rather than just the diff, and appends the always-on
  context-budget table from `check_context_budget.py --report` so context weight
  can't silently regress across releases.
- Push the branch and open a PR titled `Release steer X.Y.Z` with that body.

### B7. Report.

State the new version, the branch, the PR URL, the Phase-A audit verdict, and the
re-gate result.

### B8. Post-merge follow-ups the user owns (this skill does not do them).

- Consumers pick up the release via `/plugin update`.
- The **docs deploy** for this release's `docs/**` changes runs from `main` after
  merge (`docs-deploy.yml`) - watch that run go green so the live site at
  `https://ai.element-22.com` actually reflects the release; a red deploy leaves
  the published docs stale (and the next preflight will flag it).
- The **routing and end-to-end evals** are local-only, but they are not
  optional on a cut that owes a sweep: they belong to Phase A above, before the
  PR, not to this list.
- The **`vX.Y.Z` git tag + GitHub Release** are created automatically by
  `release-publish.yml`, which fires on the merge commit that changed
  `plugin.json` and asserts afterwards that the tag resolves to that commit.
  Confirm that run went green: the next release's preflight anchors on this tag,
  and reports `[high] last-release` if it is missing. If the workflow is
  unavailable, re-publish with `gh workflow run release-publish.yml -f
  version=X.Y.Z` (an older version is tagged on the commit that introduced it and
  is not marked Latest), or, as a last resort, `gh release create vX.Y.Z --target
  <merge-sha> --title "steer X.Y.Z" --generate-notes --notes-file <(python3
  scripts/reflow_release_notes.py .changes/vX.Y.Z.md)` - the reflow is not
  optional dressing: a Release body renders in comment mode, so publishing the
  80-column source verbatim breaks a line mid-sentence on nearly every line.
- A dispatch **publishes** a missing Release; it never **rewrites** an existing
  one (it exits at `Release already exists -> skipping`). Repairing a body that
  was published wrong is therefore a `gh release edit --notes-file` - and the
  file has to carry the `## What's Changed` tail from the current body, or the
  `--generate-notes` section is lost.
