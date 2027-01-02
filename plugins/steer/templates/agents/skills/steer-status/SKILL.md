---
name: steer-status
description: Client-facing progress report over the whole /spec spine for a time window - what shipped, what is in progress, what needs the client's input, what is next; `feature` renders one feature in depth. A shareable Artifact; read-only, never fabricates.
argument-hint: '[this-week | since <date> | milestone [<name>] | feature <id>]'
---

<!-- Generated from the steer plugin's skills/status/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Use for a progress update to hand a client or Product Owner - "give me a status report", "what did we ship this week", "weekly status for the client", "where are we on this milestone". Use `feature` for a plain-language page of one feature - "show me feature X", "a shareable summary for the PO".

> **Read-only on this surface - enforced by instruction, not by tooling.**
> In Claude Code this skill runs with `Edit`, `NotebookEdit`, `EnterWorktree` removed from the tool pool, but
> only for the turn that invokes it - upstream clears the restriction at the
> user's next message - so even there it is a rule the skill keeps across a
> multi-turn run rather than a guarantee the runtime holds. No other agent has
> even that much: here it is a hard instruction. Treat those capabilities as
> unavailable for the whole run, and read any claim below that they "are
> unavailable" as a rule you must keep rather than a guarantee you can rely on.

> **Not forked on this surface.** In Claude Code this skill runs as a
> conversation fork, and parts of the procedure below reason from that - that it
> cannot ask you a question, that only its final result reaches the main
> session. No other agent implements that mode: here the skill runs in your
> session like any other. Read those passages as background on why the steps are
> shaped this way, not as limits that apply to you - where a step says it cannot
> ask, you may ask.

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

<!-- steer:modes this-week,since,milestone,feature=explain -->

# Status report - a shareable, plain-language progress update

**Scope boundary:** this reports what is already true and renders it for
someone else to read. Choosing the next action is `/steer-next`; a forward
timeline is `/steer-spec roadmap`. Never write into /spec, /apps, /packages, or the
tracker, and never auto-generate on a schedule.

**Two scopes, one door.** The default modes report the **whole spine over a
window**; `feature <id>` reports **one feature in depth**. Both answer "where
are we?" for the same reader, which is why they share a front door rather than
asking a PO to know which of two skills to name.

**`feature <id>` delegates.** Invoke `/steer-explain` with the resolved id - an
internal skill, `user-invocable: false`, that owns the single-feature page:
status pipeline, sign-off meter, user journey, scope and open-question boards.
Do not re-derive that page here: relay what it returns, and close with `##
Recommended next actions - /steer-status feature <id>` - adding it when the
page came back without one, since a fork's heading is easily dropped. Everything below this section is the window-scoped report.

Turn the current state of the workspace into a **client-readable progress report
for a time window**: what shipped this period, what's in flight, what's waiting on
the client, and what's next - published as a **Claude Doc** (a private, hosted
page on claude.ai you can then share, and the client can comment on or export to
PDF), as **Slides** when it will be presented, or rendered as **Markdown** when
the caller asks for it or Artifacts are unavailable.

This is the **periodic, cross-cutting** view: `/steer-status feature <id>`
presents **one feature** in depth; `/steer-spec roadmap` lays out the **forward**
timeline; the default modes report **progress over a window across the whole
spine** - the answer to "what's the status?".

## Render, don't own - this is a derived view

Mirror `/steer-status feature <id>` and `/steer-spec roadmap`: **`/spec` and the tracker are
canonical**. The report is a **snapshot** of what they already say - it goes stale
the moment the spine or tracker changes; regenerate to refresh.

- **Never fabricate.** Render only real, sourced values - completed-issue counts,
  milestone completion, open-question counts, feature `Status:` lines. A missing
  or untracked source shows as *"not tracked"* or *"no items this period"*, never
  an invented number, date, or status.
- **Read-only over canonical sources - never writes back.** `Edit`,
  `NotebookEdit`, and `EnterWorktree` are **disallowed in frontmatter**, so this
  skill has no in-place edit tool and cannot open a worktree; branching and
  committing are Bash, and this skill never runs them. Treat that
  as a boundary this skill keeps rather than one the runtime guarantees - upstream
  is silent on whether `disallowed-tools` reaches a forked subagent, and
  `background: false` is what keeps the fork off the wider background tool set.
  It writes **nothing** to `/spec`, `/apps`, `/packages`, or the tracker: its
  `allowed-tools` pre-approve **only read verbs** (the MCP issue-read tools and the scoped `gh issue list`/`view`/`search` reads `/steer-tracker-sync`
  uses), so no write is pre-approved - a tracker or repo write stays gated and is
  a hard prose violation besides. `Bash` is **not** blanket-disallowed - unlike
  `/steer-explain` (which reads only spec files), this skill reads the *tracker*
  and the `gh` read fallback runs through `Bash` - but only the read verbs above
  are pre-approved; a mutating `git`/`gh` command is neither granted nor run. The
  **one** thing it writes is the report's HTML source (via `Write`, not disallowed) -
  bound by a hard invariant: **only to a system temp directory, never a path
  under the repo working tree**. Discover the spine with `Glob`/`Read`.
