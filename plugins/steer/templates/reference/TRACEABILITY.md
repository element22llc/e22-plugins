# Traceability & living documentation

Full prose behind the always-on rules `30-spec` (Living documentation, internal
ids off end-user surfaces), `35-tracker`, and `50-done` (Drift gates, SOC 2 /
ISO 27001 alignment). Loaded on demand via
**`/steer:reference traceability`**.

The goal: a PO can express intent in plain language, a dev can review precise
contracts, and anyone - including an auditor - can walk the chain
**intent -> spec -> tracker ref -> implementation -> review -> release** months
later. Claude does the translation and bookkeeping *in parallel with the
work*; humans approve, review, and stay accountable.

---

## 1. Living documentation - the natural-language-to-spec contract

The user is never required to write structured artifacts. They describe goals,
constraints, decisions, questions, and changes in plain human language; Claude
converts that into the durable artifacts below **as the conversation happens** -
and proposes the update rather than silently rewriting anything a human
already approved.

### Routing table

| The human says (in any words)... | Claude updates / proposes |
|---|---|
| "Users should be able to...", a new goal, a scope change | Feature `intent.md` (what/why, user experience, acceptance) - PO approves scope changes |
| "Actually, it should behave like..." (requirement evolved) | The owning `contract.md` (+ `intent.md` if scope moved) - same PR as the code |
| "Let's go with X over Y" (trade-off accepted, hard to reverse) | ADR via `/steer:spec adr`; one entry in `/spec/history/` |
| "I'm not sure / we'll decide later / ask the client" | A `## Open questions` entry (see `SPEC-FRAMEWORK.md` -> Structure for the `intent.md`-vs-`vision.md` placement rule) |
| "How does someone use this?" answered, a workflow settled, a role defined | App guide (`/spec/app/`) - usage, workflows, roles & permissions, configuration |
| A deployed operation added or changed - how to release, roll back, restore, rotate | Its runbook `/spec/app/runbooks/<slug>.md` (template `templates/spec/runbook.md`) and a line in the runbook index `/spec/app/runbooks/README.md` - same PR as the change |
| "Ship it / that's what I wanted" (validation, release-worthy change) | Release notes in the app guide; the PO-acceptance checkbox in `intent.md` (its `Status:` becomes `live` only at the actual release) |
| A **notable event** - decision ratified, scope changed, repo-level event, PO document absorbed, incident (not an ordinary merged change) | `/spec/history/` entry: what, why, who asked, refs |
| "We ran QA / UAT on <env> and found..." | Scripts in `/spec/testing/`; the run's report in `/spec/testing/runs/YYYY-MM-DD-HHMM-<slug>.md`, immutable once merged; each fix item an issue; a decision the run surfaced goes in the owning `contract.md` or an ADR - never only in the report |
| "That failed because..." - a non-obvious root cause the final code, tests and docs do not explain | The strongest home that can carry it, learning file last - see section 3 |

**In a polyrepo member** (`spec/PRODUCT.md` present), the product-level
destinations in this table - `/spec/history/`, `/spec/app/`,
`/spec/features/` - are the **workspace's**. Do not create them locally: route
the entry to the workspace checkout (`workspace.path` in `spec/PRODUCT.md`), else
carry it in the PR description. `spec/decisions/`, `spec/design/` and
`spec/learnings/` are the member's own, so ADRs and learnings are recorded
normally.

### Extraction discipline

- **Extract, don't embellish.** Capture what was said; route what was *not*
  said (gaps, ambiguity) to `## Open questions`. Never invent an answer to
  make a spec look complete.
- **Identify ambiguity out loud.** When intent could mean two things, say so
  and ask - a one-line question now beats intent drift at review.
- **Same change, not "later".** Doc updates ride in the PR that changes the
  behavior. A wrap-up documentation pass is already drift. The PR that
  establishes the stack or first app also retires the scaffold's now-false
  placeholder prose.
- **Proposals, not stealth edits.** Updating an *approved* intent or a
  ratified decision is itself a change - propose it and get the owning
  human's yes (PO for intent, dev for contracts/ADRs).
- **Declined != dropped.** If the human declines an update, record the
  divergence as an open question so it stays visible.

### Two audiences, two registers

