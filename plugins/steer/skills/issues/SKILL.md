---
name: issues
description: "Backlog layer - capture, triage, decompose, board and the other issue modes; never edits code."
when_to_use: "Reached via /steer:work issues."
# Internal backlog lifecycle behind `/steer:work issues`. Model-callable, hidden
# from the slash menu: the backlog and the delivery it feeds are one user-facing
# door, and which moment of the work an ask belongs to is a routing call the
# front door makes.
user-invocable: false
argument-hint: "[capture | triage [#N|--all] | brainstorm | materialize | decompose | epic [--new \"<title>\"] [#E --add #F1,#F2] | status | board [--all] | reconcile [--all] | publish-audit [<target>] | publish-drift [report] | publish-adoption | publish-findings [--source <id>] | bootstrap-labels] [#issue | feature-id]"
allowed-tools:
  - Bash(git status *)
  - Bash(gh issue list *)
  - Bash(gh issue view *)
  - Bash(gh search issues *)
  - Bash(gh pr list *)
  - Bash(gh label create *)
---
<!-- steer:modes capture,triage,brainstorm,materialize,decompose,epic,status,board,reconcile,publish-audit,publish-drift,publish-adoption,publish-findings,bootstrap-labels -->

# Drive the GitHub Issues lifecycle for the /spec spine (`/steer:work issues`)

This is the **backlog half** of `/steer:work`, above the low-level
`/steer:tracker-sync` gateway. It **orchestrates; it does not own domain
reasoning** - every step delegates to the skill that owns it and routes GitHub
I/O through `/steer:tracker-sync`. The two invariants from the issue-workflow
reference hold throughout:

- **`/spec` is durable product truth; GitHub Issues is the work/decision layer.**
- **All reads/writes go through `/steer:tracker-sync`** (MCP-first -> `gh` -> manual
  floor); this skill never calls the GitHub API directly - with one sanctioned
  exception, `bootstrap-labels`, which runs `gh label create --force` inline
  because label-taxonomy setup is a repo-level operation the issue-scoped
  `/steer:tracker-sync` gateway exposes no op for.
- **`status` and `materialize` use the core ops only** (`find`, `get`,
  `create`, `update-state`, `claim`, `comment`, `link-delivery`, `close`). The
  modes that reach past them - `capture` and `brainstorm` (`link-related`),
  `decompose`/`epic` (types, parent links), `triage`'s Priority floor, `board`'s
  ranking read, `reconcile`'s label and type normalization, and the `publish-*`
  Priority floor (`field-set`) - read `OPERATIONS-GITHUB.md` for the one op they
  are about to perform, and degrade where the capability is absent.

## Guardrails

These apply to **every** mode, for the whole run.

- **Orchestrate, don't duplicate.** Delegate to the owning skill; never restate
  its prose here. All GitHub I/O goes through `/steer:tracker-sync`.
- **Idempotent.** Find before create - search by marker (`feature-id`+`kind`,
  `question-id`, `finding-key`). A match means update, not create.
- **Managed blocks only.** Updating an issue rewrites **only** the
  `steer:managed` block; markers, human sections, and unknown content are
  preserved verbatim.
- **Authorization & confirmation.** Reads never confirm. When to act without
  asking vs confirm first (explicit request -> no ask; bulk finding-publish -> one
  batch confirmation; unsolicited idea -> confirm before external publish;
  managed-block update in an active workflow -> no repeat) and when a state
  transition may be *performed* vs only *proposed* are governed by the single
  **Authorization & confirmation** block + authority table in `ISSUE-WORKFLOW.md`.
  This skill does not restate them.
- **No code, no spec rewrites beyond pointers + materialized intent.** The spec
  edits this skill drives are the materialized `intent.md` (via `/steer:spec`),
  `> Tracker:` / `tracker:` pointer lines, and `Status: live` on a release a human
  confirmed in `reconcile --all`. It never edits `/apps`, `/packages`,
  or `contract.md` behavior. **Execution from an issue - claim, branch,
  implement, test, open the PR, transition - belongs to `/steer:work`**, not here.

## Coupling rules

Lifecycle, state model, and authority are canonical in `ISSUE-WORKFLOW.md`; the
issue format in `ISSUE-SCHEMA.md`; the open-question + validate contract in
`SPEC-FRAMEWORK.md`; tracker conventions in rule `35-tracker` and
`/steer:reference traceability`. GitHub I/O is `/steer:tracker-sync`'s job. This skill only
sequences those across the lifecycle.

## First, every run

1. **Read `/spec/tracker.md`.** Confirm `system: github`. On a non-GitHub
   tracker, say so and stop - there is no GitHub path; the manual flows in
   `/steer:tracker-sync` apply. Never fabricate tracker state.
2. **Detect capability via `/steer:tracker-sync`** (MCP vs `gh` vs manual) and say
   which path you took, so the user knows whether issues were actually touched.
3. **Member? The tracker and the specs are in the workspace** (rule
   `35-tracker`) - resolve it by the ladder in
   `/steer:reference polyrepo` and read both from there; never file a product
   issue against the member's own repo to work around it. Two facts shape
   decomposition: **sub-issues do
   cross repositories** within an org (100 children per parent, 8 levels), so a
   workspace epic can parent member issues unmodified; **closing keywords cross
   only when qualified**, so a member PR closes a workspace issue with
   `Closes owner/repo#N`, never a bare `#N`.

