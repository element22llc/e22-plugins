# `/steer:work issues`

The GitHub Issues lifecycle for the `/spec` spine - the backlog half of
[`/steer:work`](work.md); the `issues` skill behind it is internal and is not
typed on its own. A thin orchestrator: it delegates product/spec reasoning to `/steer:spec`, audit
findings to `/steer:audit`, drift to `/steer:audit spec`, and question promotion to
`/steer:spec questions` - and routes GitHub reads/writes through
`/steer:tracker-sync`, with one sanctioned exception: the `bootstrap-labels`
mode's inline label creation.

!!! info "When to use"
    Use to manage the backlog: capture an idea, triage the inbox, brainstorm,
    materialize a spec, decompose into work, check status, or reconcile.

**Argument hint:** `/steer:work issues [capture | triage [#N|--all] | brainstorm | materialize | decompose | epic [--new "<title>"] [#E --add #F1,#F2] | status | board [--all] | reconcile [--all] | publish-audit [<target>] | publish-drift [report] | publish-adoption | publish-findings [--source <id>] | bootstrap-labels] [#issue | feature-id]`

## Phases

```mermaid
flowchart LR
    capture --> triage --> brainstorm --> materialize --> decompose --> status --> board --> reconcile
```

| Phase | What it does |
| --- | --- |
| `capture` | Record a raw idea as an issue without losing open questions. Searches the existing backlog first - open **and** closed - to dedupe and to link related/dependent/conflicting issues. A closed duplicate is the one that matters most: filing it again is how the same rejected or already-shipped idea re-enters the backlog. |
| `triage` | Sort the inbox; set state/labels, and **escalate-only auto-set the native Priority field** from mechanical signals (`risk:security`->Urgent, blocking-question gate->High, ...) - `max(current, floor)`, never downgrading a human's value. Effort/dates stay human-set. |
| `brainstorm` | Explore an idea before committing to a spec. Searches the existing issues (open **and** closed) to surface overlaps, dependencies, and conflicts, and records them as related-issue cross-links. |
| `materialize` | Turn an explored idea into a `/spec` intent. (Features only - an epic has no intent and is not materializable.) |
| `decompose` | Break a spec into tracked work items (Feature -> Tasks/Bugs). A `draft` intent is enough; approval gates the merge. It also splits a large bug or task into slices, from the issue's own acceptance criteria: no intent or contract needed. |
| `epic` | Manage the tier **above** features: create an epic (`--new`) and link existing features under it (`#E --add #F1,#F2`) as native sub-issues, so a goal spanning several features is one `Epic -> Feature -> Task` hierarchy. `Type=Epic` is set only when the org enables it; otherwise the epic keeps `steer:kind=epic` with the Type unset. Milestones stay release grouping - an orthogonal axis. |
| `status` | Report lifecycle state across issues; for an epic, a child-feature rollup. |
| `board [--all]` | Read-only ranked, relationship-aware backlog overview (Ranked / Taken / Relationships / Dedup candidates / Hygiene); issues someone else holds are listed under Taken, never ranked. Never writes; defers cross-workflow "what's most critical" to `/steer:next`. |
| `reconcile [--all]` | Bounded re-sync of issues against the spine. `--all` widens the sweep to every open issue - the after-the-fact recovery path for issues created without a contract - and clears stale ones in one pass: issues a merged PR already delivered (evidence tiered strong / medium / weak; a polyrepo member PR matching only by its `issue/<N>-` branch is weak - shown as a candidate, never proposed for closing), an `Accepted` ADR's still-open `> Tracker:` issue, open issues tied to a `Superseded` or `Deprecated` ADR (by its `> Tracker:` line, or text citing it), resolved questions whose promoted issue is still open (unless a `Proposed` ADR holds it as its `> Tracker:`), issues idle past `workflow.stale_issue_days` in `/spec/tracker.md` (default 90, routed by state: unstarted ones proposed as not planned, claimed ones surfaced to their owner), and in a polyrepo every member's tracker, swept the same way against that member's own PRs, with stray product issues flagged for a move and unreachable members named. Proposals are grouped by decider and confirmed once. |
| `publish-audit [<target>]` | File an `/steer:audit` finding set as an audit-run parent plus selected finding children. The selection comes from the session or from the filled audit triage - a triage Claude Doc's link or the HTML page's export - filing exactly the checked findings and flagging any key that no longer matches. |
| `publish-drift` | File an `/steer:audit spec` finding set as decision-checklist `spec-drift` issues; never auto-resolves. |
| `publish-adoption` | Reconcile selected `spec/PRODUCTIONIZATION.md` gaps into `kind=finding` / `source:adoption` issues (stable `finding-key` per gap). |
| `publish-findings` | File `kind=finding` issues from a `/code-review` or `/security-review` run (`--source code-review\|security-review`). |
| `bootstrap-labels` | Idempotently create/reconcile the supported label taxonomy (`gh label create --force`) so Issue Forms and agent labels actually apply. |

## Boundaries

- The `issues` modes **never edit code** - that is what the delivery
  subcommands of `/steer:work` do.
- `/spec` stays product truth; the issue is the work/decision layer.
- **In a polyrepo, the tracker and the specs live in the workspace.** A member
  repo (`spec/PRODUCT.md`) carries neither `spec/tracker.md` nor
  `spec/features/**` by design, so both are resolved at the workspace first -
  never filed locally to work around the absence. Two facts shape decomposition:
  **sub-issues do cross repositories** within an org (100 children per parent, 8
  levels), so a workspace epic can parent member issues unmodified; **closing
  keywords cross only when qualified**, so a member PR closes a workspace issue
  with `Closes owner/repo#N`, never a bare `#N`. See
  [Product spine](../concepts/product-spine.md).
- Agent-authored issues follow a machine-readable contract (stable headings +
  hidden markers + managed blocks) so they round-trip safely.
- **Clickable references.** Rendered issues surface their references for a human
  reader without disturbing the markers: every spec/code file path becomes a
  Markdown link to the file on the default branch (`REPO_BLOB_BASE/<path>`, with a
  `#L<n>` anchor when a line is cited), and implementable kinds carry a visible
  `Delivery` line mirroring the `steer:pull-request` / `steer:branch` markers so
  the delivering PR/branch is clickable. Markers stay canonical; the links and
  line are the derived view.
- **Related-issue links.** When `brainstorm`/`capture` find a connection to
  another issue, it's recorded under a `Related issues` heading as
  `#N - <relationship> (why)` - `relates-to`, `depends-on`, `blocks`,
  `conflicts-with`, `supersedes`, or `superseded-by`. The `#N` mention creates
  GitHub's native backlink (GitHub has no typed relationship beyond
  parent/sub-issue). A `conflicts-with`/`supersedes` is **surfaced for a human**,
  never auto-resolved.

See the [Lifecycle](../concepts/lifecycle.md) for the full state set, and
[`/steer:work`](work.md) for execution.
