# Scaffold manifest - plugin-driven repo bootstrap

This directory is the **bundled repository scaffold**: everything a new
product repo needs to be locally operational, carried by the plugin so it is
always current (`/plugin update`) and needs no external template repo.

It is consumed by **`/steer:setup`** - its `init` (greenfield bootstrap) and `adopt`
path (scaffolding sync into an existing app). Both follow the same discipline:
**copy-and-adapt, never clobber** - if the target file already exists, diff and
reconcile into it instead of overwriting, and adapt stack-specific content
(Python -> `uv` task commands, services the product actually needs in
`compose.yaml`) before committing.

The capability-critical subset of these rows is additionally tracked by
[`../reference/CAPABILITIES.md`](../reference/CAPABILITIES.md), which
**`/steer:setup sync`** walks on every sync to repair *missing or mis-wired* wiring in
already-adopted repos (whole-file presence + wiring - the gap additive
reconciliation can't reach). When a migration moves a capability file, update its
path in both this map and that file in the same change.

## Settle `policy/delivery.yml` first

The release-flow rows below install on its `production_gate`, and `release.yml`
publishes from `prod` under the seeded gate, from the default branch under any
other. Copied unchanged into a repo that never has a `prod` branch, the file
means no release is ever published. So write what the repo does before any other
row. The first line that fits wins:

1. It has a `prod` branch on the remote: keep the seeded gate.
2. It deploys, and a GitHub environment with required reviewers guards
   production: `production_gate: github-environment`, `release_hold: none`.
3. It deploys any other way: ask the dev what merging deploys, and who approves
   production.
4. It is a `library`, `cli` or `workspace`, or is meant to deploy nothing:
   `environments: []`, `deploy_on_merge: none`, `production_gate: none`,
   `release_hold: none`, `review_apps: false`, `observability: []`.
5. It is an `app`, `service` or `infra` repo that deploys nothing yet: keep the
   seeded gate. `/steer:work promote` has a dev create `prod` for the first
   release.

No error tracker in the config or `.env.example` -> `observability: []`. A gate
of `none` or `manual` takes the `# steer:allow-weaker` line the file's header
describes, so an audit reads it as decided. Say which values you wrote and from
what, so the dev corrects one line instead of re-deriving the file.

## Install map - Layer 0 (Core)

**Core is profile-agnostic - every profile installs it, except where a row says
otherwise:** the `infra/*` rows are marked `Conditional:`; the `infra` profile
substitutes its own `mise.toml`; and the `workspace` profile substitutes `mise.toml`,
`compose.yaml` **and** `README.md` (Layer 2 overrides, noted per row). An `infra`,
`library` or `cli` repo may additionally *delete* the core `compose.yaml` - permission,
not substitution - and an `infra` repo may drop the paired
`scripts/worktree-env.sh` with it (see that row for why the Node profiles should not).
Read the row, not this heading, when they disagree.
Dotfiles are
stored here **without their leading dot** (so they don't act on this plugin repo
itself); rename on copy as mapped below. The product `CLAUDE.md` is stored as
`CLAUDE.template.md` for the same reason: Claude Code would otherwise load it,
placeholders included, into any session here that reads this directory. The one
carve-out is an empty directory
marker (`spec/features/.gitkeep`, `spec/decisions/.gitkeep`), which is inert here
and installs unchanged. The Node project files and per-type
structure live in **profile overlays** (Layer 1 / Layer 2) - see below.

| Bundled path | Install as | Notes |
|---|---|---|
| `README.md` | `README.md` | Product README: status, quickstarts (PO + dev), WSL, CI secret, branch protection. Fill placeholders via `/steer:setup init`. **workspace** substitutes `profiles/workspace/README.md` (Layer 2) - see that row. |
| `CLAUDE.template.md` | `CLAUDE.md` | Product-specific context only - the org standards are injected by this plugin, never copied in. |
| `REVIEW.md` | `REVIEW.md` | **PR review calibration** for Claude Code Review and Copilot code review: what counts as Important vs Nit, a Nit cap, what not to report. Neither reviewer receives the SessionStart rules, so this file carries the review-only checks (regression test, drift classes, a vetted high-risk plan, pins, a changed contract's scenarios, duplicated logic); steer's code gate and `/steer:work review` read it too, from the default branch, on top of `REVIEW-LOOP.md` section 4. It names `.github/copilot-instructions.md` for the standards in prose - never as an `@` include, which Code Review skips for a path in a subdirectory and leaves as plain text on an unprotected branch. Keep it free of `@` lines and Markdown links. Claude Code Review reads it from the base or default branch (protect it, or exclusions and the Nit cap are not honored) and needs a Team or Enterprise plan; Copilot code review reads it from the PR's head branch on any plan. **Team-owned** - fill the placeholder at the end of `## Always check` and keep the heading, since sync reconciles the `##` sections additively and would propose a deleted one again. Capability `review-calibration`. |
| `ARCHITECTURE.md` | `ARCHITECTURE.md` | System-architecture + tech-stack overview (the engineer's system model). Auto-populated by `/steer:setup init`, reverse-engineered by `/steer:setup adopt`; drift-gated. **Never overwrite** an `ARCHITECTURE.md` that `/steer:setup adopt` reverse-engineered or a team populated. |
| `mise.toml` | `mise.toml` | Toolchain (`node`/`python`/`uv` pinned - **mandatory for agent tooling**) + standard tasks (`dev:setup`, `docker:*`, `db:*`, plus the `pre-commit` / `check` / `ci` verification tiers that delegate to `scripts/ci-*.sh`; `/steer:setup init` wires `pre-commit` to `.git/hooks/pre-commit` via `mise generate git-pre-commit`, which is per-clone state and nothing to commit). Adapt tasks to the product's stack - a `library`/`cli` prunes `docker:*`/`db:*` **only if it also deletes `compose.yaml`**: the always-on worktree and end-of-session rules mandate `mise run docker:clean`, so a repo that keeps the compose file must keep the tasks (same coupling the `infra` profile states). No `mise.lock` ships - `/steer:setup init`/`/steer:setup adopt` create and commit it (`mise install` writes it for every platform). Until then CI installs unlocked; never commit an empty lock. **`infra` substitutes `profiles/infra/mise.toml`** and **`workspace` substitutes `profiles/workspace/mise.toml`** (Layer 2). |
| `compose.yaml` | `compose.yaml` | Local backing services (PostgreSQL baseline). **Core for every profile** - the containerize-by-default nudge (run services in Docker, not on the host). Host ports stay env-overridable (`${POSTGRES_PORT:-5432}`). An `infra`, `library` or `cli` repo with no local services may delete it - and deleting it is what licenses pruning the `docker:*`/`db:*` tasks; **`workspace` substitutes `profiles/workspace/compose.yaml`** (Layer 2), which declares no services and `include:`s the members' files instead. |
| `env.example` | `.env.example` | Documented variable *names* (never values). Pair with a git-ignored `.env`. |
| `gitignore` | `.gitignore` | Merge into an existing one rather than replacing it - reconcile additively with `scripts/scaffold_reconcile.py` (never removes a repo's own lines). |
| `gitattributes` | `.gitattributes` | Normalizes line endings to LF (`* text=auto eol=lf` + per-extension pins) so a Windows contributor's `core.autocrlf=true` can't check the repo out with CRLF - which silently breaks `scripts/*.sh` (a CRLF script fails to *parse*), Docker entrypoints, and whole-file diffs. Marks binaries `binary` and lockfiles `-diff`. `CHANGELOG.md` deliberately carries **no** attribute - entries live one-per-file under `.changes/unreleased/` so concurrent PRs never collide (see the `changie.yaml` row), and `-diff` would hide the release diff a reviewer most wants. Merge additively if one exists - reconcile with `scripts/scaffold_reconcile.py` (line-based, never removes a repo's own lines). |
| `changie.yaml` | `.changie.yaml` | **Changelog config.** Entries are curated (one YAML fragment per change under `.changes/unreleased/`); `changie merge` assembles `CHANGELOG.md` and picks the version. Seeded from the plugin default; **the product owns it** - tune `kinds`, or uncomment `replacements` to stamp a version into `package.json`/`pyproject.toml`. Every profile cuts semver with `changie batch auto`; an `app`/`service` cuts at the `prod` promotion. Never clobber an existing one. |
| `changes/header.tpl.md` | `.changes/header.tpl.md` | Prose `changie merge` puts above the versions in the generated `CHANGELOG.md`. Edit freely - it is the product's voice, not the plugin's. |
| `changes/unreleased/.gitkeep` | `.changes/unreleased/.gitkeep` | Keeps the pending-entry directory tracked when it is empty (which is its state right after every release cut). An empty-directory marker, inert like the `spec/` ones. |
| `worktreeinclude` | `.worktreeinclude` | Git-ignored local config (`.env*`, `.mise.local.toml`, `.claude/settings.local.json`) Claude Code copies into each `claude --worktree` (Orca honours the same file for its worktrees) - worktrees start from git refs only, so without this the app can't boot there. Merge additively if one exists; never add regenerable caches/virtualenvs. Worktree `mise trust` is path-keyed, so a new worktree is untrusted until trusted; a session started in one inherits the primary checkout's trust via steer's SessionStart check (rule `45-delivery` -> Parallel worktrees). |
| `claude/settings.json` | `.claude/settings.json` | Enables `steer` + companion plugins; git permission guardrails. If one exists, merge additively with `scripts/scaffold_reconcile.py` (unions permission lists / plugins, never overwrites an existing value). The `Bash(git add*.env)` deny is deliberately narrow: `.env.local` / `.env.*.local` variants are already covered by the scaffold `.gitignore` plus the `git add -f` / `--force` denies, so the glob is **not** widened to `.env.*` (which would re-block the committed `.env.example`). |
| `vscode/extensions.json` | `.vscode/extensions.json` | Recommended extensions. |
| `vscode/settings.json` | `.vscode/settings.json` | Editor defaults (Biome as formatter) + the two Copilot toggles (`useInstructionFiles`, `chat.promptFiles`). |
| `vscode/mcp.json` | `.vscode/mcp.json` | **MCP servers for GitHub Copilot in VS Code** (Chat + Agent mode). Mirrors the servers the plugin wires into Claude Code (`plugins/steer/.claude-plugin/mcp.json`) - GitHub (the server `/steer:tracker-sync` uses) and context7 - using VS Code's `servers` schema. The GitHub server carries no token: VS Code signs in with the user's GitHub account, and a `${input:...}` prompt would keep it out of VS Code's Copilot harness, which does not forward servers that need one. Copilot/VS Code does **not** read the plugin's `.mcp.json` (Claude-only), so this per-repo file is how Copilot teammates get the same tooling. **You own this copy** - unlike the four `.github/` Copilot artifacts in the *GitHub templates* section below, it sits outside `/steer:setup sync`'s `agent-surface-current` capability, so nothing re-copies it over your edits. Merge additively if one exists; remove servers the repo doesn't use. Only a one-shot ledger migration amends it (e.g. removing a retired server). |
| `aislop/config.yml` | `.aislop/config.yml` | Scopes the **advisory `ai-slop` CI check** (`.github/workflows/ci.yml`): keeps the differentiated `ai-slop/*` rules on, turns down the security/complexity rules that duplicate the `ci` job's ruff/bandit/Biome/audit gates. Tune or delete to taste. `scan` already exits 1 on error-severity findings or a score below `ci.failBelow` (default 70); the check is advisory only because its step tolerates that exit, so promoting the gate to blocking is a workflow edit, not a config one. |
| `infra/README.md`, `infra/mise.toml` | `infra/...` | Conditional: a nested `/infra` dir inside a monorepo (OpenTofu + Terragrunt conventions; infra toolchain pinned separately - create `infra/mise.lock` at pin time, same as the root). Distinct from the `infra` *profile* (whose root mise is `profiles/infra/mise.toml`). |
| `policy/versions.yml` | `policy/versions.yml` | **Version-pin policy** (approved major-version floors). Enforced deterministically by the version-pin hook and the CI scanner. Seeded from the plugin default; the product may tighten it. |
| `policy/eol.yml` | `policy/eol.yml` | **Upstream end-of-life dates** for the products `policy/versions.yml` floors. The CI scanner reads them to warn, never fail, on an allowed pin that is past its date or within six months of it. Generated in the plugin; kept byte-identical to its copy, so the product never edits it. |
| `policy/branch-protection.yml` | `policy/branch-protection.yml` | **Branch-protection policy** (the GitHub-side PR gate `main` must enforce). Read by `/steer:setup protect`, which diffs it against the repo's live settings and applies the gap on confirmation. Seeded from the plugin default; the product may tighten it, or select the plugin-defined `solo` profile (`profile: solo`) for a one-person repo. Schema 7 adds the ruleset fields protect applies beside classic protection: the `prod` approvals (one PO team and one dev team reviewer, last-push approval, merge commits only, no bypass) and the `release/**` branches (a PR with one approval and `ci`). |
| `policy/delivery.yml` | `policy/delivery.yml` | **Delivery policy** - the environments this repo has, what merging deploys, how production is approved, which environment runs the open release branch instead of `main` while a Release PR is open (`release_hold`, read by `scripts/release-target.sh`), whether review apps exist, and what it reports to a human. Rule `45-delivery` -> Deployment & environments follows this file rather than imposing a model; `/steer:setup protect` reads `production_gate`. Seeded with the org's AWS defaults; a repo that deploys elsewhere (or nowhere) edits it instead of arguing with a rule. |
| `policy/org.yml` | `policy/org.yml` | **Org pack** - which house defaults this repo follows. `pack: e22` delivers the stack, useful-commands and secret-store rules (`10-stack`, `12-stack-infra`, `15-commands`, scoped `inject-when=org-e22`); any other value leaves only the vendor-neutral core, which names no product. An **absent** file reads as `e22`, so a repo bootstrapped before packs existed is unchanged on upgrade. |
| `scripts/scan-version-pins.sh` | `scripts/scan-version-pins.sh` | CI version-pin scanner (the committed-state backstop). Shipped so consumer CI runs it without the plugin checked out. Kept byte-identical to the plugin's copy. |
| `scripts/version-policy.sh` | `scripts/version-policy.sh` | Shared policy parser/decider the scanner sources. Verbatim copy of the plugin's `hooks/lib/version-policy.sh`. |
| `scripts/worktree-env.sh` | `scripts/worktree-env.sh` | **Core for every profile** (pairs with `compose.yaml`). Sourced by `mise.toml` (`[env]._.source`): gives each Claude Code worktree a unique `COMPOSE_PROJECT_NAME` + a stable per-worktree host-port offset (`POSTGRES_PORT`, `WEB_PORT`, `DATABASE_URL`) so parallel agents don't collide on Docker/ports. Primary checkout = offset 0 (ports unchanged). Adapt the BASELINE block to the product's services. An **`infra`** repo with no local backing services may delete it together with `compose.yaml` and the `[env]._.source` line - permission, not substitution. (A `library`/`cli` may delete `compose.yaml` but should **keep** this file: `worktree-port-isolation` only reports `n/a` when the stack is `none`, which a Node/Python package never is, so deleting it there just makes every `/steer:setup sync` propose it back.) A **`workspace`** repo keeps it too - that is what gives the workspace's aggregated stack a Compose project name distinct from every member's standalone one. |
| `scripts/compose-port-check.sh` | `scripts/compose-port-check.sh` | **Core wherever `scripts/worktree-env.sh` ships.** Run by `docker:up` (`ws:docker:up` in a workspace) before `docker compose up`: fails early when another Compose project already publishes one of this stack's host ports, naming that project and how to pin this worktree's offset (`steer-worktree-offset` in its git dir, or `STEER_WORKTREE_OFFSET`). Fails open when docker or the compose file is unavailable, so compose reports its own error. Delete it with `compose.yaml`. |
| `scripts/ci-lib.sh` | `scripts/ci-lib.sh` | **Core for every profile.** Shared stack detection sourced by every `ci-*.sh` below (`steer_ci_has_node`, `..._python`, `..._tf`, `..._ansible`, `..._pulumi`) plus the GitHub annotation helpers, which degrade to plain prose off CI. Its predicates must stay in lockstep with the plugin's `hooks/lib/scope.sh` - CI and the always-on rules must agree on what stack a repo is. Kept byte-identical to the plugin's copy. |
| `scripts/ci-hygiene.sh` | `scripts/ci-hygiene.sh` | **Core for every profile.** One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: actionlint, zizmor over `.github` (workflow security, offline, fails on a high finding; a deliberate one is waived on its line with `# zizmor: ignore[<rule>] - <why>`), the actions lockfile (`steer_ci_actions_lock` in `ci-lib.sh`: `gh actions-lock --verify` in CI, where `ci.yml` passes `GH_TOKEN` and `STEER_CI_ACTIONS_LOCK=verify`; offline `--verify-local` locally when the extension is installed, else a notice), shellcheck over every tracked `*.sh`/`*.bash`, and the `scan-version-pins.sh` backstop. The only stage that runs in every repo regardless of stack. |
| `scripts/ci-deps.sh` | `scripts/ci-deps.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: `pnpm install` (frozen once a lockfile exists); a `depends` of `ci:typecheck` and `ci:test`. |
| `scripts/ci-lint.sh` | `scripts/ci-lint.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: Biome for Node, and for JavaScript or TypeScript tracked outside a Node workspace once a root `biome.json` exists (a `::notice::` names it unlinted until then, an error when `biome` is not installed); Ruff check + format for Python. A repo-owned lint step goes in a `mise.toml` task listed in the `depends` of `ci:lint`. |
| `scripts/ci-typecheck.sh` | `scripts/ci-typecheck.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: `pnpm run typecheck`; `uv run` of each Python checker the repo names (mypy, pyright, ty), failing a Python stack that names none; mypy checks the targets its config names, else the whole repo. |
| `scripts/ci-test.sh` | `scripts/ci-test.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: the test suites, plus the **test contract**: a detected stack whose packages define no real `test` script, or a pytest run that collects nothing (exit 5), FAILS - green must mean tests ran. |
| `scripts/ci-iac.sh` | `scripts/ci-iac.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers, over git's non-ignored files only: `tofu fmt -check` (skipped with a notice when `tofu` does not resolve at the repo root - an unpinned mise shim counts as not resolving) and pinned `ansible-lint`/`yamllint`. |
| `scripts/ci-image.sh` | `scripts/ci-image.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: `docker build` per `apps/*/Dockerfile` or root `Dockerfile`, then `trivy image` on each, failing on a HIGH/CRITICAL CVE that has a fix (waivers in `.trivyignore.yaml`, shared with `ci-security.sh`); no push, no credentials. Needs the `aqua:aquasecurity/trivy` tool. |
| `scripts/ci-security.sh` | `scripts/ci-security.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check (`ci:security`), invoked by its `mise.toml` task **and** by `.github/workflows/ci.yml`. Fails on **high or critical** findings: gitleaks over every commit reachable from `HEAD` (any repo, stack or not), Trivy over every lock and pip requirements file (production dependency CVEs that have a fix; a lock it cannot parse, `pdm.lock` or `bun.lockb`, fails the stage unless one it reads sits beside it) and Semgrep `p/default` at `ERROR` severity over the code, logging only each finding's rule id, path and line. Without a Node or Python stack it skips Semgrep with a `::notice::`, and Trivy too when the repo holds no lock or requirements file. Waivers: `.trivyignore.yaml` entries carry `statement` + `expired_at`; a code finding takes `# nosemgrep: <rule-id>` with a why-comment; a fake secret takes `gitleaks:allow` (or a `.gitleaks.toml` path allowlist), a rotated one no longer in the tree its `.gitleaksignore` fingerprint. Needs the `aqua:gitleaks/gitleaks` and `aqua:aquasecurity/trivy` tools plus the baseline `uv`: Semgrep runs through `uvx` at the exact version `STEER_SEMGREP_VERSION` in the script names, with its transitive deps bounded by the `STEER_SEMGREP_EXCLUDE_NEWER` date beside it, never as a mise `pipx:` tool; no account or token, so it runs on any GitHub plan. Adapt it when the product's toolchain differs. |
| `scripts/ci-coverage.sh` | `scripts/ci-coverage.sh` | **Core for every profile except `workspace`** (no application code; these stages belong to its members). One stage of the required `ci` check, invoked by the matching `ci:*` task in `mise.toml` **and** by `.github/workflows/ci.yml` - so the gate is defined once and `mise run ci` on a laptop is the same code CI runs. Self-detects its stack and no-ops with a `::notice::` when absent, so pruning `mise.toml` to the product's stack never orphans a `depends`. Adapt it when the product's toolchain differs. Covers: the changed-line gate (`diff-cover`, `COVERAGE_DIFF_MIN` default 80). Reads `STEER_CI_EVENT` / `STEER_CI_BASE_REF` / `STEER_CI_BEFORE` from the workflow; locally falls back to `STEER_CI_BASE` (default `origin/main`) and fails **open** when the base is unresolvable or no report exists. |
| `zensical.toml` | `zensical.toml` | **Core for every profile but `infra` and `workspace`, and skipped in a polyrepo member**, whose `spec/app/` lives in the workspace: a member also drops the `docs:build` / `docs:serve` tasks and `Dockerfile.node`'s docs stage. Builds the app guide (`spec/app/`, minus `runbooks/`) as static in-app help into the git-ignored `build/help/`; its `nav` is the help's reading order, so a page added, renamed or deleted changes it in the same PR. Resolve `[Product Name]`; in an OpenSpec repo set `docs_dir` to `openspec/steer/app`, where the guide lives; take the palette and logo from `DESIGN.md` once it has them. The product owns it. |
| `scripts/docs-build.sh` | `scripts/docs-build.sh` | **Core for every profile but `infra` and `workspace`, and skipped in a polyrepo member** (see `zensical.toml`). The `docs:build` (strict) and `docs:serve` tasks' body, and what `Dockerfile.node`'s docs stage runs, so its Zensical pin is the only one. Runs Zensical through `uvx` - python and uv are in every profile's never-prune baseline. |
| `scripts/docs-pdf.sh` | `scripts/docs-pdf.sh` | **Core for every profile but `workspace`.** The `docs:pdf` task's body: renders `ARCHITECTURE.md`, the architecture diagram, `infra/README.md`, the runbooks and the ADRs (from `openspec/steer/` in an OpenSpec repo) into `build/technical-docs.pdf` with pandoc + Typst and `merman-cli` for Mermaid - no browser (ARCHITECTURE-DIAGRAMS.md -> Technical docs PDF). `latest` or `production` edition, stamped with date and commit. The tools are pinned on the task. |
| `scripts/docs-pdf/filter.lua` | `scripts/docs-pdf/filter.lua` | The pandoc filter `docs-pdf.sh` runs: resolves each file's links and images, renders Mermaid. |
| `scripts/docs-pdf/merman.json` | `scripts/docs-pdf/merman.json` | merman-cli's Mermaid config (`er.minEntityWidth`, so long entity names do not wrap mid-word). |
| `scripts/docs-pdf/Inter-Regular.ttf` | `scripts/docs-pdf/Inter-Regular.ttf` | The one font diagram text is measured and outlined with, so every machine lays diagrams out the same. Binary; copy as-is. |
| `scripts/docs-pdf/Inter-LICENSE.txt` | `scripts/docs-pdf/Inter-LICENSE.txt` | The SIL Open Font License the font ships under; keep it beside the font. |
| `scripts/ci-spec.sh` | `scripts/ci-spec.sh` | **Core for every profile.** One stage of the required `ci` check (`ci:spec`): the **open-question contract** across `spec/vision.md`, each `spec/features/*/intent.md` and `spec/PRODUCTIONIZATION.md`. Fails on a bare `- [ ]` question under `## Open questions` (the retired format), an unfilled `<!-- steer:placeholder -->` seed in a feature past `draft` or beside real questions, a `### Q-NNN` block missing `status:`/`impact:` or with an unknown `required_before:` / malformed `created:`, and a blocking question still open at a gate its feature has already passed. The first two are what `/steer:setup sync` converts and removes. Also checks the **app guide's published pages** (`spec/app/` minus `runbooks/`; in an OpenSpec repo `openspec/steer/app/`, and nothing else): fails on an internal id (ADR id, `Q-NNN`, a tracker ref in `spec/tracker.md`'s `reference_format`, a `spec/` path) or a link out of the published tree, and gives a notice for a page still carrying template placeholder text. The SessionStart hook only advises and only in Claude Code; this is the gate for every contributor. No-ops with a `::notice::` when `spec/.version` is absent. |
| `scripts/spec-questions.sh` | `scripts/spec-questions.sh` | The open-question parser `ci-spec.sh` sources. Verbatim copy of the plugin's `hooks/lib/questions.sh`, so CI and the session hook agree on what a question is. Kept byte-identical to the plugin's copy. |
| `scripts/ci-changelog.sh` | `scripts/ci-changelog.sh` | **Core for every profile.** One stage of the required `ci` check (`ci:changelog`): a PR that changes **shipping** code must *add* a changelog fragment under `.changes/unreleased/`. The predicate is the inverse of a shipped-tree gate - everything counts except paths that reach no user (`spec/`, `openspec/`, `docs/`, `.github/`, `.claude/`, `.vscode/`, tests, Markdown anywhere, and the tooling this map installs: `mise.toml` and every `scripts/` and `policy/` file, by name); the script's `is_exempt` is the authoritative list. Editing an existing fragment does not satisfy it - that is amending someone else's pending entry. Fails too, before any exemption, while a pending fragment is one `changie` cannot read, naming each; when `changie` fails with no fragment at fault it notices and goes on. Passes, with no fragment, a QA fix into `release/*`, a merge-back whose every non-merge commit is already on `prod`, and a Dependabot bump, as its PR or as the push its merge makes. Fails a `hotfix/*` PR into `prod` that ships code without its own release cut. Resolves its base through `steer_ci_base()` in `ci-lib.sh` and fails **open** when no base is resolvable or `.changie.yaml` is absent. |
| `scripts/ci-promotion.sh` | `scripts/ci-promotion.sh` | **Core for every profile except `workspace`**, whatever the `production_gate`: the core `ci.yml` and `mise.toml` always call it, and it no-ops off a PR into `prod`. One stage of the required `ci` check (`ci:promotion`), invoked by its `mise.toml` task **and** by `.github/workflows/ci.yml`: a PR into `prod` must come from `release/vX.Y.Z` (or `release/<short-sha>`) or `hotfix/*`, and a release must contain `prod` (`git merge-base --is-ancestor`), so a hotfix or QA fix not yet merged back is never dropped. No-op on any other event or base. |
| `scripts/release-target.sh` | `scripts/release-target.sh` | **Only where `policy/delivery.yml` says `production_gate: prod-branch-pr`** (absent means that); never the `workspace` profile. Prints the branch the `release_hold` environment should run: the open `release/*` head of a PR into `prod`, else the default branch (`release_hold: none` -> always the default branch). Product deploy jobs call it and deploy only that branch (`infra/README.md` -> Release flow & promotion -> Deploy-job contract). Needs `GH_TOKEN` with `pull-requests: read`; **fails closed** - exits non-zero when the PR list fails or more than one release PR is open. |
| `scripts/merge-back.sh` | `scripts/merge-back.sh` | **Only where `policy/delivery.yml` says `production_gate: prod-branch-pr`** (absent means that); never the `workspace` profile. The logic `.github/workflows/merge-back.yml` runs: for each target that does not yet contain `prod`, pushes `merge-back/<pr>-to-<target>` at prod's merge commit and comments a link on the merged PR. Targets `main`, plus the open release branch for a hotfix. A push `GITHUB_TOKEN` is refused gets the manual command in the comment instead. Flags a revert for a human. |
| `scripts/promote.sh` | `scripts/promote.sh` | **Only where `policy/delivery.yml` says `production_gate: prod-branch-pr`** (absent means that); never the `workspace` profile. The deterministic half of `/steer:work promote`. `plan` fetches and prints `key=value` lines: one `state=` (ready, a release in QA, prod not merged back, an abandoned release, ...) with the pinned base commit, the version and why that bump. `cut --base <sha>` re-runs the plan there, cuts the changelog and marks the features it ships `live` in a temporary worktree, pushes `release/vX.Y.Z` and opens the Release PR into `prod`; it never merges, deploys, forces or deletes. `body <ref>` prints a Release PR body. The bump is `changie batch auto`, raised to major by a `!` or `BREAKING CHANGE:` commit since `prod`, and held at minor below `1.0.0` unless `--bump major`. Needs `git`, `gh` and `changie`. Every read that gates a cut fails closed, but for a feature's tracker issue: one it cannot read is a `warning=`. Reads the open questions through `scripts/spec-questions.sh`: a blocking one left on what ships stops the release. Byte-identical to the plugin's `scripts/promote.sh`, which the skill runs; this copy serves a host that ships only the skills, and a run by hand. |
| `scripts/changelog-new.mjs` | `scripts/changelog-new.mjs` | **Core for every profile that ships `changelog:new`.** The task's body: reads `--kind` / `--slug` / `--body` (as mise's `usage_*` variables) or the `KIND` / `SLUG` / `BODY` fallback, and spawns `changie new` with an argv array. A script rather than inline `sh`, because mise runs inline tasks through `cmd.exe` on Windows, where `${VAR:?}` and `\` continuations do not parse; Node is in every profile's baseline. Keep every scaffold task's inline `run` free of POSIX-only syntax (`tests/test_scaffold_mise_tasks.py` asserts it). |

## Spec spine (instantiate from `../spec/`)

The product-level spec artifacts live with the other spec templates in
`templates/spec/`, one home per content type:

| Template | Install as | Notes |
|---|---|---|
| `../spec/vision.md` | `spec/vision.md` | What/who/why/success + product-level `## Open questions`. |
| `../spec/users.md` | `spec/users.md` | Personas and jobs-to-be-done. |
| `../spec/glossary.md` | `spec/glossary.md` | Shared vocabulary. |
| `../spec/design-readme.md` | `spec/design/README.md` | What belongs in `spec/design/` - the design-export home, lifecycle, and brownfield notes. |
| `../spec/design-source.md` | `spec/design/source.md` | Product-level design-source provenance (Greenfield only). |
| `../spec/design-architecture-diagram.md` | `spec/design/architecture-diagram.md` | The living, global architecture diagram set - containers, data flow, deployment, data model (Mermaid by default; opt-in LikeC4) - that `ARCHITECTURE.md` links to. |
| `../spec/history-readme.md` | `spec/history/README.md` | **Action history** - the log's format doc: naming, immutability, and why the log is a directory. Entries are one file each at `spec/history/YYYY-MM-DD-HHMM-<slug>.md`, written on demand from `../spec/history-entry.md`; nothing is ever appended to a shared file, so concurrent PRs cannot conflict there. |
| `../spec/tracker.md` | `spec/tracker.md` | Which issue tracker this product uses + reference conventions. |
| `../spec/app-docs.md` | `spec/app/README.md` | **App guide** home page. The guide is one file per page, published as the product's in-app help (TRACEABILITY.md section 4); `README.md` links every page. |
| `../spec/app-roles.md` | `spec/app/roles.md` | App guide: who can do what. |
| `../spec/app-configuration.md` | `spec/app/configuration.md` | App guide: settings a user or admin can change. |
| `../spec/app-limitations.md` | `spec/app/limitations.md` | App guide: non-goals and current gaps. |
| `../spec/app-troubleshooting.md` | `spec/app/troubleshooting.md` | App guide: symptom, cause, what to do. |
| `../spec/app-release-notes.md` | `spec/app/release-notes.md` | App guide: what changed for the user, newest first. |
| `../spec/sources-readme.md` | `spec/sources/README.md` | What belongs in `spec/sources/` - the versioned home for recurring PO documents, maintained by `/steer:spec intake`. |
| `spec/features/.gitkeep` | `spec/features/.gitkeep` | Bundled so the dir survives the first commit; `/steer:spec-scaffold` populates it. |
| `spec/decisions/.gitkeep` | `spec/decisions/.gitkeep` | Bundled so the dir survives the first commit; `/steer:spec adr` populates it. |

Fourteen more `templates/spec/` templates also live there but are instantiated **on
demand** by their skills - not copied at bootstrap - so they are not in this
install map: `feature-intent.md` + `feature-contract.md` (`/steer:spec-scaffold`),
`adr.md` (`/steer:spec adr`), `build-status.md` + `productionization.md`
(`/steer:build`), `source-manifest.md` (`/steer:spec intake`),
`history-entry.md` (every change that logs an action-history entry),
`learning.md` (`/steer:work`, as `spec/learnings/<slug>.md` - no directory is
pre-seeded), `runbook.md` (any change that adds or alters a deployed
operation, per the Living documentation routing, as
`spec/app/runbooks/<slug>.md` - none until the product is deployed),
`app-workflow.md` (the change that documents a workflow, as
`spec/app/workflows/<slug>.md`), `app-runbooks-readme.md` (with the first
runbook, as `spec/app/runbooks/README.md` - the runbook index and the
Environments table), `spike.md` (`/steer:work spike`, as the git-ignored
`spikes/<slug>/SPIKE.md` - local only, never committed), and the two polyrepo
markers (`/steer:setup init` / `/steer:setup adopt`) - `product.md` -> `spec/PRODUCT.md` for a
**member** and `workspace.yml` -> `spec/workspace.yml` for the **workspace**. Their
presence is the `has-product-pointer` / `has-workspace-manifest` trait, so a
single-repo product must never get either. Both live under `spec/` because the
manifest is product-level truth (which repos the product is made of), the same
reason the rest of the spine does.

**A polyrepo member's spine is deliberately partial.** A member installs the Core
map *minus* the product-level artifacts - no `vision.md`, `users.md`,
`glossary.md`, `spec/history/`, `spec/app/`, `spec/features/`, `spec/tracker.md`, or
`spec/sources/README.md`;
those live once, in the workspace (`HOUSEKEEPING.md` forbids creating
`spec/sources/` or `spec/reference/` in a member). It keeps `spec/decisions/`, `spec/design/`, and
gains `spec/PRODUCT.md`. `steer_spine_state` detects that pointer and validates a
member against the reduced `STEER_SPINE_REQUIRED_MEMBER` set (`hooks/lib/spine.sh`),
so such a repo reports `managed`, **not** `damaged`. `/steer:setup sync` and
`/steer:setup doctor` still establish the role via `steer_polyrepo_role`
(`hooks/lib/scope.sh`) before touching `/spec`: a missing product-level file in a
member is by design and must never be "repaired" - reinstalling it recreates the
split-brain spine the topology removes.

## GitHub templates (instantiate from `../github/`)

All GitHub templates live in one home, `templates/github/`. The installable
ones are listed here; the agent-authored issue **bodies**
(`../github/issue-bodies/*.md`) are **not** installed - they are read by the
plugin at runtime (`/steer:work issues`, `/steer:audit spec`, `/steer:audit`) to
author issue bodies that satisfy the contract in `reference/ISSUE-SCHEMA.md`.
The YAML Issue **Forms** below are the human capture UI; the two are different
artifacts for different runtimes (see `reference/ISSUE-SCHEMA.md`). The optional
gh-aw agentic workflow under `../github/agentic/` (e.g. `triage.md`) is **not
installed** by `/steer:setup init` or `/steer:setup adopt` - opt in deliberately per the docs
(GitHub -> "Agentic workflows (gh aw)"). Likewise `policy/automation.yml`
(`loops: true`) is **not** bootstrapped - `/steer:work drive` writes it when the
dev approves an unattended run in-session. It is the marker that puts rule
`53-autonomous-loops` into the repo's always-on context, so a repo pays for the
rule only when someone asks for a loop and says yes. The Copilot coding-agent setup workflow
`../github/workflows/copilot-setup-steps.yml` is **not** auto-installed either -
it is opt-in per repo (install it only when the team uses the GitHub-side Copilot
coding agent), even though its install path is listed below for when you do.
The release button `../github/workflows/promote.yml` is opt-in the same way:
install it only when the team asks for it and has the GitHub App it needs.

**Name the default branch.** A trigger takes no expression, so `ci.yml`,
`ci-workspace.yml` and `release.yml` name `main` in their `push:` trigger. Where
the repo's default branch has another name (`gh repo view --json
defaultBranchRef --jq .defaultBranchRef.name`), write it there in place of
`main`, or a push to it runs no CI and publishes no release. The rest of each
workflow reads the name from GitHub.

**Lock every workflow you install or change.** The shipped workflows reference
actions by exact `vX.Y.Z` tag. The commit each tag runs is recorded in
`.github/workflows/actions.lock`, which the repo generates: it is never shipped
and never hand-edited. After writing or changing any file under
`.github/workflows/`, run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/lock-workflows.sh"`
from the repo root and commit the lockfile in the same commit as the workflows.
List the locked commits it prints in the PR, since they are the code CI will run.
It locks every workflow in the repo, the team's own included, since CI's verify
step fails on any workflow left unlocked. It also narrows partial tags (`@v4` ->
`@v4.2.1`) and turns full-SHA pins into the tag at their commit where it finds
one, dropping the line's trailing comment. Show those rewrites and keep them, since the runner
refuses a SHA pin restored after the lock run; put back a dropped
`# zizmor: ignore[...]`. **If it fails,
do not commit the workflow files**: leave them out and say why - `gh` missing or
not signed in, or a local `./` action that uses remote actions (the dev chooses
`--migrate-local-actions` or `--ignore-local-actions`; never choose for them) -
and that `/steer:setup sync` installs them once the helper runs. An unlocked
workflow runs whatever its tags point at, and fails the `ci:hygiene` lockfile
check.

| Template | Install as | Notes |
|---|---|---|
| `../github/workflows/ci-workspace.yml` | `.github/workflows/ci.yml` | **workspace only**, in place of the core `ci.yml`: the `ci` job runs `mise run ws:ci:hygiene` and `ws:ci:spec` (every workspace task is `ws:`-prefixed), and `dependabot-auto-merge` is the core job verbatim; a fix to either belongs in both files. |
| `../github/workflows/ci.yml` | `.github/workflows/ci.yml` | CI: always-on stack-agnostic hygiene + auto-detected stack checks (Node/Python); a detected stack with no tests fails. On a push to `main` its `docs-pdf` job (not a required check) renders the technical docs PDF with `mise run docs:pdf` and keeps it as the run's artifact. Its last job, `dependabot-auto-merge`, is the documented exception to the human-review gate: it merges a Dependabot **patch/minor** PR once `ci` passed on that exact head in the same run, and only when every commit on the PR is Dependabot's. No approval and no repo-wide grant; a repo whose protection requires a review keeps the human, and **majors are left for a human** too. See scaffold `README.md` -> branch-protection. **Merging into a `ci.yml` other workflows call (`on: workflow_call`):** a spliced job that declares `permissions:` - `dependabot-auto-merge` does - must be granted by every in-repo caller job too, in the same diff, or flagged as operational drift in the PR; GitHub fails a narrower caller at startup, before the job's `if` (repair: `CAPABILITIES.md` -> dependency-automation). |
| `../github/actionlint.yaml` | `.github/actionlint.yaml` | actionlint config, read automatically by the `ci:hygiene` stage. Declares `ubuntu-26.04` - the label the bundled workflows run on - because actionlint's built-in runner list predates it; drop the entry once an actionlint release knows the label. Add any self-hosted runner labels the repo uses here. |
| `../github/zizmor.yml` | `.github/zizmor.yml` | zizmor config, read automatically by the `ci:hygiene` stage. Accepts an exact `vX.Y.Z` tag as a pin, because `actions.lock` records the commit it runs; without it every `uses:` is a high finding. If the repo has its own `zizmor.yml`, add this policy to it instead. |
| `../github/dependabot.yml` | `.github/dependabot.yml` | Dependabot config - `github-actions` ecosystem live; `npm`/`pip`/`docker`/`terraform` blocks commented out for `/steer:setup init`/`/steer:setup adopt` to uncomment per detected stack (`terraform` is the `infra` profile's). Groups version and security updates into one PR each per ecosystem, holds each release for a 7-day `cooldown`, and `ignore`s majors (deferred to a `policy/versions.yml` decision). |
| `../github/workflows/release.yml` | `.github/workflows/release.yml` | **Release publishing.** When a push adds a changelog version file (`.changes/*.md`) to the branch production runs from - `prod` under `production_gate: prod-branch-pr` (the default), else `main` - it tags `vX.Y.Z` on that commit and publishes a GitHub Release: the version's changelog entries, then GitHub's generated PR list. Its `docs-pdf` job then renders the production edition of the technical docs PDF (`mise run docs:pdf production`) and attaches it to that Release, also on a re-run for a Release that already exists; in a repo with no `docs:pdf` task, such as a workspace, it says so and passes. Idempotent: a released version is skipped. Uses only `GITHUB_TOKEN` (`contents: write`), so it works on any plan; a tag it creates does not trigger other workflows, so deploys stay keyed to the branch push. |
| `../github/workflows/merge-back.yml` | `.github/workflows/merge-back.yml` | **Release and hotfix merge-back.** **Only where `policy/delivery.yml` says `production_gate: prod-branch-pr`** (absent means that); never the `workspace` profile. When a `release/*` or `hotfix/*` PR from this repo merges into `prod`, runs `scripts/merge-back.sh`, which pushes `merge-back/<pr>-to-main` at prod's tip (for a hotfix during QA, one for the open release branch too) and comments a link; a dev opens the PR and merges it with **Create a merge commit**, never squash, so the next release contains `prod`. Uses `GITHUB_TOKEN` (`contents: write`, `pull-requests: write`) and never opens the PR itself: that would need "Allow GitHub Actions to create and approve pull requests", which also lets any workflow approve a PR. Opt-in: a GitHub App token in `GH_TOKEN` plus `MERGE_BACK_OPEN_PR: "true"` opens it automatically. |
| `../github/workflows/promote.yml` | `.github/workflows/promote.yml` | **Opt-in, never auto-installed: the release cut as a button.** Only where `production_gate` is `prod-branch-pr`. A `workflow_dispatch` run (Actions -> Promote to prod -> Run workflow, from the default branch) that runs `scripts/promote.sh` with no agent: `plan` with the read-only `GITHUB_TOKEN`, written to the job summary with what a human does next, then - only when the plan says a release is ready - `cut` with a GitHub App token, which pushes `release/vX.Y.Z` and opens the Release PR into `prod`. It never merges or deploys; a run that stops on a state is red, and "nothing to promote" is green. Inputs: `bump` (`auto` by default), `no_version` and `base` (a default-branch commit; empty is its tip). **Needs a GitHub App** installed on the repo with Contents and Pull requests write: its client ID in the `RELEASE_APP_CLIENT_ID` variable, its private key in the `RELEASE_APP_PRIVATE_KEY` secret. `GITHUB_TOKEN` cannot stand in - a branch it pushes starts no workflow run, so the Release PR would get no `ci` - and "Allow GitHub Actions to create and approve pull requests" stays off. The Release PR's author is the App, so whoever ran the workflow may be one of its approvers; the run comments who that was. Once it is installed, `/steer:work promote` dispatches it (`promote.sh dispatch`) instead of cutting in the session, for the same reason - except under `--allow-unprotected`, or on the asker's explicit yes when the App is not set up. Anyone with write access can run it, as anyone with write access can run `/steer:work promote`. Install it with `scripts/promote.sh`, and lock it (below). |
| `../github/workflows/claude.yml` | `.github/workflows/claude.yml` | `@claude` mention workflow; **loads the `steer` plugin in CI** (via the action's `plugins`/`plugin_marketplaces` inputs) so in-CI Claude runs under the same standards as local. Needs the `ANTHROPIC_API_KEY` secret; the marketplace repo is public, so the plugin clone is anonymous and needs no credential - see scaffold `README.md` -> GitHub Actions secrets. |
| `../github/copilot-instructions.md` | `.github/copilot-instructions.md` | **GitHub Copilot standards fallback (cloud agent + code review).** The org standards as Copilot's static custom-instructions file. On the Copilot CLI, the GitHub Copilot app (which runs on the CLI) and in VS Code the **plugin's SessionStart hook injects the live rules** every session (the plugin update is the whole upgrade path there) unless this file already matches the plugin version, in which case the hook injects only the path-scoped rules this file leaves out, so the rest are not loaded twice; so this file exists for the Copilot surfaces that load no plugins - the cloud coding agent and Copilot code review - and as a safety net where the hook cannot run. Read natively by every Copilot surface. **Generated** from `plugins/steer/rules/` (via `mise run gen:copilot`); **fully steer-managed - overwrite on refresh, never hand-edit** (put repo-specific Copilot guidance in a separate `*.instructions.md`). Harmless for Claude-only repos. Refresh after a plugin update with **`/steer:setup sync`** (the `agent-surface-current` capability re-copies it verbatim); `/steer:setup init` installs it but stops on an already-initialized repo, so it is not the refresh path. |
| `../agents/skills/steer-*/**` | `.agents/skills/steer-*/**` | **Cross-tool skill surface.** The real steer skills in the open [Agent Skills](https://agentskills.io) format, discovered natively from `.agents/skills/` by GitHub Copilot (CLI, VS Code, JetBrains, cloud coding agent), Cursor, Gemini CLI and Codex - surfaced as `/steer-<skill>` slash-commands. Copilot code review is not among them: it reads skills only from `.github/skills`, so it gets the standards from `.github/copilot-instructions.md` alone. Replaces the retired `.github/prompts/*.prompt.md` intent capsules, which carried only a skill's purpose and pointed at a procedure the reader could not open. **Generated** from `plugins/steer/skills/` (via `mise run gen:copilot`); **fully steer-managed - overwrite on refresh, never hand-edit**. Harmless for Claude-only repos (Claude Code loads its skills from the plugin, not from here). Refresh after a plugin update with **`/steer:setup sync`** (the `agent-surface-current` capability re-copies it verbatim); `/steer:setup init` installs it but stops on an already-initialized repo, so it is not the refresh path. |
| `../agents/agents-pointer.md` | `AGENTS.md` (a marked block) | **Codex & co. standards pointer.** Codex, Cursor and Gemini CLI read `AGENTS.md`, not `.github/copilot-instructions.md`, so this short block tells them to read that file plus `CLAUDE.md` and how to invoke the `.agents/skills/` tree. Every Copilot surface reads `AGENTS.md` too, and so does Claude Code - when no `CLAUDE.md` exists, or when `CLAUDE.md` imports it with an `@AGENTS.md` line, which init and adopt add when the file already has team content (`CAPABILITIES.md` -> `agents-md-imported`). The block therefore tells an agent whose context already holds the injected standards not to read them again, and to invoke `/steer:<skill>` where it exists. A pointer, not the ruleset: Codex truncates `AGENTS.md` at 32 KiB, and a copy would double-load. **Steer owns only the block between its `steer-agents-pointer` markers** - append it to an existing `AGENTS.md`, create the file if absent, and never touch the team's content outside it. Refresh after a plugin update with **`/steer:setup sync`** (`agent-surface-current` replaces the block verbatim). |
| `../github/agents/*.agent.md` | `.github/agents/*.agent.md` | **GitHub Copilot custom-agent surface (VS Code).** One custom agent per steer subagent - currently `steer-reviewer`, the read-only reviewer `/steer-audit` and `/steer-work --reviewed` delegate to - selectable in the Copilot Chat agent picker. The VS Code analog of the Claude plugin's `agents/`. **Generated** from `plugins/steer/agents/` (via `mise run gen:copilot`); **fully steer-managed - overwrite on refresh, never hand-edit**. Refresh after a plugin update with **`/steer:setup sync`** (the `agent-surface-current` capability re-copies it verbatim). Harmless for Claude-only repos. |
| `../github/instructions/*.instructions.md` | `.github/instructions/*.instructions.md` | **GitHub Copilot path-scoped instructions.** Standards for a specific area (currently the infra/IaC stack rule) carrying an `applyTo` glob so Copilot loads them only when working on matching files - the Copilot analog of the Claude SessionStart hook's `inject-when` trait gating. **Generated** from the correspondingly-scoped `plugins/steer/rules/` (via `mise run gen:copilot`), which are therefore **excluded from the flat `copilot-instructions.md`** to avoid double-loading; **fully steer-managed - overwrite on refresh, never hand-edit** (repo-specific Copilot guidance goes in a *separate* `*.instructions.md` you own). Refresh after a plugin update with **`/steer:setup sync`** (the `agent-surface-current` capability re-copies it verbatim). Harmless for repos with no matching files. |
| `../github/workflows/copilot-setup-steps.yml` | `.github/workflows/copilot-setup-steps.yml` | **GitHub Copilot coding-agent environment setup.** Boots the mise toolchain + `dev:setup` so the cloud coding agent (assign an issue -> it opens a PR) runs steer repos under the pinned versions. The job **must** stay named `copilot-setup-steps`. Opt-in: install only for repos that use the coding agent; MCP + firewall for the agent are configured in repo Settings -> Copilot -> Coding agent (not in-repo). Adapt/remove `dev:setup` for a `library`/`cli`. Fits steer's autonomous-loop rules - the agent opens draft PRs and never merges. |
| `../github/pull_request_template.md` | `.github/pull_request_template.md` | Carries the spec-sync, **drift-gate**, and living-docs checklists. |
| `../github/ISSUE_TEMPLATE/*` | `.github/ISSUE_TEMPLATE/*` | PO-friendly YAML Issue Forms - feature, bug, product-question, improvement (+ `config.yml`). Set the GitHub Issue **Type** (`Feature`/`Bug`/`Task`) and carry `source:*`/`needs:*` labels - run `/steer:work issues bootstrap-labels` so those labels exist (GitHub silently drops a form label that doesn't), done automatically by `/steer:setup init` and `/steer:setup adopt`. Used when GitHub Issues is the tracker; harmless otherwise. `config.yml` ships its contact link **commented out** (no org-specific URL) - offer to enable it and point it at the team's discussions/chat during init/adopt. |

## Profile overlays

A managed repo has a **profile** that decides which stack-specific extras the
bootstrap lays down on top of the universal core (mise pinning, the `/spec`
spine, CI hygiene - installed for *every* profile). The profile is recorded as a
machine-readable marker on the product `CLAUDE.md`'s `## Profile` section -
`<!-- steer:profile=app -->` (or `infra` / `service` / `library` / `cli` /
`workspace`), sibling of the `## Delivery mode` marker. **Absent marker -> `app`** (back-compat:
every repo predating profiles was an app monorepo). `/steer:setup init` and
`/steer:setup adopt` detect, confirm, and stamp it; `/steer:setup sync` back-fills `=app`
when missing. Rules do **not** read this marker - always-on rules self-gate on
filesystem *traits* (`has-apps` / `has-compose` / `has-infra` / `has-iac`), so a
repo's rule context always matches what is actually on disk.

The bootstrap applies up to **three additive layers** - each later layer only
*adds* files, never removes (the inverse of the old "install everything, then
omit" model):

- **Layer 0 - Core** (the Install map above): installed for **every** profile.
- **Layer 1 - Node baseline** (`profiles/_node/`): installed for Node-stack
  profiles (`app` / `service` / `library` / `cli`); **skipped for `infra`**, and
  skipped for a Python-only product (use `pyproject.toml`/Ruff instead).
- **Layer 2 - Profile extras** (`profiles/<profile>/`): the recommended
  structure for that project type.

Every Node profile is a **pnpm workspace** (monorepo-by-default) - `library` and
`cli` get `pnpm-workspace.yaml` + `packages/` too, not only `app`/`service`.

### Layer 1 - Node baseline (`profiles/_node/`)

| Bundled path | Install as | Notes |
|---|---|---|
| `profiles/_node/package.json` | `package.json` | Root workspace scripts. The skill adapts per profile (`library`: publishable, drop `private`; `cli`: add `bin`). |
| `profiles/_node/pnpm-workspace.yaml` | `pnpm-workspace.yaml` | Workspace globs + **catalog** (centralized dependency versions). |
| `profiles/_node/biome.json` | `biome.json` | Lint + format - org house style (width 100, double quotes, semicolons as-needed). A repo with a root `biome.jsonc` keeps that file: reconcile into it, never add a `biome.json` beside it. Python-only products use Ruff via `pyproject.toml` instead. |
| `profiles/_node/configs/*` | `configs/*` | Shared tooling config (base tsconfig). |
| `profiles/_node/packages/README.md` | `packages/README.md` | What belongs in `/packages`. |

### Layer 2 - Profile extras (`profiles/<profile>/`)

| Bundled path | Install as | Profile - notes |
|---|---|---|
| `profiles/app/apps/README.md` | `apps/README.md` | **app** - what belongs in `/apps`. |
| `profiles/app/DESIGN.md` | `DESIGN.md` | **app** - visual-identity stub. **Never overwrite** a populated or `/steer:setup adopt`-reverse-engineered `DESIGN.md`. |
| `profiles/app/claude/launch.json` | `.claude/launch.json` | **app** - Claude Desktop **Code tab** preview-server config (preview pane + auto-verify screenshots). Ships one `web` config running `pnpm dev` on port 3000 (`autoPort` on for parallel worktree sessions). `pnpm dev` is the sanctioned Node-only run command (rule 15) - it delegates to the app's own `dev` script (e.g. `apps/web`), so the preview is a no-op until `/steer:setup init` has scaffolded the first app. Assumes `mise run dev:setup` has brought services/DB up first. Repoint at `mise run dev` (and add a second `configuration`) once the repo goes polyglot and uncomments the mise `[tasks.dev]` fan-out. Convenience only - the Code tab auto-detects a config when this is absent; schema is pre-stable (`version 0.0.1`), so no gate enforces it. **Never overwrite** a repo's existing `launch.json`. |
| `profiles/service/apps/README.md` | `apps/README.md` | **service**. |
| `profiles/infra/mise.toml` | `mise.toml` (repo root) | **infra** - **replaces** core mise (tofu/terragrunt/ansible/uv + the `node` runtime + `compose`/worktree wiring + the core's `ci:*`/`check`/`ci` tasks verbatim, which `ci.yml` runs by name). Skip Layer 1; adapt `ARCHITECTURE.md`/README. CI auto-detects `*.tf`/Ansible and runs `tofu fmt`/`ansible-lint`. |
| `profiles/workspace/README.md` | `README.md` | **workspace** - **replaces** the core README: this repo hosts the spine and no application code, plus the `ws:*` quickstart. The member manifest itself is a spec artifact, installed from `../spec/workspace.yml` (see "Spec spine" above), not a Layer-2 file. |
| `profiles/workspace/mise.toml` | `mise.toml` (repo root) | **workspace** - **replaces** core mise. Drops pnpm/biome (no code here), keeps the agent-runtime baseline + `convert:doc` (PO documents land at the spine host), and adds the `ws:*` member tasks, including `ws:dev` (boots the members' services; the dev-server half needs monorepo mode plus one `depends` entry per member) and `ws:docker:*` (the aggregated stack). **Every task here is `ws:`-prefixed** and must stay that way: this file is an ancestor config in every member cloned inside the workspace, so an unprefixed name shadows any member that does not define it - an unprefixed `dev` made `mise run dev` in a member boot the whole product, and an unprefixed `docker:clean` in a compose-less member dropped every member's volumes (`convert:doc` is the one exception - its `run` command is identical to the core scaffold's, which is what `check_standards.py` asserts and all that has to match; the descriptions differ). Because this file **replaces** core mise, the always-on rules' `docker:up` / `docker:clean` are `ws:docker:up` / `ws:docker:clean` here - rule `15-commands` says every workspace task is `ws:`-prefixed, as does `.worktreeinclude`. The `monorepo_root` / `[monorepo]` blocks ship **commented out** above `[settings]` - uncomment in place once members are cloned (`monorepo_root` is a **top-level** key; under `[settings]` mise rejects it as an unknown field and monorepo mode never turns on), listing `config_roots` explicitly (auto-discovery is deprecated upstream) and keeping the commented `[monorepo].lockfile = false` - per-member locks keep members buildable standalone (mise 2026.7.0+). |
| `profiles/workspace/compose.yaml` | `compose.yaml` | **workspace** - **replaces** core compose. Declares **no services**: it composes each member's compose file with `include:` so one `mise run ws:dev` boots every member's services. Ships fully commented - `/steer:setup init` resolves one entry per member that has a compose file, or the file is deleted along with the `ws:docker:*`/`ws:dev` tasks if no member runs services. |
| `profiles/workspace/gitignore` | merge into `.gitignore` | **workspace** - the member checkout dirs (one anchored line per member `path:`) plus the generated `*.code-workspace`. Merge additively with `scripts/scaffold_reconcile.py`; this is what keeps a member's code out of the workspace's history. |
| `profiles/workspace/scripts/ws.sh` | `scripts/ws.sh` | **workspace** - the member driver behind the `ws:*` tasks (`clone`/`sync`/`status`/`code`/`list`/`check`/`preflight`). `check` and `preflight` have no `mise` task wrapper - invoke them as `sh scripts/ws.sh <cmd>`; `preflight` (can the aggregated stack boot from *here*? it separates "manifest unresolved" from "member checkout absent") is what `ws:docker:up` guards on. Shipped into the repo, not run from the plugin, so `mise run ws:clone` works for a teammate with no Claude Code (same reasoning as `scripts/scan-version-pins.sh`). Reads `spec/workspace.yml` as the one source of truth; `sync` is fetch + fast-forward only and never rewrites a member's history. |

`library` and `cli` add **no** Layer-2 files - they are Core + Node baseline,
with the skill adapting `package.json` only. A monorepo that *also* has a nested
`/infra` dir stays profile `app` and gets the infra rule fragment + infra CI
automatically because `/infra` exists (trait, not marker) - it does not become
profile `infra`.

## Deliberately not bundled

- **A starter app** (the old template's `apps/web` + `packages/core`): the
  plugin-driven bootstrap scaffolds the *real* first app for the chosen stack
  instead of shipping a placeholder to delete. `pnpm dev` / `db:migrate` /
  `db:seed` no-op harmlessly until that app exists.
- **Workspace lockfiles** (`pnpm-lock.yaml` / `uv.lock`): generated and
  committed once the real workspace exists (a bundled one would be stale).
- **`/infra` `.hcl`/`.tf` files**: each product provisions when ready -
  `infra/README.md` carries the layout.
- **A Claude Code `.mcp.json`** (GitHub + context7 MCP servers): these ship with
  the **plugin itself** (`plugins/steer/.claude-plugin/mcp.json`), so every repo that enables
  steer in **Claude Code** gets them centrally and they refresh on `/plugin update` -
  no per-repo copy to scaffold, drift, or reconcile. A repo may still add its
  *own* project `.mcp.json` for product-specific servers; it merges additively with
  the plugin's. (Copilot/VS Code does **not** read that file - it gets the same
  servers via the scaffolded `.vscode/mcp.json` in Layer 0 above.)
