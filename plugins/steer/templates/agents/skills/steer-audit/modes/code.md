# `/steer-audit code` - health against the standards (leverage-ranked)

Read this file when running `code` mode (the default, bare `/steer-audit`) or
the `code` half of `all`. The read-only contract, polyrepo scope note, and
coupling rules stay in `SKILL.md` - they apply to both modes and are not
repeated here.

**Boundaries.** `code` mode is multi-dimension and leverage-ranked, whole-repo
unless the caller passed `--since <ref>` (SKILL.md, "Optional diff scope") -
it never re-runs the focused skills: correctness bugs defer to `/code-review`,
security to `/security-review`, mechanical cleanup to `/simplify` (name the
skill; don't run it here). A cluttered repo root is handed to `/steer-work tidy`, not
reported stray-by-stray. **If there is no `/spec` spine yet,** the spec-coverage
dimension can't run - note that, redirect to `/steer-setup adopt` for the spec
(never in advisory mode - `SKILL.md`), and run the code-health dimensions (2-10)
without it; dimension 11 has nothing to read either.

## When to run

- Periodically (e.g. before a release, end of a milestone) as a standards pass.
- When a repo has accreted many small PRs and you want the highest-leverage
  cleanup backlog, ranked rather than ad-hoc.
- When a dev asks "where's the tech debt / what should we fix first?"

## Audit dimensions

Eleven standards dimensions, anchored to the baseline (`rules/85-practices.md`,
Definition of Done, the high-risk rule) - **not** a generic checklist:
**1** spec conformance & coverage *(needs `/spec`)*, **2** architecture &
boundaries, **3** data layer, **4** input validation & config, **5** error
handling & escape hatches, **6** testing, **7** toolchain & dependency health
(incl. the branch-protection / solo-trunk graduation check), **8** design
consistency *(UI repos only)*, **9** DX & docs, **10** comment noise (the
Code comments rule), **11** learning upkeep *(needs `spec/learnings/`)*.
Skip any dimension that doesn't apply to the repo and say so. The full catalogue - what each dimension looks for -
is [`AUDIT-DIMENSIONS.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/AUDIT-DIMENSIONS.md);
load it before fanning out reviewers.

## Phase 0 - Recon

**Resolve the scope first.** Without `--since`, it is the whole tree. With
`--since <ref>`, run `git diff --name-only <ref>...HEAD`, add each changed file's
counterparty surfaces, and carry that list forward - every reviewer gets it
explicitly in Phase 1, and Phase 2 drops any finding that cites a path outside
it. State the scope in the report header, so nobody reads a bounded sweep as a
clean bill of health.

Detect the stack from the repo itself (`package.json` / `pyproject.toml`,
frameworks, database, auth) - don't trust training-data memory. Map the apps,
entry points, and user-facing features. Check whether a `/spec` spine exists; if
not, note it and mark dimension 1 as **not run - redirect to `/steer-setup adopt`** (advisory
mode: **not run**, no redirect).
Decide which dimensions apply.

## Phase 1 - Audit

Run one reviewer per applicable dimension. Each finding must carry
**`path:line` evidence** - the file and line that demonstrate it - plus a
one-line statement of which standard it misses. No evidence, no finding.

**Dimension 9's map check is a script.** Run
`sh "${STEER_PLUGIN_ROOT}/scripts/architecture-map.sh" HEAD` and hand its lines
to whoever reviews dimension 9 (`steer-reviewer` has no Bash). Each `missing
<path>` is a finding citing the `ARCHITECTURE.md` line that names the path; each
`unmapped <dir>` cites the file's map table. No output: none, or no
`ARCHITECTURE.md`. A finding on a path the repo generates at build time is
dropped in Phase 2. No helper on disk: say the map check did not run and review
the map by reading. The stack table stays the reviewer's judgment.

**Under a scope, hand each reviewer the file list explicitly** rather than naming
the ref and trusting it to derive the same set. A reviewer that reads the whole
tree while believing it is scoped produces exactly the findings the scope was
meant to exclude.

**Fan out on large repos.** When the repo is large - roughly **5+ applicable
dimensions over more than ~200 source files**, or any sweep where reading every
dimension inline would crowd this context - delegate **each applicable dimension
to the `steer-reviewer` subagent** (one per dimension, explicitly, in parallel)
and gather their summaries. `steer-reviewer` is read-only by construction
(`Read`/`Grep`/`Glob` only), so the fan-out cannot edit code or spec. Below that
size, review the dimensions inline here - the coordination overhead isn't worth
it. Either way, the next phase vets everything the reviewers return.

## Phase 2 - Vet

Re-read the cited code for **every** candidate finding and drop:

- false positives (the cited line doesn't actually do what the finding claims),
- anything already conformant (the pattern is intentional and has a why-comment,
  or the standard doesn't apply here),
- duplicates across dimensions (collapse to one),
- under `--since`, anything citing a path outside the scope - set those aside as
  **pre-existing** and report only their count.

Subagents over-report - this stage is what makes the report trustworthy. A
finding that survives vetting states the standard missed, the evidence, and why
it's real.

## Phase 3 - Rank by leverage

Score each surviving finding by **leverage = impact / effort x confidence**:

- **impact** - how much it reduces risk or future cost (a raw-SQL injection
  surface outranks a missing `mise` task).
- **effort** - rough size of the fix (one-line vs. a refactor).
- **confidence** - how sure the finding is real after vetting.

Order the report by leverage so the dev sees the highest-return work first.
Convey severity in its own marker (e.g. a `[blocker]`/`[high]` tag), independent
of dimension.

## Output - report + route only

1. **Ranked audit report.** Print it: a summary table (dimension -> count ->
   top finding), then a leverage-ordered findings list (finding + `path:line`
   evidence + standard missed + impact/effort/confidence + proposed routing).
   Head it with the scope - whole-repo, or `--since <ref>` and the file count -
   and note any dimension that was **skipped** (not applicable) or **not run** (no
   `/spec`, or its reviewer returned no report after one retry) so silence
   never reads as "clean." Under a scope, close with the
   one-line pre-existing count. Offer to also write it to
   `/spec/AUDIT-REPORT.md` **only if the dev wants it tracked** - it's a
   point-in-time artifact, not part of the durable spine. Write it to the working
   tree only, and say plainly that committing it is the dev's next step.

   **Optionally publish it as a shareable dashboard** - where the `Artifact` tool
   is available, **offer** a **Dashboard** Artifact of the findings: dimension
   tiles and a leverage-ranked findings table over one fixed dataset of this
   run's vetted findings, so every tile and row encodes a finding this run
   actually vetted, never an inflated count or a severity beyond the audit's
   evidence. On request add a **triage Doc** beside it: a visible
   `Audited commit: <audited-sha>` line, then one `## <finding-key> - <title>`
   section per finding with its one-line summary, a `- [ ] File as an issue`
   task and an empty `**Note:**` line. The dev ticks and annotates in place and
   hands its link to the one ingest route, **`/steer-work issues publish-audit
   <doc-link>`**. Without the Docs connector the triage is the HTML tier's
   fillable page, whose export carries the same keys beneath one
   `<!-- steer:audit-triage sha=<audited-sha> -->` marker. Any local file
   (the dataset JSON, an HTML page such as `steer-audit-code-<short-sha>.html`)
   is written post-confirmation, per the read-only note in `SKILL.md`, to the
   temp dir; all rendering mechanics live in `/steer-reference artifacts`.
2. **Route each finding** to where it belongs in the workflow:
   - **Code-health findings** -> a **two-level** issue set, filed via
     **`/steer-work issues publish-audit`** (which routes through `/steer-tracker-sync`):
     one **audit-run** parent (scope, plugin version, audited SHA, dimensions
     run/skipped, summary, report path) plus selected **finding** children -
     selected in-session or via the filled triage Doc or export - each
     carrying a **stable `finding-key`** so re-runs *reconcile* (update/close)
     rather than pile up duplicates (see Reconciliation below).
     Bodies: `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/github/issue-bodies/audit-run.md`
     (parent run issue) and `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/github/issue-bodies/finding.md` (child findings).
     Scope children to genuine, high-leverage findings - don't file one per nit.
   - **Hard-to-reverse architectural calls** -> propose an ADR via `/steer-spec adr`.
     A cheaper one - a duplicated rule, a missing shared module, a pattern to
     standardize - is a code-health finding like any other, never an ADR.
   - **Decision-log findings** (dimension 1) -> the ADR's Deciders: a `Proposed`
     ADR already built on is ratified or rejected through `/steer-spec adr
     accept <n>`. An edited, optionless or misnumbered record is reported, never
     rewritten here.
   - **Spec coverage & conformance gaps** -> a proposed `## Open questions` entry
     in the owning feature's `intent.md` (or `vision.md` if cross-cutting),
     drivable to answers by `/steer-spec questions`.
   - **Correctness / security / mechanical cleanup** -> defer per the Boundaries
     note. To turn an unresolved `/code-review` or
     `/security-review` finding into a tracked issue, route it through
     **`/steer-work issues publish-findings --source code-review|security-review`**
     (`kind=finding` + the matching `source:*`; security findings redact secrets
     / exploit detail and default to human review before public disclosure).
3. **Make no code or spec edits, and don't commit.** This mode stops at the
   report, the proposed routing, and (with a yes) the optional `AUDIT-REPORT.md`.
   It opens **no issues itself** - filing is `/steer-work issues publish-audit`, its own
   step. Fixing anything is a separate, approved step on its own branch + PR.
4. **Recommend the next action.** End with a `## Recommended next actions -
   /steer-audit code` block per
   `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md` (categories,
   precedence, output format, read-only rule - auditing is repo-wide *by
   purpose*). **Assert no severity beyond the audit's evidence**: route *potential*
   concerns to the specialist that confirms them; only a *confirmed* exposure is a
   stop.

   Every row carries its **category**, because that is what makes the pick
   derivable rather than a matter of taste - the categories map onto the shared
   safety precedence in NEXT-ACTIONS.md section 2, and the highest level present wins.

   | Audit observation | Category | Action |
   |---|---|---|
   | Confirmed exposed secret found during inspection | Blocking now | Stop & rotate the value; then `/security-review` |
   | **Confirmed** defect with a written rule to build against - a contract, an acceptance criterion, a standard - and a bounded fix | Blocking now | Fix it - `/steer-work` (it find-or-creates the issue) |
   | Potential security concern needing validation | Human decision required | Run `/security-review` |
   | Potential correctness defect needing diff analysis | Human decision required | Run `/code-review` |
   | Hard-to-reverse architectural call | Human decision required | Propose an ADR via `/steer-spec adr` |
   | `Proposed` ADR the default branch already implements or cites | Human decision required | Its Deciders ratify or reject it - `/steer-spec adr accept <n>` |
   | Spec coverage / conformance gap | Required before next production release | `/steer-spec questions` |
   | Suspected spec-vs-build drift | Required before next production release | Run `/steer-audit spec` |
   | `main` unprotected / branch-protection drift (GitHub) - unless `CLAUDE.md` declares solo trunk mode, where it is intentional until graduation (and settled for good by a recorded graduation waiver, unless a second collaborator has joined) | Recommended | `/steer-setup protect` |
   | Vetted code-health findings ready for tracking | Recommended | `/steer-work issues publish-audit` |
   | Mechanical cleanup only | Recommended | `/simplify` |
   | Nothing actionable | Complete | `No action is currently required.` |

   Choose one `Current recommended action` by precedence; the block recommends
   and never edits.

   **Filing the backlog is never the current action while a confirmed blocker is
   open.** `publish-audit` is `Recommended` - it *tracks* findings, it does not
   resolve one - so a confirmed money, correctness, or security defect outranks
   it every time, and `publish-audit` then covers the **remainder**.

## Reconciliation across runs - audits are reconciling, not additive

Re-running the audit **updates the existing issue set**, never piles up
duplicates: each finding carries a stable **`finding-key`** (the conceptual
defect, never line-based) plus a separately-tracked **`evidence`** fingerprint,
so same-key findings refresh in place, vanished findings close (auto-close only
when deterministic; judgment calls need a human yes), false positives stay
closed, and each run's `audit-run` parent is immutable history. The canonical
full lifecycle - both identities, the per-finding transition rules, `audit-id`
immutability - lives in
[`ISSUE-WORKFLOW.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/ISSUE-WORKFLOW.md) -> "Audit &
drift"; `/steer-work issues publish-audit` implements it (markers: `ISSUE-SCHEMA.md`).
