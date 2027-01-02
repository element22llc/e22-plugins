# Capability prerequisite map

Standing invariants: which bundled files a managed repo needs to use a given
**steer** capability, how to tell each is *present-and-wired* (not merely
present), how to repair a gap, and when the requirement does - and doesn't -
apply.

`/steer:sync` walks this on **every** sync (independent of `FROM`/`TARGET`),
after structural migrations + additive reconciliation and **before** re-stamping
`/spec/.version`. It is a **third axis**, distinct from the other two:

| Mechanism | Owns | Re-evaluated |
|---|---|---|
| [MIGRATIONS.md](MIGRATIONS.md) | non-additive transforms of artifacts that *exist* (rename/move/delete, default change, in-file token rewrite, whole-file or whole-section re-take) | once, version-keyed |
| Template reconciliation ([SPEC-FRAMEWORK.md](SPEC-FRAMEWORK.md)) | additive splices *within files that exist* (`##` sections, `- [ ]` items, rows) | every sync |
| **CAPABILITIES.md** (this file) | **whole-file presence + wiring** of capability-critical scaffold | every sync |

The gap this closes: additive reconciliation never *creates* a missing file, and
the ledger only transforms files that already exist. So a repo adopted before a
capability shipped (or that lost a wiring file) silently lacks it, and sync would
otherwise report "current." This file is what makes sync repair that.

