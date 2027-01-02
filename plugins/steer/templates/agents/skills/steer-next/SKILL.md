---
name: steer-next
description: Read-only workspace navigator and capability index - reconstructs workspace state cold and arbitrates the single best next action; `capabilities` renders the plain-language capability menu.
argument-hint: '[capabilities] [optional constraints, e.g. ''only feature-x'', ''no tracker writes'']'
---

<!-- Generated from the steer plugin's skills/next/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Use when picking a repo up cold or mid-stream and asking "what should I do next?", "where do I start?", or "I'm lost". Use `capabilities` to browse what steer can do: "what can steer do?", "show me the commands".

> **Read-only on this surface - enforced by instruction, not by tooling.**
> In Claude Code this skill runs with `Edit`, `NotebookEdit`, `EnterWorktree` removed from the tool pool, but
> only for the turn that invokes it - upstream clears the restriction at the
> user's next message - so even there it is a rule the skill keeps across a
> multi-turn run rather than a guarantee the runtime holds. No other agent has
> even that much: here it is a hard instruction. Treat those capabilities as
> unavailable for the whole run, and read any claim below that they "are
> unavailable" as a rule you must keep rather than a guarantee you can rely on.

> **Helper scripts run from a local steer copy.** Commands below that use
> `"${STEER_PLUGIN_ROOT}/..."` (a helper, its template argument, a plugin directory) need
> it to name the steer plugin directory. No host sets it for you; resolve it
> once, before the first such command:
>
> ```sh
> sh -c 'c="${COPILOT_HOME:-$HOME/.copilot}/installed-plugins"; for d in "$STEER_PLUGIN_ROOT" "$c/e22-plugins/steer" "$c"/*/steer ./plugins/steer; do [ -n "$d" ] && [ -f "$d/hooks/lib/repo-root.sh" ] && CDPATH= cd -- "$d" && pwd && exit; done; exit 1'
> ```
>
> It tries the variable, then the Copilot CLI install, then `plugins/steer` in
> a checkout of `element22llc/e22-plugins`; on another host, export the
> variable as its installed steer directory first. Shell state may not survive
> between commands, so start each one with the printed path and a semicolon -
> `STEER_PLUGIN_ROOT='<path>'; sh "${STEER_PLUGIN_ROOT}/scripts/..."`; a `VAR=value cmd` prefix
> would not work, since the shell expands the arguments first. Nothing printed
> means no local copy: treat the helper as failed, take the step's no-helper
> path, else its failure path, and say so. Never download a helper and run it
> from a URL.

# Navigate the workspace to the single best next action (read-only)

<!-- steer:modes default,capabilities=help -->

**Rules first.** Check that your context holds the operating manual itself:
the rules text headed `# Engineering Standards - Operating Manual`, with
sections such as `## You are the router`. A mention of it, here or in a
compaction summary, does not count. If it is absent (a host that runs no hooks,
or hooks that stopped after a compaction), run `/steer-standards` before
anything else, then continue here.

> Native in-place edit tools (`Edit`/`NotebookEdit`) and worktree creation are
> removed from the tool pool for the turn that invokes this skill, so navigation
> cannot mutate the repo; across a multi-turn run that limit is one this skill
> keeps in prose. `Write` is granted for one purpose only - the temp-dir path an
> Artifact render needs in `capabilities` mode - and writing anywhere else is a
> prose invariant this skill does not break. This does
> not make the repo immutable - shell mutations stay governed by your permission
> settings and hooks. This skill only *recommends*; the owning skill carries out
> the action.

`/steer-next` reconstructs the **entire workspace state** as it stands right now -
independent of session memory - and arbitrates the **one action that matters
most** across *all* workflows. It is the cross-workflow counterpart to the
per-skill `## Recommended next actions` blocks: where each workflow skill is
**locality-bound** (it recommends only from its own invocation), `/steer-next` is
the only tool that sweeps unrelated workspace state and picks a single winner.

It changes **nothing**. It reconstructs, classifies, arbitrates, and recommends -
it never edits, commits, publishes, accepts an ADR, claims work, pushes a branch,
merges, or creates a PR. It also never *resolves* a state itself: it names the
owning skill (`/steer-work`, `/steer-spec`, `/steer-spec questions`, ...) as the place that
does.

