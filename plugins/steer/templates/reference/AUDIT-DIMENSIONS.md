# Audit dimensions - the standards catalogue behind `/steer:audit code`

The standards dimensions `/steer:audit` `code` mode sweeps, anchored to the
baseline (`rules/85-practices.md`, Definition of Done, the high-risk rule) and
the productionization brief - **not** a generic checklist. Skip any dimension
that doesn't apply to the repo (e.g. design on a backend-only service) and say
so in the report.

1. **Spec conformance & coverage** *(needs `/spec`)* - user-facing features with
   no `intent.md`/`contract.md`; `contract.md` sections stale vs the real code;
   hard-to-reverse choices baked into the code with no ADR under
   `/spec/decisions/`. And the decision log's own health: a `Proposed` ADR the
   default branch already implements or cites (work is built on a decision
   nobody ratified - its Deciders accept it after the fact or reject it); a
   merged ADR whose Decision changed after its `> Ratified at:` date (`git log`
   on the file - it should have been superseded); an ADR that records no chosen
   option; two files sharing a number, or a cited ADR number with no file.
2. **Architecture & boundaries** - fat route handlers; domain logic living in UI
   components or handlers instead of shared testable modules; server-first
   violations (secrets/DB access leaking client-side); broken package boundaries.
3. **Data layer** - raw or string-interpolated SQL instead of a parameterized
   query layer; schema changed outside committed, reviewed migrations.
4. **Input validation & config** - external inputs (requests, external API
   responses, env vars) used without boundary validation; scattered raw env reads
   instead of one validated config module.
5. **Error handling & escape hatches** - swallowed errors / empty `catch`;
   unexpected errors not reported with context (Sentry gaps); escape hatches
   without a why-comment (`any`, `@ts-ignore`/`@ts-expect-error`, wholesale
   lint-rule disabling).
6. **Testing** - untested domain logic; a fix for a defect on the default
   branch with no regression test; high-risk areas without coverage. The other
   way too, by the densest files rather than every case: tests that mock a
   module of the same repo only to assert it was called, a rule proven at
   several levels, a test file for a pass-through layer that proves more than
   its denied-access path - propose removal (`/steer:reference conventions` ->
   What earns a test). And a **global coverage floor** - a percentage the whole
   repo or a whole package must reach (`thresholds` in a Vitest config,
   `coverageThreshold`, `fail_under`, `--cov-fail-under`): coverage is a report
   gated on changed lines only, so propose removing it, or a why-comment above
   the threshold that keeps it (the product `CLAUDE.md` where the file takes
   no comments). A floor with that reason, or one an existing ADR records, is
   reported as kept, not as a finding.
7. **Toolchain & dependency health** - outdated dependencies; missing or drifted
   lockfiles (`mise.lock`, `pnpm-lock.yaml`, `uv.lock`, `.terraform.lock.hcl`);
   unpinned toolchain versions. On a GitHub-tracked repo, also note if `main`
   lacks branch protection (the real PR gate) - route to `/steer:setup protect` to
   verify/apply against `policy/branch-protection.yml`; do not query or change
   settings here (audit is read-only code-health). A `policy/*.yml` value
   weaker than the plugin's seeded one with no `# steer:allow-weaker` note above
   it is a finding, and so is a note whose `revisit when` condition now holds
   (`/steer:reference conventions` -> Policy deviations); a noted value whose
   condition still stands, or one an earlier ADR records, is reported as kept. **Exception:** if `CLAUDE.md`
   carries `<!-- steer:delivery-mode=solo-trunk -->`, an unprotected `main` is
   intentional - *not* drift. But check whether the repo has **outgrown**
   solo-trunk: a second collaborator (`gh api repos/{owner}/{repo}/collaborators
   --jq 'length'` > 1), a `prod`/`production` branch, or a deploy target (a deploy
   workflow / `infra/` tree). If any holds, **escalate** from "recommend later" to
   "graduation conditions met - run `/steer:setup protect apply` now to raise the PR
   wall"; if none, report solo-trunk as expected and note graduation is optional
   until the MVP works. **A recorded graduation waiver**
   (`<!-- steer:graduation=waived -->` in `CLAUDE.md`, written by
   `/steer:setup protect waive`) answers the *local* signals: report them as expected
   and do not escalate on them. The second-collaborator check still applies -
   a count > 1 voids the waiver, and that is the finding to escalate. (The
   SessionStart `check-graduation.sh` hook nudges on the local signals and is
   silent when waived; this is the networked, on-demand confirmation.)
