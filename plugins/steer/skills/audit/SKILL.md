---
name: audit
description: "Repeatable audits of a managed repo - `code` sweeps repo health against the standards and ranks findings; `spec` surfaces as-built vs intended drift; `all` runs both. Read-only: proposes only, never edits an existing file. Optionally renders an Artifact dashboard."
when_to_use: >-
  Use for a periodic standards-conformance pass - the highest-leverage
  improvements, or whether the build matches what the tracker asked for.
argument-hint: "[code | spec | all] [--since <ref>]"
allowed-tools:
  - Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-spine-state.sh" *)
  - Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/architecture-map.sh" *)
  - Bash(git status *)
  - Bash(git diff *)
  - Bash(git log *)
  - Bash(git show *)
  - Bash(git rev-parse *)
  - Bash(gh issue list *)
  - Bash(gh issue view *)
  - Bash(gh search issues *)
  - Write
# Read-only by construction, with one deliberate exception. Edit/NotebookEdit/
# EnterWorktree are disallowed, so for the invoking turn the skill has no in-place
# edit tool and cannot open a worktree. Branching and committing are Bash, which the
# frontmatter does not withhold. Write STAYS GRANTED for the two post-confirmation outputs
# this skill's modes instruct - the temp-dir Artifact dashboard and the optional
# AUDIT-REPORT.md / DRIFT-REPORT.md - bound in prose by the read-only contract
# below, exactly as /steer:status, /steer:explain, /steer:next and
# /steer:questions bundle mode do. Do NOT disallow Write here: disallowed-tools is
# scoped to the invoking turn and clears at the user's next message, so it buys no
# safety. The read-only contract below is the binding limit.
disallowed-tools: Edit, NotebookEdit, EnterWorktree
---

<!-- steer:modes code,spec,all -->

**Rules first.** Check that your context holds the operating manual itself:
the rules text headed `# Engineering Standards - Operating Manual`, with
sections such as `## You are the router`. A mention of it, here or in a
compaction summary, does not count. If it is absent (a host that runs no hooks,
or hooks that stopped after a compaction), run `/steer:standards` before
anything else, then continue here.