Detection is deterministic via
[`scripts/scan-capabilities.sh`](../../scripts/scan-capabilities.sh), which emits
`present-wired | absent | mis-wired | disabled | n/a` per capability plus two
informational fingerprints, `stack` (`node | python | polyglot | none`) and
`profile` (`app | infra | service | library | cli | workspace`, from the `CLAUDE.md`
`## Profile` marker). **Keep the capability set in that script in lockstep with
the entries below** (the hook test suite asserts every id the script emits is
documented here, exempting the `stack`/`profile` fingerprints). This doc owns the
repair semantics + conditionality the script can't decide. A repair that writes
under `.github/workflows/` locks it in the same change, and names the repo's
default branch in its `push:` trigger (scaffold `MANIFEST.md` -> "Lock every
workflow you install or change" and "Name the default branch").

**Profile and capability conditionality.** Capabilities are conditioned on the
`stack` fingerprint, not on `profile` - and `stack=none` already does the right
thing for an `infra` repo (no `package.json`/`pyproject.toml`), dropping
`node-tooling` to `n/a`. `worktree-port-isolation` stays applicable on an `infra`
repo because `compose.yaml` ships in the **core** scaffold (every profile) - it
falls to `n/a` only if that `compose.yaml` is also deleted *and* the stack is
`none`. The `profile` emit is for reporting only (`/steer:sync`, `/steer:report`);
do **not** add a second, profile-keyed conditioning axis for a decision `stack`
(plus the compose trait) already makes. `toolchain-pin`
is profile-agnostic - it checks the repo-root `mise.toml`, which every profile
installs (the `infra` profile's is the tofu/terragrunt/ansible flavor).

## Discipline

- **Read-then-propose, never clobber.** Diff before touching any file that
  exists; reconcile into it rather than replacing it; preserve every filled-in
  value. The lone exception is a `verbatim` file (see below).
- **Create only when the conditional predicate applies.** Absence of a
  conditional file in a repo whose stack/tracker doesn't match is `n/a`, **not**
  `missing` - never re-add it.
- **`disabled` is respected, never repaired.** A `"steer@e22-plugins": false` (or
  an equivalent deliberate opt-off) means the team turned the capability off;
  report it and move on. There is no opt-out file - a deliberately-dropped
  *always* capability re-appears as a proposal each sync and the dev declines it.
- **`verbatim` files are re-copied, not merged.** The version-pin scripts are
  contractually byte-identical to the plugin source - there is no room for
  product adaptation, so a drifted copy is *replaced*. **Show the diff first** and
  warn that local edits will be lost (move product-specific pins to
  `policy/versions.yml` instead); never silently overwrite.
- **Some repairs need a human/external step sync can't do** (adding the
  `ANTHROPIC_API_KEY` secret; applying branch protection server-side). Create what can be created,
  report the rest as `wired-pending-secret` / a follow-up, and never claim the
  capability is fully repaired. Surface the follow-up in the
  `## Recommended next actions` block ([NEXT-ACTIONS.md](NEXT-ACTIONS.md)).
- Resolve plugin version + paths from `${CLAUDE_PLUGIN_ROOT}`, never from memory.

Each entry carries five fields. The detector mechanically checks **Files**,
**Wired-when**, and **Verbatim**; the skill applies judgment to **Conditional**
and **Repair**.

## Entries

### plugin-enabled-local - local sessions load steer
- **Files:** `.claude/settings.json`
- **Conditional:** always
- **Wired-when:** `enabledPlugins` contains `"steer@e22-plugins": true`. A
  `false` value is reported `disabled` and respected.
- **Repair:** additive splice the `steer@e22-plugins` entry into `enabledPlugins`
  (and the `e22-plugins` marketplace into `extraKnownMarketplaces`), preserving
  every existing key. Never replace the file. Source:
  `templates/scaffold/claude/settings.json`. (The pre-2.0.0 dead
  `e22-standards@e22-plugins` key is *removed* by the v2.0.0 ledger migration in
  [MIGRATIONS.md](MIGRATIONS.md), not here - that rewrite runs before this repair,
  so by the time this runs the live key already exists and the splice is a no-op.
  This repair only ever *adds*.)
- **Verbatim:** no
- **Why it matters:** without this, the plugin never loads locally - no skills, no
  rules, no hooks. The repo degrades to stock Claude.

### delivery-mode-declared - explicit delivery mode in CLAUDE.md
- **Files:** `CLAUDE.md`
- **Conditional:** always (every managed repo has a `CLAUDE.md` and runs in some
  delivery mode).
- **Wired-when:** `CLAUDE.md` carries a `steer:delivery-mode=` marker
  (`<!-- steer:delivery-mode=pr-flow|solo-trunk -->`). Without it the
  commit-autonomy and issue-first hooks **fail open to `pr-flow`** - functionally
  safe, but the choice is invisible and a solo, pre-MVP dev never discovers
  solo-trunk. `CLAUDE.md` present without the marker is `mis-wired`; an absent
  `CLAUDE.md` is `absent`.
- **Repair:** a **human decision** - `sync` never picks the mode. Propose
  additive-splicing the `## Delivery mode` section from
  `templates/scaffold/CLAUDE.template.md` (which documents both modes) with the marker
  defaulting to `pr-flow` - matching the hooks' fail-open, so behaviour is
  unchanged - and **surface the solo-trunk option**, recommending it when the repo
  is a solo PO+dev with no MVP/deploy yet (rule `45-delivery`). Additive
  only: never edit or overwrite an existing `## Delivery mode` section. To adopt
  solo-trunk on an existing repo the dev flips the marker; `/steer:setup protect`
  graduates it back to `pr-flow`, or records a graduation waiver
  (`/steer:setup protect waive`, a second `<!-- steer:graduation=waived -->` line) when
  the repo deliberately stays single-dev on trunk.
- **Verbatim:** no
- **Why it matters:** a repo without the marker silently runs `pr-flow` forever - the solo-trunk offer lives only in `init`'s
  run-once interview, and `sync` carries the spine forward without re-asking. This
  is the one place a later sync can surface the choice.

### agents-md-imported - Claude Code still reads the team's AGENTS.md
- **Files:** `AGENTS.md`, `CLAUDE.md`
- **Conditional:** both files exist and `AGENTS.md` has content outside steer's
  `steer-agents-pointer` block. Otherwise `n/a`: a block-only `AGENTS.md` is
  steer's, and without `CLAUDE.md` Claude Code reads `AGENTS.md` itself.
- **Wired-when:** `CLAUDE.md` has a bare `@AGENTS.md` line. A mention in
  backticks or a code block does not count - Claude Code evaluates neither.
- **Repair:** additive splice at the end of `CLAUDE.md`, proposed, never moving
  or rewriting existing content:

  ```markdown
  <!-- steer:agents-md - Claude Code reads AGENTS.md only through this import once CLAUDE.md exists. -->
  @AGENTS.md
  ```

  `/steer:setup init` and `/steer:setup adopt` write the same two lines when the
  repo's `AGENTS.md` already has team content.
- **Verbatim:** no
- **Why it matters:** Claude Code loads `AGENTS.md` only when no `CLAUDE.md`
  exists (its default `claude-md-or-agents-md` setting). A team that ran on
  `AGENTS.md` loses those instructions the moment adoption creates `CLAUDE.md`,
  silently.

### codebase-map-pointer - sessions read ARCHITECTURE.md before exploring
- **Files:** `CLAUDE.md`
- **Conditional:** a root `ARCHITECTURE.md` and a `CLAUDE.md` both exist.
- **Wired-when:** `CLAUDE.md` has a `## Codebase map` heading. Without it nothing
  sends a session, or the explore subagents it briefs, to `ARCHITECTURE.md`
  before it starts searching the code.
- **Verbatim:** no
- **Repair:** splice the `## Codebase map` section from
  `templates/scaffold/CLAUDE.template.md`, additive only; a pointer elsewhere in `CLAUDE.md` stays as
  it is.

### app-knowledge-docs - the app guide (how to use/operate the product)
- **Files:** `spec/app/README.md`
- **Conditional:** always (every managed product has usage to document - at
  whatever fidelity; a stub is valid, like an empty `decisions/`).
- **Wired-when:** `spec/app/README.md` exists. It is the index for the app
  knowledge docs - usage, workflows, roles & permissions, configuration, known
  limitations, troubleshooting, release notes. The layout reference
  (`CONVENTIONS.md` -> Where things live), `rules/30-spec.md` -> Living documentation, `50-done.md`, the PR template, and the
  scaffold `ARCHITECTURE.md` all reference `/spec/app/` **unconditionally**, so a
  repo missing it carries dangling links. Absent -> the file is missing.
- **Repair:** **create** the guide's pages from their templates - the
  scaffold `MANIFEST.md`'s app guide rows, `spec/app/README.md` from
  `${CLAUDE_PLUGIN_ROOT}/templates/spec/app-docs.md` and one file per page
  beside it - resolving placeholders and seeding the home, roles and
  limitations pages from what the spine already knows (`vision.md`,
  `users.md`, `glossary.md`). A **stub is fine** where the product isn't
  operable yet; no `runbooks/` while local-only. Additive: never overwrite an
  existing page.
- **Verbatim:** no
- **Why it matters:** the guide is instantiated from a spec template, not copied
  as a static scaffold file, so additive reconciliation - which only splices into
  files that already exist - can never create it. A repo bootstrapped before init
  reliably instantiated it, or by an init run that skipped the step, is left with
  references to a `/spec/app/` that does not exist, and no earlier sync mechanism
  repaired it (`STEER_SPINE_REQUIRED` deliberately stays the minimal narrative
  singletons, so a missing guide never trips the `damaged` nudge). This capability
  is that missing backfill path.

### in-ci-plugin-loading - @claude CI runs under steer standards
- **Files:** `.github/workflows/claude.yml`
- **Conditional:** always (GitHub-hosted repos)
- **Wired-when:** file contains `plugin_marketplaces`. An `enabledPlugins` block
  does **not** count - it is trust-dialog gated and no-ops in headless CI.
- **Repair:** create from `templates/github/workflows/claude.yml` (copy-and-adapt);
  propose. The marketplace repo is public, so the plugin clone is anonymous - no
  marketplace credential needed. The workflow does need the `ANTHROPIC_API_KEY`
  secret to run at all; if it is absent, report `wired-pending-secret` and name
  adding the key as a human follow-up.
- **Verbatim:** no
- **Why it matters:** without it the in-CI `@claude` agent runs standards-less -
  no Definition of Done, no spec/drift discipline.

### agent-surface-current - non-Claude agents read the *current* standards
- **Files:** `.agents/skills/steer-*/**` (the cross-tool skill tree),
  `.github/copilot-instructions.md`, `.github/agents/*.agent.md`,
  `.github/instructions/*.instructions.md`, and the `AGENTS.md` block between the
  `steer-agents-pointer` markers
- **Conditional:** `.github/copilot-instructions.md` present. The non-Claude
  surface is opt-in at bootstrap, so a repo that never installed it is `n/a`, never
  `absent` - sync must not install a surface nobody asked for. Once the
  instructions file exists the whole set is in scope (instructions present but no
  `.agents/skills/` is `mis-wired`, not `n/a` - which is also the state a repo
  lands in until the `.github/prompts` migration runs).
- **Wired-when:** every generated file is **byte-identical** to its plugin source
  under `${CLAUDE_PLUGIN_ROOT}/templates/` - `agents/skills/` for the skill tree,
  `github/` for `copilot-instructions.md`, `agents/` and `instructions/`, and
  `agents/agents-pointer.md` for the `AGENTS.md` block alone - **and**
  no retired `steer-*.prompt.md` remains under `.github/prompts/`. A prompt file
  the team wrote themselves may stay, and the directory with it. These are generated artifacts, so
  byte-equality is the only meaningful test - any difference means the consumer is
  reading standards from an older plugin version.
- **Repair:** **verbatim re-copy** of the differing files from the plugin source.
  This is the never-clobber exception: those rows are declared "overwrite-managed,
  copy verbatim, never reconcile" (`MANIFEST.md`), and repo-specific Copilot
  guidance belongs in a *separate* `*.instructions.md` the consumer owns, which this
  never touches. Show the file list before copying; never additively splice a
  generated file.

  **A re-copy alone cannot clear this capability.** The Wired-when above also
  requires that no retired `steer-*.prompt.md` remains, and copying files in never
  removes one - so the repair must *also* delete any `steer-`-prefixed prompt file
  under `.github/prompts/`, and the directory itself only if nothing else remains.
  Delete **only** steer's own artifacts: a prompt file the team wrote is theirs.
  Without this half, a repo carrying a leftover prompt file reports `mis-wired`
  after every repair, which is the unrepairable state this check exists to avoid.
  `AGENTS.md` is the team's file too: replace only steer's marked block (append
  it if missing, create the file if absent) and leave everything else as is.
- **Verbatim:** yes - re-copy, the never-clobber exception.
- **Why it matters:** no non-Claude agent has a context-injecting SessionStart
  hook, so this static set *is* their entire standards surface. The
  `.agents/skills/` half is read by GitHub Copilot (CLI, VS Code, JetBrains, the
  cloud coding agent and code review), Cursor, Gemini CLI and Codex alike - one
  tree, every agent, in the open Agent Skills format. With no refresh path it freezes at
  whatever plugin version bootstrapped the repo: a Copilot teammate silently works
  against retired rules and stale task names while their Claude Code colleagues are
  current, and every rule correction shipped since bootstrap reaches only half the
  team.

### version-pin-enforcement - committed-state version-pin gate
- **Files:** `policy/versions.yml`, `policy/eol.yml`,
  `scripts/scan-version-pins.sh`, `scripts/version-policy.sh` (+ the `ci.yml`
  scanner step, covered by `drift-gate`)
- **Conditional:** always
- **Wired-when:** `policy/versions.yml` present **and** the dates and both scripts
  byte-identical to the plugin source (`policy/eol.yml` <->
  `${CLAUDE_PLUGIN_ROOT}/policy/eol.yml`; `scripts/scan-version-pins.sh` <->
  `${CLAUDE_PLUGIN_ROOT}/scripts/scan-version-pins.sh`; `scripts/version-policy.sh`
  <-> `${CLAUDE_PLUGIN_ROOT}/hooks/lib/version-policy.sh`).
- **Repair:** create a missing `policy/versions.yml` from the plugin default
  (never tighten silently - a product may raise floors, sync must not). **Re-copy**
  the dates and drifted scripts verbatim (show the diff + the lost-edits warning
  first).
- **Verbatim:** scripts and `policy/eol.yml` yes; `policy/versions.yml` no (a
  product may tighten it).
- **Why it matters:** without it, neither the interactive hook nor CI catches a
  major pinned below the supported floor, and nothing says that a supported one is
  about to lose its upstream support.

### drift-gate - CI hygiene check + PR drift checklists
- **Files:** `.github/workflows/ci.yml`, `.github/pull_request_template.md`,
  `mise.toml`, `scripts/ci-lib.sh`, `scripts/ci-hygiene.sh`, `scripts/ci-deps.sh`,
  `scripts/ci-lint.sh`, `scripts/ci-typecheck.sh`, `scripts/ci-test.sh`,
  `scripts/ci-iac.sh`, `scripts/ci-image.sh`, `scripts/ci-coverage.sh`
- **Conditional:** always (GitHub-hosted repos)
- **Wired-when:** `ci.yml`, or a repo script it calls, reaches the hygiene stage -
  via `mise run ci:hygiene`, which runs `scan-version-pins.sh` - **and** mise
  defines the `check` + `ci` tasks (in `mise.toml` or another project config
  file such as `.mise.toml` or `.config/mise.toml`, a task include such as
  `.mise/tasks/*.toml`, or a file task) **and** every `ci:*` stage CI runs **and**
  every `scripts/ci-*.sh` that CI or a TOML task file names is present **and** the PR
  template is present (it carries the spec-sync, drift-gate, and living-docs
  checklists) **and** `scripts/ci-lib.sh`, where present, is byte-identical to
  `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/scripts/ci-lib.sh`. A workspace (`spec/workspace.yml`) spells all of these `ws:`-prefixed
  - `ws:ci:hygiene`, `ws:check`, `ws:ci` - from the `ci-workspace.yml` template,
  so a workspace still running the core `ci.yml` is `mis-wired`. A `ci.yml` that calls `mise run ci:*` against a `mise.toml` with no
  such tasks is the one broken state this capability exists to catch: the required
  check fails on every PR.
- **Repair:** additively splice the missing job/step, the missing `ci:*`/`check`/`ci`
  tasks, or the PR-template section; copy any missing `scripts/ci-*.sh` from the
  scaffold. A copied `ci-hygiene.sh` brings `templates/github/zizmor.yml` with it,
  as `.github/zizmor.yml` (or its `unpinned-uses` policy, into the repo's own
  zizmor config), and the zizmor entry in `mise.toml` `[tools]`: without the
  config every `uses:` fails the stage. **Re-copy** a drifted `scripts/ci-lib.sh`
  verbatim (show the diff + the lost-edits warning first). Never clobber
  product-specific CI steps or a product's adapted stage script. Sources under
  `templates/github/` and `templates/scaffold/`.
- **Verbatim:** `scripts/ci-lib.sh` yes - its stack predicates must stay in lockstep
  with the plugin's `hooks/lib/scope.sh`, and its fixes reach a repo no other way;
  the stage scripts and `ci.yml` no (a product adapts them to its toolchain).
- **Why it matters:** `ci.yml` is the single required status check behind branch
  protection; the PR template is where drift classes are surfaced before merge.

### review-calibration - automated PR reviews rank findings by the standards
- **Files:** `REVIEW.md`
- **Conditional:** always (GitHub-hosted repos).
- **Wired-when:** `REVIEW.md` **exists** at the repo root. Presence-only, like
  `line-ending-normalization`: the file is team-owned, and whether it carries the
  template's current `##` sections is step 5's additive reconcile, not a
  capability gap. This entry only closes the **create-missing** hole.
- **Repair:** create from `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/REVIEW.md`. No
  yes needed: the file changes no build, git or runtime behavior, and lands on
  `feat/sync` for review like any repair. Report that Claude Code Review honors
  its exclusions and Nit cap only from a protected default branch
  (`/steer:setup protect`).
- **Verbatim:** no
- **Why it matters:** Claude Code Review and Copilot code review run without the
  SessionStart rules, so without this file they rank a missing regression test or
  an unflagged drift class like any other finding.

### question-gate - the open-question contract enforced in CI
- **Files:** `scripts/ci-spec.sh`, `scripts/spec-questions.sh`, the `ci:spec` task
  in `mise.toml`, and its step in `.github/workflows/ci.yml`
- **Conditional:** the repo has a spine (`spec/.version`), or is an OpenSpec repo
  with an app guide (`openspec/steer/app/`), whose published pages the same
  script checks; with neither it is `n/a`.
- **Wired-when:** `ci.yml`, or a repo script it calls, runs `mise run ci:spec` (or
  `scripts/ci-spec.sh`), mise defines `ci:spec` (inside the `ci` task's `depends`;
  `ws:ci:spec` in a workspace), `scripts/ci-spec.sh` is present, and
  `scripts/spec-questions.sh` is byte-identical to
  `${CLAUDE_PLUGIN_ROOT}/hooks/lib/questions.sh`.
- **Repair:** copy the two scripts from the scaffold, add the `ci:spec` task and
  its `ci` depends entry to `mise.toml`, and splice the `Spec open-question
  contract` step into `ci.yml` - additively, never over a product's own steps.
  **Apply the ledger first.** A repo gaining this stage usually still has the two
  failures a sync can fix - legacy `- [ ]` questions and stale placeholder seeds -
  and the ledger entries that convert and remove them run in step 4, before this
  repair in step 6. Then run `sh scripts/ci-spec.sh` and say in the PR what still
  fails: a blocking question open past its gate is a human's to resolve, and the
  PR is where they learn about it.
- **Verbatim:** `scripts/spec-questions.sh` yes - re-copy it, the CI and the
  session hook must agree on what a question is; `scripts/ci-spec.sh` no (a
  product may adapt it).
- **Why it matters:** the SessionStart hook only advises, and only in Claude
  Code. Without this stage nothing stops a PR that leaves bare checkboxes,
  leftover seeds, or a blocking question open past the gate its feature has
  already passed.

### commit-gate - the pre-commit hook wired to `mise run pre-commit`
- **Files:** `.git/hooks/pre-commit` (**not versioned** - per-clone local state),
  backed by the `pre-commit` task in `mise.toml`
- **Conditional:** repos where mise defines a `pre-commit` task (in a mise config
  file, a task include, or a file task; `ws:pre-commit` in a workspace - a repo
  with `spec/workspace.yml`)
- **Wired-when:** mise defines that task **and** `.git/hooks/pre-commit`
  exists and invokes it (`mise run pre-commit`, or `mise run ws:pre-commit`). A
  steer hook calling the other name is `mis-wired`.
- **Repair:** run `mise generate git-pre-commit --task=pre-commit --write`
  (`--task=ws:pre-commit` in a workspace). This is
  the one capability whose repair is expected to fire **repeatedly** on a healthy
  repo: `.git/hooks/` is not carried by a clone, so every teammate's first
  `/steer:sync` re-establishes it. That is the point - a commit gate nobody but the
  bootstrapper has is not a gate. Never propose committing the hook or setting
  `core.hooksPath` to a tracked directory to dodge this; both are repo-wide
  decisions a sync must not make. A repo that owns its own commit gate - a foreign
  `pre-commit` hook, or `core.hooksPath` set in any git config scope - scans as **`n/a`**, not
  `mis-wired`: that is a decision, not a gap, and proposing the same repair on every
  sync is exactly the nagging this vocabulary exists to avoid. Mention it once and
  move on.
- **Verbatim:** n/a (generated, never copied)
- **Why it matters:** it is the cheapest place to catch a lint or format failure -
  before it costs a CI run, which matters most exactly when CI capacity is scarce.

### branch-protection-policy - machine-readable PR gate description
- **Files:** `policy/branch-protection.yml`
- **Conditional:** always
- **Wired-when:** present.
- **Repair:** create from the plugin default; propose. Applying it server-side is
  **`/steer:setup protect`** - name that as the follow-up; sync writes the policy file,
  it does not configure GitHub.
- **Verbatim:** no
- **Why it matters:** `/steer:setup protect` reconciles the live GitHub rule against
  this file; without it there is no declared gate to enforce.

### dependency-automation - Dependabot + the auto-merge exception
- **Files:** `.github/dependabot.yml`, the `dependabot-auto-merge` job in
  `.github/workflows/ci.yml`
- **Conditional:** always (GitHub-hosted repos)
- **Wired-when:** `dependabot.yml` present; `ci.yml` carries the job, guarded on
  `github.event.pull_request.user.login == 'dependabot[bot]'`, gated on the
  `update-type` (patch/minor merged, majors left for a human), and merging with
  `--match-head-commit`; the retired standalone
  `.github/workflows/dependabot-auto-merge.yml` is gone (MIGRATIONS removes it);
  and every workflow that calls `ci.yml` (`uses: ./.github/workflows/ci.yml`)
  grants `contents: write` and `pull-requests: write`, or `write-all`. A
  narrower caller fails at startup on every run - GitHub checks a called job's
  scopes before its `if` - while PR-triggered CI stays green and hides it.
- **Repair:** create a missing `dependabot.yml` from `templates/github/`,
  uncommenting the ecosystem block(s) matching the detected stack
  (`npm`/`pip`/`docker`) rather than shipping only `github-actions`. Splice the
  `dependabot-auto-merge` job from `templates/github/workflows/ci.yml` into
  `ci.yml` - additively, never over a product's own jobs. For each caller the
  scan names, propose a job-level `permissions:` on the job that calls `ci.yml`:
  its current effective grant (its own block, else the workflow's top-level
  one) plus the two write scopes - never only those two, which would drop
  scopes the called jobs inherit. A caller with no `permissions:` at either
  level, `read-all` or `{}` counts as short. The grant is a ceiling: `ci.yml`'s
  own top-level `contents: read` still binds its other jobs. If the dev
  declines, flag it as operational drift in the PR. Dependabot alerts +
  security updates are **`/steer:setup protect`**'s job - name it as the
  follow-up; sync writes the files, it does not configure GitHub.
- **Verbatim:** no (ecosystems are adapted per stack)
- **Why it matters:** dependencies stay patched without manual chasing; the
  documented review-gate exception lets low-risk bumps merge while CI stays the
  hard gate. Without the job, Dependabot PRs pile up awaiting a human even
  though they're safe once CI is green.

### toolchain-pin - pinned dev toolchain
- **Files:** `mise.toml` (required), `mise.lock` (created at pin time)
- **Conditional:** always
- **Wired-when:** `mise.toml` present. The scaffold ships **no** `mise.lock` -
  `/steer:init`/`/steer:adopt` create and commit it when they pin the toolchain.
  An absent lock means "not pinned yet", not a gap: CI installs unlocked until a
  populated lock lands. **Do not compare `mise.lock` contents** - they are
  per-machine/per-platform. An empty / comment-only lock is a defect (it pins
  nothing and breaks CI's `--locked`); a populated lock must never be flagged.
- **Repair:** create a missing `mise.toml` from the scaffold. For a missing
  `mise.lock`, pin the toolchain (`mise install` writes it for every platform)
  rather than committing an empty one; flag (don't auto-write) an empty / comment-only lock. Never overwrite a
  populated lock.
- **Verbatim:** no
- **Why it matters:** no `mise.toml` => none of the standard tasks
  (`dev:setup`, `db:migrate`, ...) exist; no `mise.lock` => the toolchain isn't
  pinned yet.

### node-tooling - Node lint/format baseline
- **Files:** `biome.json` or `biome.jsonc`, `configs/tsconfig.base.json`
  (+ `package.json`, `pnpm-workspace.yaml` as the stack signal)
- **Conditional:** Node stack only - applies when `package.json` or
  `pnpm-workspace.yaml` is present (polyglot counts; the predicate is "Node
  present", inclusive). Python-only / pre-app repos report `n/a`.
- **Wired-when:** a root `biome.json` or `biome.jsonc` present, as `ci-lint.sh`
  accepts - that file alone is the wired test; the shared tsconfig is part of
  the baseline but is not probed.
- **Repair:** create the missing Node config from the scaffold; adapt to the
  repo's real layout.
- **Verbatim:** no
- **Why it matters:** the Biome lint/format gate (and shared tsconfig) is the
  Node baseline the standards assume.

### github-issue-forms - PO-friendly Issue Forms
- **Files:** `.github/ISSUE_TEMPLATE/*` (`config.yml` + the YAML forms)
- **Conditional:** tracker is GitHub Issues - read `spec/tracker.md` frontmatter
  `system: github`. Any other tracker reports `n/a`.
- **Wired-when:** `.github/ISSUE_TEMPLATE/config.yml` present; the individual
  forms beside it are not probed.
- **Repair:** create from `templates/github/ISSUE_TEMPLATE/*`; then labels need
  **`/steer:work issues bootstrap-labels`** (a follow-up, not this repair).
- **Verbatim:** no
- **Why it matters:** the Issue Forms carry the Issue Type + `source:`/`needs:`
  label taxonomy the issue-first workflow depends on.

### github-issue-permissions - tracker read/write path granted locally
- **Files:** `.claude/settings.json`
- **Conditional:** tracker is GitHub Issues - read `spec/tracker.md` frontmatter
  `system: github`. Any other tracker reports `n/a` (the `gh issue` allow-list is
  irrelevant to a Jira/Linear/other tracker, whose manual/MCP paths differ).
- **Wired-when:** the `permissions.allow` list contains `Bash(gh issue create` -
  the write verb whose absence breaks the tracker write path (its presence proves
  the scaffold's full `gh issue *` allow block was spliced, reads included). An
  older read-only-era `settings.json` (list/view but no `create`) is `mis-wired`;
  an absent file is `absent`.
- **Repair:** additive-splice the `gh issue *` allow entries from
  `templates/scaffold/claude/settings.json` - in practice the `settings.json`
  reconcile in `/steer:sync` step 5 (`scaffold_reconcile.py`, deny > ask > allow
  de-conflicted) already restores them; this capability names the gap so a repo
  that only ran a partial update, or was never onboarded, sees *why* every tracker
  write is denied instead of discovering it mid-workflow. Never replace the file.
- **Verbatim:** no
- **Why it matters:** the write verbs live in `/steer:tracker-sync`'s
  `allowed-tools`, but a skill's `allowed-tools` grant applies **only while that
  skill is the invoked one**. The lifecycle reaches the gateway transitively - a
  PO runs `/steer:work issues capture` (or `/steer:work`, `/steer:work issues
  materialize`), which *delegates to* tracker-sync in prose - so tracker-sync's
  grants never take effect and the `gh issue create/edit/comment` write falls
  through to `.claude/settings.json`. Without these allow entries the write is
  prompted (interactive) or **silently auto-denied** (headless/non-interactive),
  which is the failure that looks like "the whole `gh` surface is walled off."
  The scaffold allow-list - verified by this capability - is the real backstop
  for that orchestrated path.

### changelog-fragments - every shipped change is recorded
- **Files:** `.changie.yaml`, `.changes/unreleased/`
- **Conditional:** always (every managed repo ships something to someone, and
  the always-on Commit-autonomy rule promises a curated `CHANGELOG.md`).
- **Wired-when:** `.changie.yaml` **exists** and `.changes/unreleased/` is a
  directory. Presence-only, like `line-ending-normalization`: whether the config
  still matches the plugin default is the product's business - `kinds` and
  `replacements` are explicitly theirs to tune - so a customized `.changie.yaml`
  is `present-wired`, not a gap. What this entry closes is the **create-missing**
  hole: a repo adopted before this shipped has no route to a changelog at all.
- **Repair:** copy `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/changie.yaml` to
  `.changie.yaml` (the scaffold stores dotfiles without the leading dot) and
  create `.changes/unreleased/.gitkeep` + `.changes/header.tpl.md`. Also wire
  `ci:changelog` into `mise.toml` and `.github/workflows/ci.yml` if absent.
  **If the repo already has a hand-written `CHANGELOG.md`, do not parse or split
  it** - rename it to `CHANGELOG-archive.md`, say so in the header template, and
  start fragments from empty. Its shape is unknown and a bad split loses history.
- **Verbatim:** no - seeded once, then the product's. Reconcile additively;
  never overwrite a `.changie.yaml` a repo has tuned.
- **Why it matters:** rule `45-delivery` has every shipping change add a
  fragment (`mise run changelog:new`) and generates `CHANGELOG.md` from them;
  without `.changie.yaml` and `.changes/unreleased/` that instruction has
  nowhere to land and `ci:changelog` has nothing to check.

### security-gate - HIGH/CRITICAL findings block the required check
- **Files:** `scripts/ci-security.sh`, the `ci:security` task in `mise.toml`
  (inside the `ci` task's `depends`), the gitleaks and Trivy `[tools]` entries
  beside the baseline `uv` (Semgrep runs pinned through `uvx`, never as a
  `pipx:` tool), and its step in `.github/workflows/ci.yml`
- **Conditional:** a Node or Python stack (`stack` is not `none`); without one
  it is `n/a`, so sync never proposes it to a workspace. A stack-less repo that
  carries the stage (the infra profile) still runs its secret scan, and its
  dependency scan when it holds a lock or requirements file.
- **Wired-when:** `ci.yml`, or a repo script it calls, runs `mise run
  ci:security`, mise defines `ci:security` (in a mise config file, a task
  include, or a file task), and `scripts/ci-security.sh` is present.
- **Repair:** copy the script from the scaffold, add the two `[tools]` entries
  (and `uv` if the repo pruned it), the `ci:security` task and its `ci` depends
  entry to `mise.toml`, and splice the `Security scan` step into `ci.yml` after
  the image build - additively, never over a product's own steps. With a
  committed `mise.lock`, run `mise install` and show that the lock diff only
  adds lines (`CONVENTIONS.md` -> "Adding a tool"). Then run `mise run ci:security` and say in
  the PR what it finds: each finding is fixed, or waived in `.trivyignore.yaml`
  (with `statement` and `expired_at`), by a `# nosemgrep: <rule>` with its
  why-comment, or - for a secret - rotated and listed in `.gitleaksignore` - a
  human's call at review, never a sync's. A CI step that writes a credential
  into a tracked file (a registry token appended to `.npmrc`) must run after
  `ci:security`, never before: Semgrep scans the working tree, flags it and
  fails the gate.
- **Verbatim:** no - a product may adapt the stage.
- **Why it matters:** Dependabot alerts report but block nothing, and GitHub
  secret scanning on a private repo needs a paid add-on. Without this stage a PR
  can merge a committed secret, a high-severity CVE or an injection-shaped code
  path with every check green.

### release-publish - every release is a tag and a GitHub Release
- **Files:** `.github/workflows/release.yml` and what its `docs-pdf` job runs:
  the `docs:pdf` task in `mise.toml`, `scripts/docs-pdf.sh` and every file of
  `scripts/docs-pdf/`.
- **Conditional:** always (GitHub-hosted repos). A workspace has no technical
  docs to render: there, only the workflow counts.
- **Wired-when:** the workflow exists and, where it runs `mise run docs:pdf`,
  mise defines that task and every file the scaffold's task calls is present. The
  product may adapt the workflow, or render the PDF with a task of its own.
- **Repair:** create what is missing, together; propose. The workflow comes from
  `templates/github/workflows/release.yml`; except in a workspace, the
  `[tasks."docs:pdf"]` and `[tasks."docs:pdf".tools]` tables from
  `templates/scaffold/mise.toml`, and the script and its folder from
  `templates/scaffold/scripts/`. Nothing to configure - the workflow uses
  `GITHUB_TOKEN` and reads `policy/delivery.yml`.
- **Verbatim:** no
- **Why it matters:** without it a production release leaves no tag and no
  Release, so nothing records which version is running or what it shipped. The
  workflow without the task publishes a Release with no technical docs PDF.

### promotion-gate - only release/* and hotfix/* reach prod, dropping nothing
- **Files:** `scripts/ci-promotion.sh`, the `ci:promotion` task in `mise.toml`
  (inside the `ci` task's `depends`), and its step in `.github/workflows/ci.yml`,
  whose `pull_request` trigger runs on `release/**` bases.
- **Conditional:** not a workspace; otherwise `n/a`. Every `production_gate`
  needs it, because the core `ci.yml` and `mise.toml` call it; it no-ops off a
  PR into `prod`.
- **Wired-when:** `ci.yml`, or a repo script it calls, runs `mise run
  ci:promotion`, `ci.yml`'s `pull_request` trigger has no `branches:` filter or
  names `release/**` in it, mise defines `ci:promotion`
  (in a mise config file, a task include, or a file task), and the script is
  present.
- **Repair:** copy the script from the scaffold, add the task and its `ci`
  depends entry, splice the `Promotion` step (with its `STEER_CI_*` env,
  `STEER_CI_HEAD_REF` included) before the spec step, and add the `edited` type
  to the `pull_request` trigger, plus `release/**` to its `branches:` filter
  only when it has one: a trigger without one already runs on every base, and
  a new filter would stop CI on PRs into feature and batch branches. All of it
  additively, never over a product's own steps.
- **Verbatim:** no
- **Why it matters:** without it any branch can open a PR into prod, and a
  release cut before a hotfix's merge-back merges ships without that fix.

### release-merge-back - prod is merged back into main
- **Files:** `.github/workflows/merge-back.yml` and `scripts/merge-back.sh`.
- **Conditional:** `production_gate: prod-branch-pr` (absent means that) and not
  a workspace; otherwise `n/a`.
- **Wired-when:** the workflow exists and runs `scripts/merge-back.sh`, and the
  script is present.
- **Repair:** create both from the scaffold; propose. Nothing to configure
  under `GITHUB_TOKEN`. Say in the PR that "Allow GitHub Actions to create and
  approve pull requests" stays off: the workflow comments a link and a human
  opens the merge-back PR.
- **Verbatim:** no
- **Why it matters:** QA fixes and hotfixes land on prod first; without a
  merge-back `main` keeps the bug and the next release fails `ci:promotion`.

### release-promote - the release is planned and cut by a script
- **Files:** `scripts/promote.sh`.
- **Conditional:** as `release-merge-back`.
- **Wired-when:** the script is present and byte-identical to the plugin's
  `scripts/promote.sh`; a copy that drifted is `mis-wired`. `/steer:work
  promote` runs the plugin's copy, and this one where the plugin's scripts are
  not installed; the opt-in `promote.yml` workflow runs this one in Actions,
  and a person can run it by hand (`sh scripts/promote.sh plan`).
- **Repair:** copy it from the scaffold, absent or drifted; propose.
- **Verbatim:** yes - re-copy it. The skill reads the states it prints, so a
  locally edited copy answers a different question than the skill asks.
- **Why it matters:** the checks before a release and the cut itself are
  mechanical; without the script a host that ships only the skills cannot run
  `promote`.

### release-hold - the held environment runs the open release branch
- **Files:** `scripts/release-target.sh` and the `release_hold:` field in
  `policy/delivery.yml`.
- **Conditional:** as `release-merge-back`. `release_hold: none` is `disabled`.
- **Wired-when:** both are present. Whether the product's deploy job calls the
  script is the product's code - the scan cannot see it, so say so.
- **Repair:** copy the script and add `release_hold: non-prod` with its comment
  from the scaffold's `policy/delivery.yml`; then name the deploy-job contract
  in `infra/README.md` -> Release flow for the dev to wire. Never edit a deploy
  workflow from a sync.
- **Verbatim:** no
- **Why it matters:** without the hold, every merge to `main` during a
  release's QA redeploys over the build QA is testing.

### line-ending-normalization - LF pinned for every checkout
- **Files:** `.gitattributes`
- **Conditional:** always (every managed repo carries shell scripts, CI, or a
  Docker entrypoint that a CRLF checkout would break).
- **Wired-when:** `.gitattributes` **exists**. This is a **presence-only** probe
  by design: whether the file's *content* carries the current pins is step 5's
  additive reconcile (`scaffold_reconcile.py auto .gitattributes ...`), not a
  capability gap, so a repo with an older or hand-written `.gitattributes` is
  `present-wired` here and gets its missing lines spliced there. This entry exists
  solely to close the **create-missing** hole: step 5 splices only into files that
  already exist, so nothing else creates this one.
- **Repair:** **propose creating** it from
  `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/gitattributes` (the scaffold stores
  dotfiles without the leading dot - install it **as `.gitattributes`**) and
  **wait for a yes**. Like `backing-services-compose`, this is one of only two
  step-6 `absent` cases that waits for an **explicit yes before creating the
  file** - not because the need is unknowable, but because the file changes how
  git treats every subsequent write in someone else's repo. (Read that narrowly:
  *every* repair is "proposed" in the sense that step 6 lands it on `feat/sync`
  under the read-then-propose discipline, and several entries below say "propose"
  meaning that, or meaning a human follow-up such as `/steer:setup protect`. These two
  are the ones that do not write the file at all until asked.)
  **Never run `git add --renormalize .`.** The file governs *future* writes only;
  converting content already committed as CRLF is a deliberate, history-churning
  one-shot that stays the human's call (it touches every affected file and
  collides with anything in flight). Say that plainly when proposing.
- **Verbatim:** no
- **Why it matters:** a CRLF shell script does not warn, it fails to **parse** -
  so `scripts/*.sh`, every CI step that runs them, and a Docker image's
  entrypoint all die at once with `syntax error near unexpected token $'{\r'`.
  `/steer:init` and `/steer:adopt` install the file from the install map; a repo
  that never had one, or lost it, has no other route to it.

### backing-services-compose - local backing services
- **Files:** `compose.yaml`
- **Conditional:** only if the product runs backing services - **not
  deterministically knowable.** The detector reports raw absence; the skill
  **proposes only after confirming with the dev**, and when uncertain asks rather
  than creating an unused `compose.yaml`.
- **Wired-when:** `compose.yaml` present. There is no content probe - per
  Conditional, absence is reported raw and is never a defect on its own.
- **Repair:** create from the scaffold once the service need is confirmed; adapt
  the real service list.
- **Verbatim:** no
- **Why it matters:** without it `mise run dev:setup` can't bring up local
  services - but a service-less product correctly has none, so this is the
  highest false-positive risk and stays propose-only.

### worktree-port-isolation - collision-free parallel worktrees
- **Files:** `scripts/worktree-env.sh`, `scripts/compose-port-check.sh`, `mise.toml`
- **Conditional:** only if the repo has a local runtime that binds host ports -
  i.e. a `compose.yaml` is present **or** the stack is Node/Python. A repo with
  no services and no app stack reports `n/a`, not missing.
- **Wired-when:** `scripts/worktree-env.sh` exists **and** `mise.toml`'s `[env]`
  sources it (`_.source = "scripts/worktree-env.sh"`). The script gives each
  Claude Code worktree a unique `COMPOSE_PROJECT_NAME` + a per-worktree host-port
  offset so parallel agents don't collide on Docker/ports; the primary checkout
  gets offset 0 (ports unchanged).
- **Repair:** create `scripts/worktree-env.sh` from the scaffold and additive-splice
  the `_.source` line into `mise.toml`'s `[env]` table. Preserve any product
  edits to the script's BASELINE port block. Create `scripts/compose-port-check.sh`
  too whenever `mise.toml` runs it and the file is absent - its `docker:up` task
  fails without it.
- **Verbatim:** no - keep the `_.source` wiring and the offset logic; adapt only
  the BASELINE block (host ports per the product's services).
- **Why it matters:** without it, two agents in parallel worktrees both bind
  5432/3000 and share container/volume names - `docker compose up` in the second
  worktree fails and teardown in one can clobber the other.

<!-- Template for a new capability entry - copy, fill, and add a matching check to
     scripts/scan-capabilities.sh (same id) in the SAME change.

### <capability-id> - <one-line what it unlocks>
- **Files:** <install-target path(s)>
- **Conditional:** <always | the predicate from observed repo facts; absence when
  the predicate doesn't hold is `n/a`, never `missing`>
- **Wired-when:** <a literal, grep-able marker proving the capability is enabled,
  not just that the file exists>
- **Repair:** <create-from-scaffold | additive-splice the named marker |
  verbatim-recopy (show diff first) | propose-only/ask>
- **Verbatim:** <yes - re-copy, the lone never-clobber exception | no>
- **Why it matters:** <what breaks without it>

  When a migration MOVES a capability file, update its **Files** path here in the
  same change, or sync will see the new path absent and re-create the old file.
-->