| | PO-facing | Dev-facing |
|---|---|---|
| Artifacts | `vision.md`, `users.md`, `intent.md`, app guide, release notes, history "why" lines | `contract.md`, ADRs, implementation pointers, `PRODUCTIONIZATION.md`, runbook, tests |
| Register | Plain language, no stack vocabulary, user-visible outcomes | Precise enough to implement and review against: rules, data, APIs, error states |
| Owns | Intent, user workflows, acceptance criteria, product decisions, open product questions | Contracts, architecture, tests, infra, security, operations, release readiness |

Don't make a PO read code (or a contract) to learn what the product does -
that's what the app guide and intents are for. Don't make a dev reverse-
engineer intent from prose - that's what contracts and ADRs are for.

### The end-user surface carries no internal ids

Both registers above are *internal* - a PO reads bookkeeping refs fluently. The
app's own users do not, and rule `30-spec` (Living documentation) keeps every
internal identifier off the surfaces they read:

- **App UI copy** - page, section and nav titles, labels, badges, chips,
  tooltips, empty and error states, validation messages, in-app changelogs,
  onboarding text, notification and email templates.
- **End-user docs** - the `/spec/app/` guide copy, troubleshooting, and release
  notes. State what changed for the user ("archived vendors now appear in
  search"), not the record that authorized it ("implements ADR 0004 /
  PROJ-214"). The `/spec/app/` **operational runbooks** are the exception:
  they are dev-facing, so they keep their refs.

Name things in the product's own domain language; `spec/glossary.md` is the
source for it, which is why the app guide uses its terms in context rather
than copying or linking it. If a user genuinely needs an identifier to quote back - a
support code, an audit reference - that is a **product feature with its own
contract and its own format**, not an internal id passed through. A leaked ADR
number in a tooltip is a drift signal too: it means a dev-register artifact was
pasted into a user-register one without translation.

---

## 2. Action history (`/spec/history/`)

An append-only log: **what happened, why, who or what requested it, and which
specs/issues/decisions/code areas were affected.** 3-6 lines each; detail lives
in the linked spec/ADR/PR.

**One entry per notable event** - a ratified decision (ADR `Accepted`, intent
approved), a scope change to an approved intent, a repo-level event (bootstrap,
adoption, plugin sync, solo-trunk graduation), a PO source document absorbed, or
a production incident and its follow-up. **Not** one per merged change and not
one per commit: an ordinary change's record is the commit plus the reviewed PR,
which already carry what/when/who and the tracker ref. The log's value is that
everything in it is worth reading; routine entries dilute that and cost
maintenance for no information.

**One file per entry**, named for the moment it merged:

```text
spec/history/YYYY-MM-DD-HHMM-<slug>.md
```

```markdown
# 2026-06-10 14:32 - ADR 0004 accepted: Postgres for vendor search

- **Why:** vendor search outgrew the in-memory index; reversing this once reports depend on it would mean redoing them
- **Requested by:** @pat-po
- **Refs:** PROJ-214, spec/decisions/0004-postgres-for-vendor-search.md, PR #87
- **Areas:** apps/web, packages/core
```

**Why a directory, not one file.** A single shared log put every PR's entry at
the same insertion point - the top of the file - so every pair of concurrent
changes conflicted there, and no date or time granularity helps: the collision is
positional, not content-based. Git's `union` merge driver looks like the fix and
is worse than the conflict: being *line*-based, when two entries share a trailing
line (`- **Areas:** apps/web` is the common case) it splices the blocks together
and **silently drops a field** in a merge that shows no markers and gets no
review. One file per entry means two PRs write different paths, so there is
nothing to resolve. Read the timeline newest-first with `ls -r spec/history`.

Entries are **immutable**: never rewrite, re-date, or delete one. A correction is
a new entry carrying `- **Corrects:** <filename>`. A repo bootstrapped before the
directory existed keeps its earlier entries in a frozen `spec/HISTORY.md` archive.

The log serves: **auditability** (when/why/who for a notable event - an ordinary
change's audit record is its commit and reviewed PR), **onboarding**
(read the last quarter in five minutes), **review evidence** (the entry rides in
the reviewed PR), **decision archaeology** (why is it like this?), and **drift
detection over time** (`/steer:audit spec` and `/steer:audit` use it as a
timeline).

---

## 3. Learnings (`/spec/learnings/`) - enforcement first, notes last

The commonest durable debugging fact - "X fails because Y; symptom Z misleads" -
has no other home in the spine, and left alone it ends up in a commit message or
lost. A learning file catches it, but only after every stronger home was ruled
out: a note is read when someone thinks to look, while a test or a hook fires on
its own.

**Trigger.** A unit of work produced reasoning that is non-obvious **and** absent
from the final code, tests and docs - a misleading symptom, a cause found only by
elimination, an environment quirk. A routine fix writes nothing; **skipping is the
normal, successful outcome.**

**The enforcement ladder.** Route the lesson to the first rung that can carry it:

1. **A regression test** that fails when the lesson is forgotten.
2. **A lint rule or a hook** that rejects the mistake mechanically.
3. **A `contract.md` rule** when the lesson is a behavior the code must keep.
4. **A product `CLAUDE.md` pattern or anti-pattern** ("Patterns we follow" /
   "Things to avoid") when it is a team habit.
5. **A defect in steer itself** -> `/steer:report` (rule `00-router`), never a
   local note.
6. **Only then a learning file**, `spec/learnings/<slug>.md`, from the bundled
   template `templates/spec/learning.md`.

**Shape.** One file per learning, kebab-case slug, no date in the filename (it
lives in the frontmatter). Small frontmatter - `area`, `symptoms` (1-5),
`root_cause`, `applies_when`, `retire_when`, `refs`, `date` - then a short body:
what happened, why, what to do. The directory is created on first use; bootstrap
and adoption never pre-seed it, and an existing repo needs no migration.

**Update beats add.** Before writing, grep the existing frontmatter (`area:`,
`symptoms:`, `applies_when:`) for the same problem; extend the match rather than
writing a second file.

**Readers.** `/steer:work` planning and the `--reviewed` plan reviewer grep the
same three keys for terms from the issue and the touched paths, then read only
the matching files. No corpus, no cost.

**Upkeep.** `/steer:audit code` flags learnings whose cited paths no longer exist
or whose `retire_when` holds, and proposes retiring them or promoting them up the
ladder. A learning that keeps recurring is a test or a lint rule nobody wrote yet.

**Where it lives.** Per repo, like ADRs: a polyrepo member keeps its own (the
lesson is bound to that code). On an OpenSpec repo, `openspec/steer/learnings/`
(rule `33-spec-workflow-openspec`).

---

## 4. App knowledge documentation (`/spec/app/`)

Documentation about *using and operating* the product - distinct from specs
(what to build) and contracts (how it must behave internally). Everything
outside `runbooks/` is **published as the product's in-app help**, read by POs
and end users with no repo access, so the guide is one file per page from
bootstrap, each from its bundled template in `templates/spec/`:

| Page | Template | Holds |
|---|---|---|
| `spec/app/README.md` | `app-docs.md` | The help home: what a user sees first, where things live, a link to every page |
| `spec/app/workflows/<slug>.md` | `app-workflow.md` | One major workflow as steps from the user's side - created with the first one |
| `spec/app/roles.md` | `app-roles.md` | Who can do what, plain language |
| `spec/app/configuration.md` | `app-configuration.md` | What a user or admin can change and what it affects - concepts, not env vars |
| `spec/app/limitations.md` | `app-limitations.md` | Deliberate non-goals and current gaps |
| `spec/app/troubleshooting.md` | `app-troubleshooting.md` | Symptom -> cause -> what to do |
| `spec/app/release-notes.md` | `app-release-notes.md` | What changed for the user, newest first |
| `spec/app/assets/` | - | Screenshots the pages embed |
| `spec/app/runbooks/` | `app-runbooks-readme.md`, `runbook.md` | **Dev-facing, never published** - see below |

- **Stable names.** Kebab-case, and a rename needs a redirect: app screens
  deep-link to pages and their anchors. Delete a page that does not apply, and
  the links to it, rather than publishing boilerplate.
- **Readers' text only.** Each page opens with frontmatter (`title`,
  `description`); authoring guidance is an HTML comment or lives here, never
  visible prose. Plain `.md` - no MDX or components - so a page reads the same
  on GitHub and in the help.
- **No links out of the published tree** - not to `spec/glossary.md`, the root
  `README.md` or `runbooks/`. Use the glossary's terms in context; the
  glossary itself carries code identifiers and stays out of the help.
- **No internal ids** - ADR ids, `Q-NNN`, tracker refs, `spec/` paths (section
  2, "The end-user surface carries no internal ids").
- **Runbooks** (only once deployed): `runbooks/README.md` is the index of
  every runbook, wherever it lives, plus the **Environments** table
  (non-secret pointers only); one operation per file in
  `runbooks/<slug>.md`. A runbook kept beside its code (an `infra/README.md`
  section) stays there and is linked from the index. A runbook is living
  documentation, never `/spec/reference/` material, which is one-off source
  input.

**Publishing the help.** The scaffold's `zensical.toml` builds every page
outside `runbooks/` as static HTML - `mise run docs:build` (strict: a broken
link or a `nav` entry for a deleted page fails it), `mise run docs:serve` to
preview. Page order is the config's `nav`, so adding, renaming or deleting a
page changes it in the same PR. An app's image serves the build at `/help`
behind the app's own access check (`templates/docker/README.md` -> In-app
help).