**Helper calls outside this file.** In any other steer file this skill has you
read (its own files, another skill's, a reference doc), a helper call spells
the plugin root as the CLAUDE_PLUGIN_ROOT variable, and a command that still
holds it is refused. Replace every occurrence in the command with
`${CLAUDE_PLUGIN_ROOT}`, keep the double quotes, and keep the call on one line.

# Audit a repo - code health and spec conformance (read-only)

## Read-only contract - both modes, whole run

> The in-place edit tools (`Edit`/`NotebookEdit`) and worktree creation are removed
> from the tool pool for the turn that invokes this skill, so neither audit can
> modify existing code or spec. Upstream scopes `disallowed-tools` that way and
> clears it at your next message, so across a multi-turn run the read-only limit is
> one this skill keeps in prose, not one the frontmatter enforces end to end. It
> does not make the repo immutable either - shell mutations stay governed by your
> permission settings and hooks. `Write` **is** granted, and is bound here
> rather than by the frontmatter: use it for **nothing except** the two outputs
> this skill's modes instruct, and only **after** the user confirms them in a
> fresh message - the optional reports (`AUDIT-REPORT.md` / `DRIFT-REPORT.md`)
> and the optional **Artifact dashboard**, whose only local write is its dataset
> JSON (or, on the HTML tier, its page) to a system temp dir, never under the
> repo tree (`/steer:reference artifacts`); a triage Doc writes no local file. One further
> temp-only write is sanctioned: the triage export that `/steer:tracker-sync pull`
> materializes into a temp directory when `spec` mode offers it instead of pasting
> - same temp-dir limit, never under the repo tree. Never use `Write` to create or
> replace any other file. Findings reach the tracker via
> `/steer:work issues publish-audit` / `/steer:work issues publish-drift`, each its own step.

Both modes are **non-mutating** - they never change an existing file and never
commit. The only things either mode may create are the two confirmed outputs
named above, plus the temp-dir triage export. **Make no code or spec edits, and don't commit.** Publishing
findings to the tracker is a separate step (`/steer:work issues publish-audit` /
`publish-drift`) - this skill writes no issue itself. Fixing anything is a
separate, approved step on its own branch + PR.

## Advisory mode - both modes

When the session banner says advisory mode, or the repo's
`.claude/settings.local.json` declares `STEER_MODE=advisory`, the repo is a
guest's. This overrides the mode procedures wherever they disagree:

- **No bootstrap route.** Where a procedure sends a spine-less repo to
  `/steer:setup adopt`, say what cannot run without a `/spec` spine instead:
  `code` skips dimensions 1 and 11 and continues, `spec` stops.
- **Nothing lands in the tree.** Skip the `AUDIT-REPORT.md` / `DRIFT-REPORT.md`
  offer; the report goes to the user in chat or as the temp-only Artifact
  dashboard, with no triage Doc (nothing ingests it).
- **No steer routes.** The next-actions table names what to change, never a
  route that writes to this repo or its tracker (`/steer:work`, `/steer:setup`,
  `publish-*`). Fixing and filing are the user's call, in this repo's own terms.

## Coupling rules

The canonical spec <-> code rules - drift resolution (Rule 5), behavior vs.
incidental implementation, PO vs. dev approval, naming - live in
`${CLAUDE_PLUGIN_ROOT}/templates/reference/SPEC-FRAMEWORK.md`; the full
conventions and patterns behind the `code`-mode dimensions are in
`${CLAUDE_PLUGIN_ROOT}/templates/reference/CONVENTIONS.md` (open via
`/steer:reference conventions`). This skill *detects, ranks, and routes*; those references
govern how each finding gets *resolved*.

## Pick the mode for the question you're asking

- **`code`** *(default - bare `/steer:audit`)* - **code-vs-standards** health
  sweep, whole-repo unless `--since <ref>` bounds it: review the codebase across the standards dimensions, **vet**
  every candidate finding against the code it cites, rank survivors by
  **leverage**, **propose** routing into `/spec`, and hand the survivors to
  `/steer:work issues publish-audit` - the separate filing step.
  -> procedure: [`modes/code.md`](${CLAUDE_PLUGIN_ROOT}/skills/audit/modes/code.md)
- **`spec`** - **spec-vs-spec** conformance: diff the **as-built `/spec`** (what
  the code actually does, reverse-engineered by `/steer:adopt`) against the
  **tracker spec** (what was asked for) and surface every divergence.
  -> procedure: [`modes/spec.md`](${CLAUDE_PLUGIN_ROOT}/skills/audit/modes/spec.md)
- **`all`** - run `code` then `spec` in sequence and report both, each with its
  own ranked report and routing. Use it for a full periodic pass (health **and**
  conformance) before a release. If there is no `/spec` spine, `spec` can't run -
  say so and run `code` only. Read each mode's procedure file as you reach it.

## Optional diff scope - `--since <ref>`

`code` mode (and the `code` half of `all`) accepts **`--since <ref>`**: review
only what `git diff <ref>...HEAD` changed, plus each changed file's counterparty
surfaces (a changed skill's rule, a changed rule's skills, a changed module's
tests). **Whole-repo stays the default** - a periodic standards pass is supposed
to see the whole tree.

Use it when the question is "did *this work* introduce anything", not "how
healthy is this repo": before a release, on a long-lived branch, or when an
unscoped sweep keeps returning the same unrelated backlog. That is the failure
the flag exists for - an unscoped reviewer samples a corpus that mostly has not
changed in years, so it always finds *something*, each run finds a *different*
something, and the count never trends down however much you fix.

Under a scope, a finding must implicate a changed file. Anything else is
**pre-existing**: count it in one line ("N findings outside the scope, not
listed - run without `--since` to see them"), never rank it, and never let it
head the report. Do not widen the scope because a neighbouring file looks
suspect. `spec` mode takes no scope: as-built-vs-intended is a question about the
whole spine, and a diff cannot answer it.

**Read only the procedure file for the mode you are running.** They answer
different questions ("is what we built healthy and standards-aligned?" vs. "did
we build what was asked?"), so run `code` for tech-debt/health and `spec` for
conformance. This is the steady-state counterpart to one-time adoption:
`/steer:adopt` builds the spec for a repo that has none; `/steer:audit` runs
again and again on a repo that already has one.

## Polyrepo scope - both modes

Both modes sweep **one tree**. When
`sh "${CLAUDE_PLUGIN_ROOT}/scripts/scan-spine-state.sh"` reports a
`- polyrepo role:` other than `none`, scope the report per
`/steer:reference polyrepo` -> "Reporting across members" - an audit silently
scoped to one member reads as a clean bill of health for the product. Two limits
to state rather than paper over: drift that crosses the repo edge (a member's
contract change invalidating a sibling's assumption) is **not** detected by
`spec` mode, and the `50-done` -> Drift gates CI backstop cannot see sibling repos at
all. In a member, resolve the intended spec from the workspace before reporting
any feature as undocumented - the intent is probably there, not missing.