8. **Design consistency** *(UI repos only)* - `DESIGN.md` drift vs the code;
   styling that recurs in **3+ places** but isn't promoted to a token/component
   (the `DESIGN.md` 3+ rule).
9. **DX & docs** - README quickstart that no longer matches reality;
   `ARCHITECTURE.md` stale vs the code - stack table diverged from
   `package.json` / `mise.toml`, or the map naming a path that does not exist or
   missing a top-level, `apps/*` or `packages/*` directory (that half is
   `scripts/architecture-map.sh`'s output, not a judgment call);
   `spec/design/architecture-diagram.md` stale vs its sources, by name - an
   `apps/*` directory or `compose.yaml` service absent from the containers view,
   an environment in `policy/delivery.yml` absent from Deployment, a table or
   model in the schema with no entity in Data model, an outbound SDK or API
   client in the dependencies with no external party in Data flow; the file or
   one of its four section headings absent; a required section still holding
   the template's example blocks, or an `N/A - <reason>` that no longer holds (`/steer:reference architecture-diagrams`);
   `mise.toml` missing the
   entry points a contributor needs **for its profile** - the core scaffold's are
   `dev:setup` (idempotent env bootstrap) plus the `docker:*` / `db:*` pairs, an
   **infra** repo's are `infra:fmt`/`validate`/`plan`, and a **workspace** repo holds
   no code so its tasks are all `ws:`-prefixed with no `dev:setup` at all. Check
   against the profile, not the core list. Do **not** flag a missing `test` or `lint`
   task: per the Stack rule those live in `package.json` (Node) or the Python
   toolchain, and a `mise` task only ever delegates to them. **Runbooks**, once
   the repo has a deploy target (a deploy workflow or a live `infra/` tree):
   the runbook index (`spec/app/runbooks/README.md`) missing or still a
   template placeholder; an index link
   to a file that does not exist; a runbook-shaped doc (release, rollback,
   restore, rotation steps) the index does not list - wherever it sits. One
   filed under `/spec/reference/` is a finding even when indexed: propose
   moving it to `spec/app/runbooks/` and updating the paths that cite it.
   **App guide**: a page `ci:spec` would fail (an internal id, a link out of
   the published tree) or one still carrying template placeholder text; a
   guide still in the single-file layout, which `/steer:setup sync` splits
   (`/steer:reference traceability` section 4).
10. **Comment noise** - comments that restate the code or narrate steps; banner
    and divider comments; commented-out code; task or history narration; doc
    comments on internals; rationale essays inline in `mise.toml`, `compose.yaml`,
    Dockerfiles or CI instead of the reference prose / `ARCHITECTURE.md`. Cite
    the densest files (comment lines above a third of the file; the write-time
    hook advises from a fifth and never blocks), not every line; the fix is
    `/simplify`-class cleanup, so route it there rather than listing lines. A
    file carrying `steer:allow-comments <reason>` has already been triaged -
    report it only if the recorded reason no longer holds.
11. **Learning upkeep** *(needs `spec/learnings/`)* - a learning whose cited
    paths (`area:`, paths in the body) no longer exist, or whose `retire_when`
    condition now holds (the dependency was upgraded, the module was removed).
    Propose **retire** (delete it) or **promote** (move it to a stronger rung -
    a regression test, a lint rule or hook, a `contract.md` rule, a product
    `CLAUDE.md` pattern; ladder in `/steer:reference traceability`), never
    edit it here. A learning several PRs keep tripping over is a promote
    finding. No directory, nothing to report - say so rather than skipping
    silently.

**Out of scope of every dimension** - correctness bugs, security
vulnerabilities, and mechanical cleanup are delegated, never re-run by the
audit; the operative routing lives in `/steer:audit`'s Boundaries note
(`/code-review`, `/security-review`, `/simplify`).