Read the references before acting: the lifecycle, state model, and authority
table in `${CLAUDE_PLUGIN_ROOT}/templates/reference/ISSUE-WORKFLOW.md`; the issue
format (markers, headings, **managed blocks**, idempotency) in
`ISSUE-SCHEMA.md`; the open-question contract in `SPEC-FRAMEWORK.md`.

## Question-reconciliation floor

The per-feature lifecycle must guarantee - via
`/steer:spec validate` at every gate and `reconcile`:

- an **approved** intent contains **no `open` `blocking` question gated at
  `required_before: intent-approval`** (questions gated at later gates block
  their own gate, not the already-granted approval);
- a `deferred` question has `owner` + `required_before`;
- a **promoted** question carries a `tracker:` ref (and the issue carries its
  `question-id`);
- a question whose issue is **closed** cannot stay silently `open` - it surfaces
  as a failure that blocks the relevant gate;
- a question **resolved** on the default branch whose issue is still open is
  stale tracker state - `reconcile` proposes the close, unless that issue is a
  `Proposed` ADR's `> Tracker:` (`adr accept` closes it);
- **resolving** a question means folding the answer into the spec's normative
  prose, not leaving it only on the issue or in `_Resolution:_`.

This is the trap the whole layer exists to prevent: a question promoted to an
issue, answered, and never returned to the spec, with implementation proceeding
on stale intent.

## Mode map - read only the procedure you need

Each mode's step-by-step procedure lives in a file under
`${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/`. **Read the one file for the mode
you are running; do not read the others.**

| Mode | What it does | Procedure |
|---|---|---|
| `brainstorm #N` | Product discovery against an issue, no spec written | [`delegating.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/delegating.md) |
| `materialize #N` | Approved intent -> a draft `intent.md` via `/steer:spec` | [`delegating.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/delegating.md) |
| `publish-audit` | File `/steer:audit` findings as parent + children | [`delegating.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/delegating.md) |
| `publish-drift` | File `/steer:audit spec` drift as decision checklists | [`delegating.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/delegating.md) |
| `publish-adoption` | Reconcile `PRODUCTIONIZATION.md` gaps into findings | [`delegating.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/delegating.md) |
| `publish-findings` | File code-review / security-review findings | [`delegating.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/delegating.md) |
| `capture` | Open an issue from the conversation or a design source | [`backlog.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/backlog.md) |
| `triage [#N\|--all]` | Dedup, label, fill field gaps, route | [`backlog.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/backlog.md) |
| `board [--all]` | Read-only ranked, relationship-aware backlog view | [`backlog.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/backlog.md) |
| `bootstrap-labels` | Idempotently reconcile the label taxonomy | [`backlog.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/backlog.md) |
| `decompose #N` | Feature -> implementation sub-issues (contract-gated); a large bug or task -> slices | [`hierarchy.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/hierarchy.md) |
| `epic` | The tier above features: group features under one parent | [`hierarchy.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/hierarchy.md) |
| `status [#N\|feature-id]` | Unified read-only issue + spec + readiness view | [`hierarchy.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/hierarchy.md) |
| `reconcile` | Verify issue <-> spec pointers and lifecycle consistency; `--all` also sweeps stale issues, member trackers included | [`reconcile.md`](${CLAUDE_PLUGIN_ROOT}/skills/issues/modes/reconcile.md) |

## Recommend the next action

After any mode, emit a `## Recommended next actions - /steer:work issues <mode>`
block (the mode that ran) per
`${CLAUDE_PLUGIN_ROOT}/templates/reference/NEXT-ACTIONS.md`. As an orchestrator,
recommend the **next valid lifecycle transition** for the issue(s) just touched
(locality rule), delegating the action to its owning skill.

| Issue lifecycle state | Category | Action / suggested command |
|---|---|---|
| `inbox`, not yet triaged | Recommended | `/steer:work issues triage` |
| `exploring` (feature needs a spec) | Human decision required | Shape intent - `/steer:work issues materialize` -> `/steer:spec` |
| `ready-for-spec`, contract not ready or a blocking question open | Blocking now | Shape it - `/steer:spec`, `/steer:spec questions` |
| `ready-for-spec`, intent written (`draft` or `approved`), contract ready, no blocking question open | Human decision required | PO + dev confirm `ready-for-dev` (proposed, never applied), then decompose it - `/steer:work issues decompose #N` |
| Intent `draft` on a feature at `ready-for-dev` or later | Human decision required | PO approves the intent before the merge - `/steer:spec approve` (offers the gate prompt); the build does not wait |
| `ready-for-dev`, decomposed and actionable | Recommended | Start it - `/steer:work start #N` |
| `in-progress` / `validate` | Human decision required | A draft PR held by reviewer notes: its author answers them - `/steer:work finish #N` asks them, then readies it; a ready one is the reviewer's (no command) |
| Unresolved `blocking` question on the item | Blocking now | `/steer:spec questions` |
| Several `ready-for-dev` items to sequence into releases | Recommended | Lay them on a timeline - `/steer:spec roadmap` |
| `epic` in `exploring`, child features identified | Recommended | Link them - `/steer:work issues epic #E --add ...` |
| `epic` whose child features are all terminal (at least one `done`) | Human decision required | PO confirms the epic outcome (no command) |
| Nothing queued | Complete | `No action is currently required.` |

Pick one `Current recommended action` by precedence. Read-only and idempotent -
it recommends the transition; it does not perform unapproved writes.