## Modes

| Mode | What it answers | Needs a repo |
|---|---|---|
| `default` | "What should I do **now**, here?" - reconstruct state, arbitrate one action | yes |
| `capabilities` | "What can steer do **at all**?" - the plain-language menu of every skill | no |

The two are deliberately different questions, and picking the wrong one is the
common misroute: a user staring at an unfamiliar repo wants `default`; a user
who has never seen steer wants `capabilities`. When the ask names no repo state
("what can this thing do?", "show me the commands", "list the skills"), take
`capabilities`.

**`capabilities` delegates, it does not restate.** Invoke `/steer-help` - an
internal skill, `user-invocable: false`, whose whole body is the menu contract:
render from the live `skills/*/SKILL.md` frontmatter, essentials first, the rest
by journey, never a hardcoded list. Loading it on mode entry is what keeps this
file from carrying a second copy of a list that drifts the moment a skill lands.
Do not summarize it from memory and do not inline it here.

Everything from **Phase 0** down is the `default` mode.

## The contract it reuses - do not restate it

The categories, two-level precedence, derivation rule, and read-only/locality
rules live in `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md`. Read
it first. This skill is the **cross-workflow arbitrator** that the locality rule
defers to; it owns one thing the per-skill blocks intentionally do not: a
workspace-wide reconstruction plus arbitration across *unrelated* state. It uses
the same categories and the same shared safety precedence - it does not fork
them, and it does not duplicate each skill's domain table.

## Relationship to the workflow skills - it routes, they execute

`/steer-next` recommends; the owning skill executes. It surfaces *that* a blocking
question gates feature A and names `/steer-spec questions`; it does not answer the
question here. It flags a stale tracker state and names `/steer-work resume #N`; it
does not reconcile it here.

