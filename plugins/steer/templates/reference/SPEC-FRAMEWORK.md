# Spec framework

The `/spec` folder is the **product spine** - the durable source of truth for
what a product does and why. This is the full coupling reference; the always-on
rules state only *when* to create artifacts.

## Lifecycle

| Stage | Lives in | Owner | Stability |
|---|---|---|---|
| Intake | The product's issue tracker (`/spec/tracker.md` - GitHub Issues, Jira, Linear, ...) | PO | Conversational, ephemeral |
| Exploration | `/spec/design` for Greenfield; the originating issue + `intent.md` `Design source` for Brownfield | PO + Dev | Disposable / preserved as a link |
| Spec | `/spec` | Dev or PO (via `/steer:build`) writes; PO approves intent; dev approves the PR | Durable |
| Implementation | `/apps` + `/packages` | Dev | Must conform to spec |
| Non-prod validation | Non-prod environment | PO validates, Dev supports | Working but not production |
| Production | The production environment `policy/delivery.yml` declares | Dev | Deployed |

The spec is the only artifact that persists across exploration, implementation,
validation, and operation. Treat it as infrastructure.

## Structure

```text
/spec
|-- vision.md                   # Why this product exists - plus an `## Open questions` section for product-level ambiguities
|-- users.md                    # Who uses it and what they need
|-- glossary.md                 # Shared vocabulary - PO, devs, and Claude all read this
|-- history/                    # Action history - one immutable file per entry: YYYY-MM-DD-HHMM-<slug>.md (see /steer:reference traceability)
|   `-- README.md               # Format doc: naming, immutability, why it is a directory
|-- tracker.md                  # Which issue tracker this product uses + reference conventions (client-agnostic)
|-- BUILD-STATUS.md             # PO builds only - /steer:build flow state (step, per-feature progress, handoff gate)
|-- PRODUCTIONIZATION.md        # Dev's hardening brief - gaps + Keep/Refactor/Rewrite/Reject per area (/steer:adopt, and /steer:build at handoff)
|-- app/                        # App knowledge docs - usage, workflows, roles, configuration, troubleshooting, release notes
|   |-- README.md               # The guide's index, including every operational runbook
|   `-- runbooks/               # One runbook per deployed operation - created on demand, once deployed
|-- design/                     # Design-export home + the living architecture diagram
|   |-- README.md
|   |-- source.md               # Product-level design-source provenance (Greenfield only)
|   `-- architecture-diagram.md # Living global diagram set: containers, data flow, deployment, data model (Mermaid; opt-in LikeC4) - linked from the root ARCHITECTURE.md
|-- sources/                    # Versioned home for recurring PO source documents, maintained by /steer:spec intake
|   `-- README.md
|-- reference/                  # Durable one-off source/research material feeding the spec (inventories, vendor metadata, DDL dumps, discovery docs) - created on demand by /steer:work tidy, no shipped README
|-- features/
|   `-- [feature-id]/
|       |-- intent.md           # The what and why - PO-facing
|       `-- contract.md         # Behavior rules, API/data model, owning app(s)/package(s)
|-- decisions/
|   `-- 000N-[slug].md          # Architecture decisions worth remembering
`-- learnings/                  # Non-obvious lessons no test, lint rule, contract or `CLAUDE.md` pattern could carry - created on first use
    `-- [slug].md
```

The canonical templates are shipped by this plugin. Use `/steer:spec <id>`
to create a feature's `intent.md` + `contract.md`, and `/steer:spec adr <slug>` for an
ADR - both instantiate from the bundled templates so structure never drifts per feature.

**Open questions live next to their context, not in a separate file.** A question
about one feature goes in that feature's `intent.md` -> `## Open questions`; a
product-level question (flagged before any feature exists - greenfield vision
interview, whole-repo adoption) goes in `vision.md` -> `## Open questions`. Run
**`/steer:spec questions`** to sweep every open question across the spine and drive each
to an answer (or an explicit deferral) - otherwise they accumulate and rot.

### Open-question format (machine-readable)