The scaffold's `ci:spec` stage (`scripts/ci-spec.sh`) holds the published
pages to the last two bullets: an internal id or a link out of the published
tree fails it, and a page still carrying a template `<!-- steer:placeholder -->`
line draws a notice.

**Update trigger:** any PR that changes user-visible behavior, roles,
configuration, or operations updates the affected page in the same PR - a
stale app guide is a drift-gate flag ("app docs invalidated"). When behavior
is about to change, check `/spec/app/` *before* merge, not after a user trips
on it.

---

## 5. Issue tracker integration (client-agnostic)

Every client brings their own tracker. The model: **the spec spine is the
in-repo source of truth; the tracker is the scheduling/ownership system; refs
connect the two.** Only one file knows which tracker is in use:

- **`/spec/tracker.md`** declares the system, project key, reference format,
  and URL pattern (bundled template `templates/spec/tracker.md`). Everything
  else stays tracker-agnostic by writing refs in that declared format.

| Tracker | Ref format | PR linking |
|---|---|---|
| GitHub Issues | `#123` | `Closes #123` auto-closes |
| Jira | `PROJ-123` | Smart-commit / branch-name integration if configured |
| Linear | `ENG-123` | `Fixes ENG-123` auto-links |
| Azure DevOps | `AB#123` | `AB#123` auto-links |
| Other / none yet | declare in `tracker.md` | plain link in the PR body |