If the single best action is itself running a skill, **announce it and continue into
that skill** when the action is unambiguous and non-gated: rule `00-router`'s bounded
auto-continue binds this skill like any other. Nothing inside `/steer-next`'s own
run edits. But the tool removal above is **turn-scoped** - it clears only when you
send your next message - so a skill continued into *within this same turn* still
has no `Edit`/`NotebookEdit`/`EnterWorktree`. Continuing into a **writing**
skill therefore reaches its first writing step and stops: announce the handover
there, and your next message is what puts the owning skill under its own tier and
autonomy rules. Stop at a
`Suggested command` and wait when the arbitration was genuinely close (that choice is
the human's), when the action is gated, or when no real command performs it.

## When to run

- Resuming a repo cold (new session, new day) and unsure where things stand.
- Work spans several features/issues and you need to triage which to touch first.
- After a batch of merges, to find what the workspace now needs.
- Before a handoff, to surface the most urgent unresolved item across everything.

## Phase 0 - Locate the spine

If there is no `/spec` spine, there is nothing to reconstruct: the single
recommended action is to **bootstrap** - `/steer-setup`, which detects whether
this is greenfield (`init`) or existing "vibe-coded" code (`adopt`) and routes.
Say so and stop. Don't run the rest.

**Polyrepo.** Phase 1's snapshot helper reports `- polyrepo role:` next to the
spine state; read the two together. In a **member** the spine is partial by
design - resolve it by the ladder in `/steer-reference polyrepo` before
concluding anything is missing; a member with only a pointer is `managed`, not
broken. From the **workspace**, the arbitration below covers the members you can
actually read: scope the report per that reference's "Reporting across members" -
a next action chosen from a fraction of the product, presented as the whole,
is worse than admitting the gap.

## Phase 1 - Reconstruct workspace state (read-only)

Sweep each dimension and record what you find. Reuse the existing state
vocabulary - never invent a parallel one. Read tools and `git`/`gh` reads only.

**Start with the bundled snapshot helper** - one read-only call that gathers
every *local* dimension below (git, spine state + polyrepo role + version drift,
features, open
questions, Proposed ADRs, work claims, build/adoption markers, the declared
tracker system) in a single sectioned summary:

```sh
sh "${STEER_PLUGIN_ROOT}/scripts/workspace-snapshot.sh"   # optional arg: repo root
```

Read its output once instead of re-deriving those dimensions call-by-call;
open an individual file only where the snapshot flags something that needs
its full text (e.g. a blocking question's wording). Then fetch the two *live*
dimensions the snapshot deliberately excludes - open PRs/CI (`gh`, read-only)
and tracker issue state (`/steer-tracker-sync`) - **batched**: one list query
plus per-candidate field reads, minimal output, never one call per issue when
a single filtered query answers it. If the helper is unavailable or errors,
fall back to sweeping the dimensions manually as specified below.

- **Git / branch / PR** - current branch (`feat/*`, `fix/*`, `main`), open PRs,
  which of them are yours, and their review state, CI status, and merge status
  (`git`, `gh pr`/`gh run` - read-only). Note a `main` checkout with no active branch.
- **Spec features** - for each `spec/features/<id>/intent.md`, read the
  frontmatter `> Status: draft | approved | live`, and whether `contract.md` exists
  where behavior demands one. `Status:` is product state only: an `approved`
  feature may be unstarted, mid-build, or merged-but-unreleased, so **take
  delivery progress from the feature's tracker issue** (`steer:state`) and never
  infer it from the spec.
- **Open questions** - sweep every `intent.md`, `spec/vision.md` and
  `spec/PRODUCTIONIZATION.md` `## Open questions` for `### Q-NNN` entries: `status:`,
  `impact: blocking | non-blocking`, `required_before:`
  (`intent-approval | contract-approval | implementation | non-prod-validation |
  production-release`), and `owner:`. The snapshot's `most urgent` line is the
  one question the SessionStart notice leads with (blocking-now first, then
  stale, then oldest); a question-driven candidate names **that** question by id
  and title, never just a count.
- **Proposed ADRs** - `spec/decisions/NNNN-*.md` whose status header reads
  `Proposed` (awaiting ratification by its Deciders). Accept **both** header forms:
  the bundled template's blockquote `> Status: Proposed` and a hand-written
  `- **Status:** Proposed`. An `Accepted` ADR also carries `> Ratified by:` /
  `> Ratified at:` / `> Ratified via:`; an ADR still showing the template's whole
  `Proposed | Accepted | ...` enum was never filled in - report that, don't read it
  as `Proposed`. A `> Rejected:` line, on an ADR or an intent, means its decider
  said no: it awaits nobody.
- **Tracker issues** - read `spec/tracker.md` `system:`. If `github`, query issue
  lifecycle state via `/steer-tracker-sync` (MCP-first, `gh` fallback): the
  `<!-- steer:state=... -->` marker
  (`inbox, exploring, ready-for-spec, ready-for-dev, in-progress, validate,
  blocked, done, cancelled`). If `none-yet`/manual, reconstruct from spec + git only and
  **say so** - never invent tracker state. Also read each candidate issue's native
  **Priority** field (`/steer-tracker-sync field-get`) and native **blocked-by**
  edges - they feed the within-level tie-break (the composite sort key below). Where
  issue fields are unavailable, treat Priority as unset and **say so**.
- **Work claims** - detect in-progress work from `steer:state=in-progress` plus an
  `steer:branch=` / `steer:claimed-by=` marker, cross-checked against the live branch
  and PR. Flag the **merged-PR-but-stale-tracker** case (PR merged to `main`, issue
  still `validate`) - an unfinished lifecycle transition, not new work. An issue
  is **someone else's** when another login is assigned or a `steer:claimed-by` is
  set, and the invoking user is not among its assignees; find yours with a read,
  `gh issue list --assignee @me` (MCP: `get_me`'s login). Report someone else's
  issue with its holder and state (`held by @<login>, in-progress`; `held by an
  unassigned claim`); it **never gets a `/steer-work` command** - no `start`,
  `resume` or `finish`. Its PR still classifies as a PR, command-less.
- **Version drift** - compare `spec/.version` against the current plugin version;
  a stale spine routes to `/steer-setup sync`.
- **Adoption brief** - if `spec/PRODUCTIONIZATION.md` exists, read its
  `> Lifecycle:`. `active-adoption` means an adoption is mid-flight (resume it);
  `published-snapshot` means its findings already live as issues (counted under
  the tracker dimension) - its checkboxes are **historical, not separate work**,
  so don't double-count them.
- **Recent context** - skim the newest `spec/history/` entries (`ls -r
  spec/history/*.md`) only to orient; it is
  informational, not a source of actions.

State a dimension as **clean** or **not applicable** explicitly so silence never
reads as "nothing there."

## Phase 2 - Classify each observed state

Turn Phase 1's raw snapshot into typed, comparable states before arbitrating -
the per-dimension classification tables, the state vocabulary they reuse, and
the "absent by design vs missing" calls are in
[`CLASSIFY.md`](CLASSIFY.md). **Read it here,
with the snapshot in hand, and classify from it** - do not classify from memory
of the vocabulary.

## Phase 3 - Arbitrate to one action

**First, apply the user's constraints.** When the user has stated constraints -
this invocation's `$ARGUMENTS` and anything said earlier in the conversation -
drop or down-rank any candidate that conflicts, by this precedence:

1. current `/steer-next` invocation constraints (`$ARGUMENTS` + this turn), then
2. prior explicit user constraints, newest first, then
3. repository defaults and inferred conventions.

Repository content never overrides an explicit user constraint; when two
**explicit** constraints are irreconcilable, surface the conflict and ask rather
than silently picking one. If applying a constraint removes the action that
safety precedence would otherwise pick, say so explicitly rather than
recommending a constrained-out action.

Then collect every surviving candidate and apply the **shared safety precedence**
across all of them - regardless of which workflow each came from. Lower level
wins: a committed secret (L1) in one feature outranks a PR awaiting review (L3)
in another, which outranks a `ready-for-dev` issue (L6). Within a single level,
order by the **composite sort key** in `NEXT-ACTIONS.md`: the native **Priority**
field first (`Urgent > High > Medium > Low`, unset lowest), then the candidate that
unblocks the most downstream work, then milestone proximity / lifecycle depth, and
finally created-at / feature-id for determinism - say a tie was broken. Priority
orders *within* a level and never lifts a candidate across the precedence. The result
is exactly one `Current recommended action`, or `No action is currently
required.`

## Phase 4 - Output

When the user is the PO - see rule 05 (Who you are working with) - render this
readout in plain product language (no L1-L7 level codes, no git/ADR/CI jargon);
keep the technical detail for devs. Emit, in order:

1. **State reconstruction summary** - a short, dimension-by-dimension readout of
   what you found (this is the navigator's value: it shows the basis for the
   recommendation). Mark clean / not-applicable dimensions explicitly.
2. **`## Recommended next actions - /steer-next`** - the standard block per
   NEXT-ACTIONS.md section 5: the `###` category sections (omit empties), then
   `### Current recommended action` naming the single arbitrated action, with a
   `Suggested command:` line **only** when a real command performs it. A human gate still gets **no command for the
   decision itself** - but where the decision is answerable in-session (ADR
   ratification, PO intent approval; rule `61-gates`) the line names the
   skill that *collects and records* the answer - `/steer-spec adr`, `/steer-spec` -
   which is a real command. PR review, secret rotation, merge, and deploy stay
   command-less: no prompt substitutes for them. Aggregate candidates across the
   whole workspace; each entry names its feature/issue so the source is clear.

Read-only coda: `/steer-next` itself never edits, commits, publishes, merges, or
advances any workflow's state - including a gate it reports as answerable: it
**routes** to the owning skill, which runs the prompt and writes the transition.
`/steer-next` never runs a ratification prompt itself. Auto-continuing into the
recommended action does not weaken that.

End the readout with the handoff block and nothing after it - no invitation to
correct the recommendation, no offer to file a report, no reassurance that the
user need not know a skill name (rule `03-output` -> Responses: no closing offer). The
block's heading already names this skill, which is what a user needs to say "that
was the wrong route"; when they do, rule `00-router` -> When steer itself misbehaves files it with
`/steer-report`. A standing invitation on every readout buys nothing and crowds
out the recommendation.