Each question carries a stable ID and structured fields so a tool can reason
about it - whether it blocks a gate, who owns it, and whether a promoted issue
is in sync. Write them under `## Open questions` like this:

```md
### Q-001 - Should archived records be shown by default?

- created: 2026-06-19     # YYYY-MM-DD the question was first raised (optional; drives staleness)
- status: open            # open | investigating | resolved | deferred | cancelled
- impact: blocking        # blocking | non-blocking
- owner: product          # product | development | design | security | shared
- kind: clarification     # clarification | decision | access | tooling (optional; absent = clarification)
- required_before: intent-approval   # intent-approval | contract-approval | implementation | non-prod-validation | production-release
- tracker:                # issue ref once promoted (e.g. #142), else empty

_Resolution:_ recorded here when answered, then folded into the normative
section of the spec above.
```

`kind:` is **optional** and orthogonal to `owner:` - `owner` is the role that
decides, `kind` is what is being asked (`ENUMS.md` -> `question_kind`). Absent,
it reads as `clarification`. An `access`
question asks for a **grant or confirmation** (a role, an invite, a store
path), **never a secret value** - the answer is committed under
`spec/sources/`. `/steer:spec questions needs` raises `access` / `tooling` /
`decision` questions from repo signals before a wave of work.

The templates ship one example block marked `<!-- steer:placeholder -->`. The
first real question in a file **replaces** it and takes its id; a seed left
beside a real question fails `ci:spec`.

IDs are stable per feature (`Q-001`, `Q-002`, ...) and never reused. When a
question is promoted to an issue, the issue carries the same ID via
`<!-- steer:question-id=Q-001 -->` (see [`ISSUE-SCHEMA.md`](ISSUE-SCHEMA.md)); the
keep-vs-promote test is in [`ISSUE-WORKFLOW.md`](ISSUE-WORKFLOW.md). Resolving a
question means writing the answer into the spec's normative prose, not leaving it
only in the `_Resolution:_` line or the issue.