**Where refs live:**

- Feature `intent.md` header: `> Tracker: PROJ-123` (or `none yet`).
- PR description: under "Related issue", using the tracker's own
  closing/linking syntax where it has one.
- `/spec/history/`: in each entry's `Refs:` line.
- ADR header: `> Tracker:` names the issue where the decision was worked out
  (or `none`); accepting the ADR closes it, and superseding it proposes a
  close or a keep-with-comment for each of its open issues (`/steer:spec adr`).

**Preserving issue context:** when work starts from a tracker item, copy its
acceptance criteria and constraints into the feature's `intent.md` (don't
leave them tracker-only - the repo must stand alone for review and audit);
keep the ref as the pointer back. When tracker state and spec diverge, that's
exactly what `/steer:audit spec` audits.

**Questions not yet tracked externally** live in `## Open questions`. Promote
one to a tracker item when it needs scheduling, an external owner, or client
visibility - then set that question's `tracker:` field to the ref. The
`### Q-NNN` block **stays**: it already reads standalone, the issue carries the
same id via `<!-- steer:question-id=Q-NNN -->`, and that spec-`tracker:` <->
issue-`question-id` pair is the bidirectional link - deleting the block strands
the issue and fails `/steer:spec validate`, which flags a promoted question with
no `tracker:` ref back.

---

## 6. Drift gates - what must be surfaced before merge

Drift is any meaningful mismatch along intent <-> spec <-> contract <-> tracker <->
app docs <-> action history <-> tests <-> delivered behavior. The standing rule
(spec-framework Rule 5): **resolve drift via explicit human review, never
silently** - fix the code, fix the artifact, or record the accepted
divergence. Rule `50-done` (Drift gates) lists the nine review-sensitive
classes; the scaffold's PR template carries them as a checklist so the flag is
part of the review record.

Mechanics:

- Flag **when noticed, not at wrap-up** - note it in the PR description draft
  immediately (or tell the dev if no PR exists yet).
- A checked flag **blocks merge** until the reviewer explicitly resolves it.
  "Resolved" is visible: a code change, an artifact update in the same PR, or
  a written accepted-divergence note (open question or `spec-drift` issue).