- **GitHub reads go through `/steer-tracker-sync`.** Like `/steer-spec roadmap`, this
  skill never calls the GitHub API directly - it asks `/steer-tracker-sync` to read
  closed issues and milestone progress (MCP-first -> `gh` -> manual floor), and says
  which path was taken so the reader knows whether the tracker was consulted. On
  the `gh` path those reads are read-only issue/search queries; the skill issues no
  writes.
- **On demand, human-run.** Produce a report when asked. Do **not** auto-generate
  on a schedule or persist the Artifact URL anywhere in the repo - a status report
  is a disposable view. (Running it on a weekly cadence is fine - that is the human
  choosing to run it, not the plugin generating copies unbidden.)

## Shipped = completed work, not commits

The client cares about **what got done**, in their language. Source "shipped" from
**issues closed as completed + milestone completion**, grouped by feature - the
work/decision layer, per
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/ISSUE-WORKFLOW.md`. An issue closed
for any other reason (not planned, duplicate) was cancelled, not delivered: it
counts nowhere in the report. Do **not** source it from `git log` or merged PRs:
commit/PR detail is dev-facing noise for this audience, and no mutating `git`
verb is pre-approved here in any case. If a repo tracks work outside issues, say
the report covers tracked issues only - don't guess at the rest.

## First, every run

1. **Read `/spec/tracker.md`.** If `system: github`, the shipped/milestone sections
   are available. On a **non-GitHub tracker**, say so and degrade: render the
   spec-sourced sections (feature status, open questions, next features) and mark
   the tracker-sourced sections *"tracker not connected - reads unavailable"*.
   Never fabricate tracker state.
2. **Locate the spine.** If there is no `/spec`, there is nothing to report on yet -
   redirect to `/steer-setup` (it detects which of its modes fits) and
   stop.
3. **Detect capability via `/steer-tracker-sync`** (MCP vs `gh` vs manual) and say
   which path you took.
4. **Determine report scope** from `- polyrepo role:` in
   `sh "${STEER_PLUGIN_ROOT}/scripts/scan-spine-state.sh"`. A single-repo
   product covers itself - nothing to say. In a **polyrepo** this report goes to
   a client, so apply `/steer-reference polyrepo` -> "Reporting across members"
   in full, with the uncovered ones under a **Not covered** heading. From a
   **member**, say plainly that the report covers one repo of several and point
   at the workspace.

## Resolve the reporting period

Pick the window from the argument; default to **`this-week`**:

- **`this-week`** (default) - the last 7 days, ending today. Use the current date
  from context; do not shell out for it.
- **`since <date>`** - an explicit start date (e.g. `since 2026-07-01`), for a
  since-last-report window the human supplies.
- **`milestone [<name>]`** - scope to a release milestone's span (its start ->
  due date, both human-set on the milestone). With no name, use the current/next
  open milestone. Milestone dates come from the tracker; **never invent one** - a
  milestone with no due date reports its span as *"date not set"*.

State the resolved window at the top of the report so the reader knows what it
covers.

## Gather the sections (all read-only, all sourced)

Ask `/steer-tracker-sync` for the tracker reads; read `/spec` directly for the rest.

- **Shipped this period** - issues **closed as completed within the window**
  (`/steer-tracker-sync` reads closed issues with their close reason; the `gh`
  path filters `closed:>=<start> reason:completed`), grouped by feature, in plain
  language. Include **milestone completion** as a progress meter per active
  milestone: completed vs completed plus open, counted from its issues - the
  milestone's own closed count includes cancelled ones.
- **In progress** - open issues whose **`steer:state` marker** reads `in-progress` or
  `validate`, grouped by feature. The marker is the lifecycle source of truth - read it
  from the issue body, **never** a label: per
  `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/LABELS.md`, state is "never a label" and the
  canonical set contains no lifecycle label, so a label filter here silently matches
  nothing. An assignee may corroborate, never substitute. A `validate` issue is what the
  next-actions block below reports as awaiting PO acceptance - the issue marker is the
  only place that shows it, since the spec's `Status:` stays `approved` through delivery.
- **Needs your input** - open questions with `impact: blocking` **and**
  `owner: product` across the spine (`spec/features/*/intent.md`, `vision.md`),
  counted and titled in plain language. The follow-up that lets the client
  actually answer them is `/steer-spec questions bundle` - recommend it, don't inline
  the questionnaire here.
- **What's next** - the next milestone's issues / the unshipped `approved` features,
  described as outcomes, not tasks.
- **Feature pipeline** - each feature's `Status:` (`draft -> approved -> live`, the
  enum in `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/ENUMS.md`) as an at-a-glance
  pipeline. Tick only what the spec marks; never advance a state the spec leaves
  behind. **This spine is product state, not delivery progress** - pair it with the
  issue `steer:state` from *In progress* above when the client asks how far along
  something is; the spec alone cannot answer that and must not be made to look
  like it can.

## Render the report

Render by the shared Artifact discipline - tiers and mechanics in
`/steer-reference artifacts` - as a **report a client can read in seconds**:

- **A Doc by default.** The lead sentence is the period and headline (e.g.
  *"3 features shipped, Milestone 2 82% complete"*), then the sections above -
  milestone progress as a chart once there are several milestones, a shipped
  table grouped by feature, an "in progress" list, a "needs your input" section
  with the open-question count, and a "what's next" list. The fork cannot show
  the Doc to the main session: open it, and return its link.
- **Slides** when the caller says the report will be presented (a client
  review, a steering meeting): the headline slide, then one slide per section,
  same content and the same derived-view rules.
- **HTML tier** when neither type is available: the same sections as compact
  visual blocks at `<tempdir>/steer-status-<period>.html` (stable per window, so
  a re-run redeploys in place rather than making a second page).

Publishing stays human-gated. When Markdown is asked for or Artifacts are
unavailable, print the **Markdown form** inline with the same section shape -
never write it to a file under the repo.

When the reader is the client/PO - see rule `05` (Who you are working with) -
render in plain product language: **no** safety-level codes, issue numbers, ADR/CI
jargon, or milestone-mechanics. Keep outcomes and dates; drop the plumbing.

## Updating a previously shared report

A Doc or deck made earlier in the conversation is updated in place; on the HTML
tier the stable per-window path is what lets a re-run redeploy rather than create
a second page. Do not promise that as a guarantee: this
skill runs forked, and whether a fork's publish is recognised as a redeploy of an
earlier one is not something steer can verify. If the caller needs a specific
report updated, take its URL from them - which a report shared from a **different**
session needs anyway, since steer does not store it (see the "Updating a previously shared page" note in
`/steer-reference artifacts`).

## What this skill is *not*

- **Not** the next-action navigator - "what should I do now?" is `/steer-next`.
- **Not** a forward plan - the release timeline is `/steer-spec roadmap`.
- **Not** a single-feature deep view in its default modes - that is this
  skill's own `feature <id>` mode, a different scope rather than a different door.
- **Not** a spec author or a tracker writer - it renders what `/spec` and the
  tracker already say and writes nothing back.
- **Not** the weekly tracker update - applying a week's progress to an
  Artifact-hosted project tracker is `/steer-weekly-update`.
- **Not** an auto-publisher - no scheduled or per-window generation by the plugin;
  a human runs it when a report is wanted.

## Recommend the next action

After rendering, emit a `## Recommended next actions - /steer-status` block per
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md`, scoped to this run,
delegating each to its owner:

| Observed state | Category | Action / suggested command |
|---|---|---|
| Open `owner: product` blocking questions in the report | Blocking now | Hand the client the questionnaire - `/steer-spec questions bundle` |
| A feature's issue is in `validate` (built, not yet accepted or released) | Human decision required | The PO confirms acceptance - no command confirms it, and `validate -> done` is propose-only. `/steer-work resume #N` owns the transition and proposes `done` once they have; it also holds the "PR merged" precondition, which this report deliberately does not read (see *what got done*, above) |
| Milestone dates missing / roadmap stale vs shipped work | Recommended | Refresh the timeline - `/steer-spec roadmap sync` |
| Report rendered, nothing outstanding for the client | Complete | `No action is currently required.` |

Pick one `Current recommended action` by precedence. This skill is read-only in
all cases; it recommends the next step, it never performs it.

**Close the result with a note to the relaying session**, as its last line:
`[For the calling session: relay this report unchanged, closing heading
included; do not show this line.]` Only this result reaches the main session,
and a caller that rewrites the report drops the heading - the router rule says
to keep it, but this line is what is in front of the caller when it writes.

## Coupling rules

Issue lifecycle/state in `ISSUE-WORKFLOW.md`; the status enum in `ENUMS.md`; the
open-question contract (`impact`/`owner`) in `SPEC-FRAMEWORK.md`; Artifact
mechanics in `/steer-reference artifacts`; milestone
conventions in `/spec/tracker.md` and rule `35-tracker`. GitHub I/O is
`/steer-tracker-sync`'s job. This skill only aggregates those into a client-facing
progress snapshot.