`created:` is **optional** - stamp it (with today's date) when you write a new
question so staleness can be measured; the SessionStart open-questions hook
escalates a **blocking** question still open after `STEER_QUESTION_STALE_DAYS`
(14), and a **non-blocking** one after `STEER_QUESTION_STALE_NONBLOCKING_DAYS`
(60, or 14 once its feature is `live` - it has outlived the work it was meant to
inform), so neither can rot unseen. When `created:` is absent the hook falls back
to the heading line's `git blame` date, so older questions still get an age.

A bare `- [ ]` item under `## Open questions` is the **retired** pre-structured
format: it has no status, owner, gate, or date, so nothing can age or route it.
The SessionStart hook reports such items on their own line, and
`/steer:setup sync` converts them (the migration ledger's legacy-checkbox entry).
Write new questions only as `### Q-NNN` blocks. `owner:` is the role
that should decide; on promotion it resolves to a GitHub assignee via the
`owners:` frontmatter map in `spec/tracker.md` (see
[`ISSUE-WORKFLOW.md`](ISSUE-WORKFLOW.md)).

### Spec validation (`/steer:spec validate`)

A local, GitHub-independent structural check over the question contract - the
defense-in-depth floor that holds even when the tracker is unreachable. It flags:

- an `open` or `investigating` `blocking` question whose `required_before` is a
  gate the feature has already passed - `intent-approval` once approved, every
  gate once `live` (an approved feature's later gates block their own gate);
- a question missing `status:`, an `open` or `investigating` one missing
  `impact:`, or a `required_before:` that is not a lifecycle gate (**fails**);
- a `deferred` question missing `owner` or `required_before`;
- a question with a `tracker:` ref whose issue is closed but `status:` is still
  `open` (the closed-issue / stale-spec trap);
- a **promoted** question (referenced by an open `spec-question` issue) with no
  `tracker:` ref back;
- a `resolved` question with no recorded resolution folded into the spec;
- a `created:` field present but not a well-formed `YYYY-MM-DD` date (**fails**);
- a `kind:` field present but not a `question_kind` value (**fails**; absent is
  fine - it reads as `clarification`);
- a `blocking` question stale past `STEER_QUESTION_STALE_DAYS` (14), or a
  `non-blocking` one past `STEER_QUESTION_STALE_NONBLOCKING_DAYS` (60; 14 in a
  `live` feature), with no `tracker:` ref - not yet promoted (**warns**,
  mirroring the closed-issue trap: it nudges you to promote or defer, it does not
  block the gate);
- a bare `- [ ]` item under `## Open questions` (**fails**: the retired format -
  `/steer:setup sync` converts it);
- an unfilled placeholder seed in a feature past `draft` or beside real
  questions (**fails** - `/steer:spec approve` removes it at approval, and
  `/steer:setup sync` removes any left behind);
- in a `contract.md`'s `### R-NNN` requirement blocks: a duplicate ID
  (**fails**); a requirement with no Given/When/Then scenario, a test citing
  `<feature-id>/R-NNN` for a removed requirement, or change-oriented wording
  ("now", "no longer", "as before", "previously", "changed to") in a contract,
  which states current truth (each **warns**). Older unnumbered rule bullets
  are not checked.

The mechanical checks also run as the scaffolded **`ci:spec`** CI stage
(`scripts/ci-spec.sh`), which fails on bare checkboxes, stale seeds, malformed
blocks, and a blocking question open at a gate its feature has already passed -
so the contract holds on every PR, not only in a session that ran `validate`.

`validate` runs at `/steer:spec approve` and is called by `/steer:work issues`
(`materialize`, `status`, `reconcile`); a spec-changing PR should run it too.
A failing check blocks the relevant gate - e.g. an approval cannot proceed while
a blocking question gated at `required_before: intent-approval` is **unresolved**,
which is the full `open` / `investigating` / `deferred` set (see `ENUMS.md` ->
`question_status`). Deferral is not resolution: a blocking-but-`deferred` question
keeps blocking until its `impact:` is explicitly reclassified `non-blocking`.

### Contract readiness (mechanically determinable)

Contract **readiness is a derived quality signal, not a human "approved"
decision** - there is no `Status:` field on `contract.md`. Any consumer
(`/steer:work issues status`, the `decompose` precondition) derives one of three
values the same way, so `validate` and `decompose` can never disagree:

- **`missing`** - `contract.md` does not exist.
- **`ready`** - all of:
  1. `contract.md` exists;
  2. every **required** heading is present **and populated** - required =
     `## Behavior rules`, `## Data model` (or an explicit `N/A` under it),
     `## Dependencies`, `## Notable decisions`; optional (not required for
     `ready`) = `## API surface`, `## Implementation pointers`;
  3. no unresolved (`open` / `investigating` / `deferred`) `blocking` question
     with `required_before: contract-approval`.
- **`incomplete`** - `contract.md` exists but fails (2) or (3).

**"Populated" is precise:** a section **fails** if it is empty, whitespace-only,
contains only a bare `*`/`-` bullet, or still contains an unreplaced bracket
prompt (`[...]`). Real prose (or an explicit `N/A` for `## Data model`) passes.

Readiness is reported as `ready | incomplete | missing` - **never** `approved`.

## Rules

1. **Specs are written with Claude's help - by a dev, or by a PO via `/steer:build`.** The PO approves intent; a dev approves the PR before merge. POs are not expected to write specs from scratch.

2. **Specs are organized by user-facing feature, not by code layout.** Code lives in `/apps` and `/packages`, organized however the stack wants. A single feature may span several apps and packages. The link between a spec feature and its code is the optional pointer section in `contract.md` - at most a hint naming the owning app(s)/package(s), not a folder-mirroring rule or a maintained index. If it's stale or absent, find the code by searching the repo.

3. **Spec and code change together.** A PR that changes behavior should also update the relevant `contract.md`. The scaffold's advisory `spec-drift` CI check flags the mismatch but never fails the build (rule `50-done` -> Drift gates), so acting on it is still on the dev opening the PR and the dev reviewing it - and in solo trunk, where there is no reviewer, that check is the only backstop.

4. **Specs describe behavior, not incidental implementation.**

   Example:

   - Spec: User can reset password via email.
   - Code comment or contract detail: Uses a specific hashing algorithm or queue implementation.

   Put technical details in `contract.md` only when they matter for behavior, integration, security, or future maintenance.

5. **When spec and code disagree, resolve the drift explicitly.** Do not let the disagreement sit. Decide one way or the other in a single PR:

   - Fix the code to match the spec, or
   - Update the spec to match the code.

   PO approval is needed if user-facing behavior changed. Dev approval is enough if the change is internal or architectural.

   The wrong move is silently leaving them diverged. If you cannot decide in the moment, open an issue of **kind** `spec-drift` (the `steer:kind` marker plus the GitHub Issue Type - not a label; see `LABELS.md`) and tag a dev. Drift becomes a tracked item, not a quiet failure.

6. **Use the glossary.** If a term needs explaining, add it to `glossary.md` rather than redefining it in every spec.

7. **Trace PO acceptance.** For user-facing changes, the feature intent should show whether the PO accepted the intent and where that acceptance happened.

## Greenfield flow

For a new product, the starting point can be *anything* - a plain idea or
conversation, a written brief, screenshots, or a Claude Design export. Do
**not** assume a design artifact exists. Guide the dev/PO to a real spec:

Steps 1-2 are **product-level, so they run in the workspace repo**. In a
polyrepo member (`spec/PRODUCT.md` present) skip them - `vision.md`, `users.md`,
`glossary.md` and `/spec/features/` live once, in the workspace.

1. **Interview** to fill `/spec/vision.md` (what it is, why it exists, what
   success looks like, what it is NOT), `/spec/users.md` (who it serves, their
   job-to-be-done), and `/spec/glossary.md` (shared vocabulary). Ask, don't
   invent - product-level ambiguities go in `vision.md` -> `## Open questions`.
2. Draft initial `/spec/features/[id]/intent.md` files for the capabilities the
   product clearly needs. Keep scope honest - flag anything ambiguous in that
   feature's `intent.md` -> `## Open questions` instead of guessing.
3. If a Claude Design export exists, read the **local export** (run
   `/steer:reference design-sources`) - never web-fetch the link; a Design
   Artifact link is read with the `Artifact` tool and committed first. The design is
   authoritative for visual behavior; the spec for what the system does. Flag
   conflicts in the relevant feature's `intent.md` -> `## Open questions`.
4. Build under `/apps` and `/packages`, writing `contract.md` as you go. A
   `draft` intent is enough for a dev to build on, the PO approving it before
   the PR merges; `/steer:build` keeps the approval in front of the build,
   since its PO validates each intent in the session and never reads a PR.

A non-technical PO drives this same flow via `/steer:build`, which adapts each
step to plain language and Claude-driven tooling.

**Brownfield** (change to an existing product): triage the issue -> classify it
(Change classification) -> Behavioral and High-risk work writes/updates the spec
or ADR first -> implement -> update the owning `contract.md` if behavior
changed.

## Naming

- Feature IDs are short kebab-case slugs: `user-login`, `password-reset`, `export-csv`.
- ADR files are numbered and slugged: `0003-use-postgres-for-search.md`.

## Architecture Decision Records (ADRs)

**Reversal cost is the only bar.** Write an ADR for a choice that is hard to
reverse later - one whose undoing would mean redoing work built on top of it:
database, auth provider, deployment platform, tenancy or data model. If you
cannot name the work a reversal would force someone to redo, it is not an ADR.
Novelty is not the bar, breadth is not the bar (a pattern every page follows can
still be cheap to undo), and neither is "the next dev will ask why" - that is a
why-comment or a `contract.md` line.

Do not write an ADR for:

- Routine implementation choices, or things obvious from the code itself.
- Decisions about a single feature - its design, an existing ADR applied to it,
  its one exception to a repo rule. Those go in `/spec/features/[id]/contract.md`.
- An **interim stage** or a scope cut ("until X exists"): the feature's
  `intent.md` and `contract.md`.
- A **first-time pattern**. Used in one place it is a `contract.md` line; at a
  **third** use it is house style - the same 3+ threshold `DESIGN.md` uses for
  design tokens - and is recorded in the product `CLAUDE.md`'s patterns
  (`DESIGN.md` for UI). It becomes an ADR only if it then clears the bar.
- A **new workspace package or shared module**: `ARCHITECTURE.md`.
- A **policy value weaker than the seeded one**, or a deliberate older pin: a
  dated note in the policy file or on the pin's line (`CONVENTIONS.md` ->
  Policy deviations).
- **Rollout order, launch gates, operating steps**: a runbook under
  `spec/app/runbooks/`.
- A **question with no option chosen**: an issue, or the spec's
  `## Open questions`. `Proposed` means a decision is made and awaits its
  Deciders, never that a discussion is open.

**The Decision states the choice and the invariants that hold it, not the
mechanism.** File paths, setting names, procedures and rollout order change with
the code; written into the Decision they force a superseding ADR for a detail.

**Once `Accepted` and on the default branch, an ADR is superseded, never
edited** - its body is frozen, and only the header changes (the `> Status:`
line, the ratification stamps, supersession links). A decision that moved is a
new ADR that supersedes the old one in whole or in part. A `Proposed` ADR is
still a draft, wherever it sits.

Number ADRs sequentially. Do not renumber when you supersede one. Mark the old
one as superseded and link to the new one. Status values: **Proposed** (decided,
awaiting its Deciders - or declined by them, when a `> Rejected:` line says who,
when and why), **Accepted** (in effect), **Superseded by [link]** (replaced),
**Deprecated** (no longer in effect, kept for history). An ADR's `> Tracker:`
names the issue where its decision was worked out; accepting the ADR closes that
issue, and superseding it reaches the open issues citing the old one
(`/steer:spec adr`). `/steer:work issues reconcile --all` backstops both and is
the path for a deprecated ADR.

## Greenfield design folder

`/spec/design` is a **readable home for a Greenfield product's design export** -
the artifact Claude reads to extract the spec - plus a traceability link back to
where the exploration happened. It is *not* a prototyping workspace: code
exploration happens on a branch under `/apps`, never there. Link, do not copy -
design explorations are disposable; the spec is what carries forward. A purely
Brownfield repo with no Greenfield phase can delete the folder. See
`/steer:reference design-sources` for the full export-handling walkthrough.

## Template reconciliation (self-healing on re-run)

Some skills **copy** a bundled template into the product repo, where it then
lives on and is revisited across sessions - `PRODUCTIONIZATION.md`
(`/steer:adopt`, and `/steer:build` at handoff), `BUILD-STATUS.md` (`/steer:build`), and per-feature `intent.md` /
`contract.md` (`/steer:spec`). The bundled templates evolve (a `/plugin
update` may add a new section, checklist item, or table row), but a file copied
under an older plugin version is frozen at that older shape. Skills that resume
from such a file by "continuing from the unchecked/empty items" would silently
miss anything added after the file was created - the new gate isn't *in* the file
to be noticed.

**The rule: instantiating skills self-heal on re-run.** Whenever such a skill is
about to act on a file that already exists from a prior run, first reconcile it
against the current bundled template:

- **Diff** the bundled template against the existing file and **splice in** only
  what the file is missing - `##` sections, checklist items (`- [ ] ...`), and
  table rows - leaving the spliced-in items **unchecked / empty**.
- **Match on stable anchors** so nothing duplicates: the section heading, the
  checkbox label, and a table row's key cell (e.g. the gap-analysis **Area**, the
  feature/section name). If an item is already present under any form, leave it.
- **Preserve everything already there.** Never overwrite a filled-in value,
  reorder content, or delete a row the dev/PO added. Reconciliation is **purely
  additive**.
- On a **fresh** run (the file doesn't exist yet) this is a no-op - the file is
  created from the current template as usual.

**Reconcile FIRST, with a forcing command - do not rely on remembering.** On a
resume, reconciliation is the **first action** - before you summarize status,
choose next steps, or continue from the unchecked/empty items. Resuming "from the
checklist" without this step is the exact failure this convention exists to
prevent: the new gate isn't in the file, so it never gets noticed. To guarantee
the comparison actually happens, **run a diff command and act on its output**
instead of eyeballing - surface the headings/checklist items the bundled template
has that the existing file lacks. The bundled helper
`scripts/template-reconcile.sh` does this for **`##`/`###` headings and
checklist items only** (read-only; prints the candidate anchors to stdout) -
its extractor does not emit table rows, so a bundled template that gained a
**table row** shows an empty diff. Diff table rows by eye; an empty helper
diff is not evidence that a table is current. Pass the existing file and the current bundled
template (substitute the real paths):

```sh
sh "${CLAUDE_PLUGIN_ROOT}/scripts/template-reconcile.sh" <existing-file> "${CLAUDE_PLUGIN_ROOT}/<bundled-template>"
```

The command **over-reports**: a placeholder the dev replaced with real content, or
a checklist item they reworded, shows up as "missing" when it isn't. It is a
*candidate* list, not a splice list - it forces you to open the bundled template
and confront the gaps, but you still apply the additive rules above with judgment.
Splice in genuinely-new `##` sections and items; **never re-add a placeholder the
dev already filled in**, and treat a reworded equivalent as already present. Empty
output means the file is current as to headings and checklist items - not as to
table rows, which the helper never emits (see above).

This makes template additions **self-healing**: a repo touched under an older
plugin version picks up newly added sections on its next run instead of silently
missing them.

### Non-additive changes: the migration ledger + version stamp

Reconciliation above is **purely additive** - it splices in what is missing and
never rewrites, reorders, or deletes. So it cannot express a **rename, move,
deletion, default change, in-file token rewrite, or whole-file/whole-section
re-take**. A renamed file looks to the diff
like *old-present + new-absent*, so reconciliation would add the new file and
orphan the old one; a *replaced line* it cannot touch at all. Those transforms live
in the **migration ledger**,
[`templates/reference/MIGRATIONS.md`](MIGRATIONS.md) - the single source of truth
for them. Land a ledger entry in the same change that lands **any non-additive
transform** to a
`templates/spec/` or `templates/scaffold/` artifact; never hand-code the transform
inline in a skill. The test is not "did a file move" but **"can additive
reconciliation carry it?"**

Each ledger entry is keyed by the plugin version that introduced it and is
**idempotent and self-detecting** (a precondition that fires only while the
migration is still pending, plus an action). To know which entries a repo
predates, the spine carries a stamp:

- **`/spec/.version`** records the plugin version the spine was last materialized
  or synced at. `/steer:init`, `/steer:adopt` and `/steer:build` write it at
  hand-off; `/steer:sync` reads it, applies pending migrations, and re-stamps. Resolve the current plugin
  version from `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` - never from
  memory.
- The stamp is an **optimization, not the safety mechanism**: a consumer skips
  entries at/below the stamp, then applies the rest by precondition. Because every
  entry self-detects, a missing or wrong stamp costs extra no-op checks, never a
  bad transform - an unstamped repo is brought current by walking the whole ledger
  by precondition.

**`/steer:sync` is the dedicated driver** for an already-bootstrapped repo;
`/steer:adopt` and `/steer:build` apply the same ledger inline on a resume so a paused
bootstrap isn't blocked. Structural migrations follow the same discipline as
additive reconciliation - read-then-propose, never clobber filled-in content,
`git mv` so history follows, land through a `feat/*` PR.

**Exempt - do not reconcile:**

- **Reference prose** (`templates/reference/*`) is read in place from the plugin,
  never copied into the repo, so it is always current via `/plugin update` -
  there is nothing to reconcile.
- **ADRs** (`/steer:spec adr`) are immutable, point-in-time records. Each run creates a
  new numbered file; you never retrofit new template sections into an accepted
  ADR. Supersede with a new ADR instead (see *Architecture Decision Records*
  above) - never edit history to match a newer template.