- Claude **may not waive its own flag** - only the human reviewer resolves it.
- Sweeps for drift that slipped past per-PR gates: `/steer:audit spec` (as-built spec
  vs tracker spec), `/steer:audit` (code vs standards), `/steer:spec questions` (open
  questions rotting).

### The advisory `spec-drift` CI check

The bundled CI scaffold's `advisory` job carries a machine backstop for the *undocumented behavior
change* class - pure shell and git, no stack and no Python, so it runs anywhere:

- It **warns, never blocks.** The warning is a prompt to update the spec or to
  confirm "no behavior change" via the PR template; it does not replace the
  human-resolved flag, and it cannot resolve one.
- It fires when a change touches application behavior (`apps/`, `packages/`,
  `src/`, ...) without a matching spec update in the same change.
- **What clears it:** the owning feature's `contract.md` or `intent.md` - the
  routine path for a behavior change. A dated `spec/history/` entry also clears
  the filter, and a repo mid-migration still clears it with `spec/HISTORY.md`,
  but neither is the routine path: an ordinary merged change writes no history
  entry at all (section 2). The directory's `README.md` format doc does **not** clear it -
  the filter matches date-named entries only.
- It runs **on PRs and on push to `main`**, which makes it the *only* spec-drift
  signal in solo-trunk mode, where there is no PR to carry a flag.

---

## 7. SOC 2 / ISO 27001-aligned delivery

The workflow is **aligned with** SOC 2 and ISO 27001 delivery expectations -
say "aligned", never "compliant": no plugin, workflow, or generated artifact
makes a product compliant. Certification scope, control ownership, compliance
accountability, and production-readiness approval are human responsibilities;
Claude assists with the work and keeps the evidence trail intact.

What the workflow contributes, mapped to what auditors typically ask for:

| Expectation | Where it lives here |
|---|---|
| Traceability of changes | intent -> contract -> tracker ref -> reviewed PR (each change's own record) |
| Review evidence | dev-approved PRs as the production gate; drift flags + DoD in the PR record |
| Change history | ADRs (decisions), action history (what/why/who), git history (code) |
| Access-conscious workflow | branch protection, least-scope tokens, no direct-to-`main`, PO/dev role split |
| Secure defaults | secrets rules (never committed; injected at deploy time from the declared secret store), high-risk gates, validated boundaries |
| Documented operations | runbooks indexed from `/spec/app/`, `.env.example`, CI/deploy under version control |
| Auditable decisions | ADR status lifecycle (Proposed/Accepted/Superseded), append-only history |
| Human accountability | PO approves intent; dev approves the PR; humans own production readiness |

---

## 8. Worked examples

### A PO's day (plain language in, artifacts out)

> **PO:** "Clients keep asking for a way to download their vendor list -
> finance wants it monthly as a spreadsheet. Oh, and only admins should be
> able to do it."

Claude, in parallel with any prototyping: drafts
`spec/features/export-csv/intent.md` (what/why, acceptance criteria: admin-
only, CSV columns...), adds `> Tracker: none yet`, asks one clarifying question
("every vendor field, or a fixed set?") and records it under `## Open
questions`, updates the app guide's Roles table proposal (admins gain
"Export"), and - once built and merged - writes a release-notes line ("Admins can
now download the vendor list as CSV"). No history entry: shipping an approved
feature is an ordinary merged change, and the commit plus the reviewed PR are its
record. (The *approval* of the intent, earlier, was the notable event.) The PO
read and approved exactly one artifact: the intent. Everything stayed in plain
language.

### A dev's day (precision in, gates out)

> **Dev:** "The export query is N+1 and I'm moving it into
> `packages/core/reports`; while I'm there I'll stream the CSV instead of
> buffering."

Claude: updates `contract.md` (API surface unchanged; behavior rule added for
streaming + max-size error state), notes the move in Implementation pointers,
checks the PR's drift-gate flags - "Contract drift" (contract updated to
match) and nothing else - writes no history entry (a perf refactor is an ordinary
merged change), and reminds that the app guide is unaffected (no user-visible
change). Tests ride in the same PR per the testing rules. The reviewer sees
the flag, the contract diff, and the regression test together.

### Where each runs

Both flows work in Claude Code and Cowork; the PO typically enters through
**`/steer:build`**, the dev through the normal spec workflow
(`/steer:spec`, `/steer:spec adr`) - the artifacts and gates are identical.
