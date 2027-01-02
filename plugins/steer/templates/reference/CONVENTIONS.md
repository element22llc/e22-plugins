# Conventions

Cross-cutting conventions for product repos. The always-on rules keep
only pointers; this is the full prose, loaded on demand via `/steer:reference conventions`.

## Org packs - which defaults reach this repo

The house stack, the useful-commands rule and the deployed secret-store default
are the **e22 org pack**, not universal law. A repo declares its pack in
`policy/org.yml`:

```yaml
pack: e22   # any other value drops the pack
```

`pack: e22` is also what an **absent** file means, so a repo bootstrapped before
packs existed keeps exactly what it had. On any other value the session receives
only the vendor-neutral core: the patterns rule states each pattern as a
principle with no product named, and secrets handling says "the declared store"
rather than naming one. Adopting a different stack is still an ADR - the pack
decides which defaults are *delivered*, not whether a choice needs recording.

## Versioning policy

Default to **current stable** versions of all tools, runtimes, frameworks, and
libraries.

- When setting up a new product, pin to the current stable release of each tool
  unless the org has approved a specific baseline.
- When adding a dependency, prefer the current stable major/minor.
- When suggesting a library or framework, check what the current stable version
  is rather than relying on training-data memory.
- Avoid prerelease, beta, or canary versions unless there is a specific reason.
  Note the reason in the relevant ADR or commit message.
- Dependency upgrades are routine work, but they should still be reviewed like
  any other change.
- For existing products, upgrade intentionally and verify with CI and the
  non-prod environment before production.

Before writing **any** pinned version (Docker image tag, base image, runtime,
engines field), verify what current stable is **in this session** - check the
registry, [endoflife.date](https://endoflife.date), or the official site. Treat
training-data memory of versions as stale by default: the failure mode is being
*confidently* wrong, not unsure, so "ask when unsure" is not enough. If you
cannot verify, say so and ask the dev. Do not guess.

### Enforcement: the version-pin floor

The rule above - verify and pin **current stable**, live, in-session - is how you
*choose* a version. The plugin backs it with a mechanical **EOL floor** so a stale
major never slips through when that live check didn't happen. The floor is a
deterministic, version-controlled policy file (`policy/versions.yml`): a per-product
`minimum_supported` major plus an explicit `denied` list, enforced **with no network
call and no `jq`** so it is reproducible and never fails open for lack of a tool.

It is enforced in two places against that one file:

- a `PreToolUse` hook (`hooks/check-version-pins.sh`) on the write path, and
- a CI scanner (`scripts/scan-version-pins.sh`) over committed config - the
  backstop for pins the hook can't see (Bash-mediated writes, etc.).

For common images (`postgres:`, `node:`, `python:`, `redis:`, `valkey:`, `nginx:`,
`mysql:`, `mariadb:`, `mongo:`), a pin **below the floor or in the denied list is
denied**; anything at or above the floor is allowed. The CI scanner also **warns**
on an allowed pin whose upstream end of life is past or within six months, from
the dates in `policy/eol.yml`. It never fails on one: a verdict that depends on
today's date must not turn an unchanged commit red. A tag floating on the newest
major (`redis:8`) draws no warning. There is **no advisory "behind the target"
tier** - what to pin is the live rule's job, not the floor's, so neither file
carries a `recommended` value that could silently rot.

- **The plugin default floor is refreshed upstream, not your copy.** A scheduled
  workflow in the plugin repo is the *only* thing that consults endoflife.date:
  weekly it raises any plugin-default floor that has fallen behind to the lowest
  cycle still supported upstream, and refreshes `policy/eol.yml`, through a
  **human-reviewed PR**. Enforcement never makes that call. A repo's own
  `policy/versions.yml` takes precedence over the plugin default and is seeded
  once, so it moves only when the product raises it in a reviewed change. A floor
  may be deliberately *stricter* than upstream EOL - the refresh only ever raises,
  never lowers. `policy/eol.yml` holds facts, not choices: `/steer:setup sync`
  replaces it, so never edit it.
- **Deliberate older pins are allowed** (deploy-target/RDS parity, Node LTS
  policy): append `# steer:allow-pin <reason>` (legacy alias:
  `# pin-ok: <reason>`) on the same line as the pin; enforcement then passes it,
  without a warning. Docker accepts no comment after a `FROM`, so there the marker
  stands alone on the line above and covers that one pin.
  The reason names what the pin waits for (`RDS is on 16 until the Q3 upgrade`),
  and it is the whole record - a pin is one line to bump, so it takes no ADR.
- **Major-only tags float the minor** - `postgres:18` only compares the major;
  `python:3.11` compares at maj.min granularity.
- **Unknown products and ambiguity fail open** - a product not in the policy, or
  anything the scanner can't statically resolve (a pin behind `${VAR}`), is not
  flagged. The floor enforces the common path; it doesn't replace the rule.
- Markdown/text files are exempt; prose legitimately mentions old versions.
- The scanner (`scripts/scan-version-pins.sh`) is read-only: it never executes
  repo content, follows no symlinks, skips `.git`, dependency trees and build
  output, and its diagnostics print only the matched token and its location,
  never surrounding file content. Inside a git work tree it reads only tracked
  and untracked-but-not-ignored files, so third-party files in a vendored dir
  are excluded by git-ignoring the dir, not by editing the verbatim script;
  submodule and nested-repo contents are not scanned. Outside git it walks the
  tree.
- **Tool versions inside CI `run:` blocks are pinned exactly** (`uvx <tool>@<ver>`,
  `npx <pkg>@<ver>`). An unpinned call runs whatever the registry holds at run
  time - unreviewed code, and a new lint rule reds an unrelated PR - and
  Dependabot does not see versions inside `run:`, so these are bumped
  deliberately, in a reviewed change.

### Toolchain: `latest` in config, pinned in the lockfile

The toolchain (language runtimes, CLI tools) is managed with **mise**. The
template's `mise.toml` files set every tool to `latest` on purpose - so the
template never carries stale version numbers that someone has to hand-maintain.

Reproducibility comes from the **lockfile**, not from the `mise.toml` value:

- `[settings] lockfile = true` is enabled, so `mise install` creates and keeps
  `mise.lock` (one per config dir: root and `infra/`). The template ships **no**
  lock: the first `mise install` writes one with a URL and checksum for every
  platform mise builds for - `linux-x64`, which CI needs, included - not only
  the machine it ran on. The `min_version` floor guarantees a mise that does
  this.
- **Commit `mise.lock`.** It is the real pin - CI (`mise-action` installs
  `--locked` whenever a lock exists) and every developer machine install from
  it, so they always agree. `latest` in `mise.toml` only decides what resolves
  the next time the lock moves. This is the "pin on adoption" step; it has not
  happened until the lockfiles are committed.
- **Adding a tool:** `mise install` adds it for every platform and leaves the
  other entries alone; commit that additive diff. A tool with per-platform
  binaries (`aqua:`, core) gets `platforms.*` tables; `npm:`, `pipx:`, `cargo:`
  and `go:` tools never do. Prefer a backend with release binaries
  (`aqua:`, core); a `pipx:` tool can demand a lockfile format upgrade
  (`mise lock --upgrade`), which rewrites every entry - run a Python CLI through
  pinned `uvx --exclude-newer <date> --from <pkg>==X.Y.Z` instead (the date
  bounds its transitive deps), as `scripts/ci-security.sh` does for Semgrep.
- **Bumping:** run `mise upgrade` to move the lock forward, review the diff like
  any other change, and - for infra tools - validate in non-prod before prod.

**Backends must be cross-platform (macOS + Linux).** The mise registry's
default backend for a tool is not always usable on every platform - e.g. plain
`pnpm` resolves to `aqua:pnpm/pnpm`, which has no valid macOS asset; managed repos
pin `"npm:pnpm"` explicitly instead. When adding a tool to `mise.toml`, choose
a backend whose binaries exist for both macOS (devs) and Linux (CI), and verify
`mise install` succeeds before committing.

This keeps the "default to current stable" rule above (you resolve `latest` once,
at adoption) without leaving an unpinned `latest` in any active product.
mise setup steps are in the product README.

**Shell activation & PATH precedence.** Commands assume mise is activated in
the shell, with `mise activate` sourced **after** any other version manager
(nvm/asdf/volta/fnm) in the rc file - whichever loads last wins PATH, and mise
must win or bare `pnpm`/`node` silently run a global version instead of the
pinned one. Diagnostics: "tool not found" usually means mise isn't activated; a
*wrong or old* version usually means it's shadowed. Either way run
`/steer:setup doctor` - it flags a shadowed runtime and names the conflicting
manager.

### Lockfiles are maintained, never bypassed

This applies to **every** lockfile in the repo, not just mise's:

- `mise.lock` (toolchain), `pnpm-lock.yaml` (Node workspaces), `uv.lock`
  (Python), `.terraform.lock.hcl` (infra providers),
  `.github/workflows/actions.lock` (GitHub Actions) - all are **committed and
  kept in sync** with their config file as part of the change that touches it.
  Adding/removing a dependency or tool without the matching lockfile diff is an
  incomplete change.
- **Never delete or `.gitignore` a lockfile to make an error go away.** Fix the
  resolution problem, or regenerate the lock with the owning tool
  (`mise install` / `mise upgrade`, `pnpm install`, `uv lock`, `tofu init`).
- Lockfile-only diffs deserve the same review as code: an unexplained large
  lockfile change is a smell, not noise. The scaffold `.gitattributes` marks
  them `-diff` so generated churn stays collapsed in review; expand it when the
  change is the lockfile.
- **`actions.lock` is regenerated, never hand-edited.** After adding or
  changing a `uses:`, run `gh actions-lock` (`scripts/lock-workflows.sh` from the
  plugin installs the pinned extension) and commit the lockfile with the
  workflow. It locks every workflow in the repo, narrows a partial tag
  (`@v4` -> `@v4.2.1`) and turns a full-SHA pin into the tag at its commit
  where it finds one, dropping the line's comment. Keep those rewrites, since a restored SHA pin
  has no lockfile entry and `--verify` does not catch it; put back a dropped
  `# zizmor: ignore[...]`. A run that fails at startup with no job log - "This
  run likely failed because of a workflow file issue" - usually means an action
  is missing from the lockfile; the `ci:hygiene` lockfile check cannot report it
  when the broken workflow is `ci.yml` itself. Keep it out of the `-diff` set:
  a changed commit in it is new code your CI will run.
- **pnpm's `minimumReleaseAge` guard stays on.** pnpm 11 refuses packages
  published in the last 24 h by default. A plain `pnpm install` self-heals
  (resolves aged transitives and adds too-fresh *direct* deps to
  `minimumReleaseAgeExclude`), but a lockfile generated by an older or stray
  pnpm that pinned fresh versions hard-fails with
  `ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION` - regenerate it under the mise-pinned
  pnpm (`mise exec --no-deps -- pnpm install --lockfile-only`); never set
  `minimumReleaseAge: 0`.

### Standard mise tasks

Every product repo - an **app / service** or **infra** repo that holds code -
exposes the same task vocabulary via `[tasks]` in the root `mise.toml`, so one
muscle memory works across all managed repos. A **workspace** (polyrepo spine)
repo is the exception: it holds no code, so it has no `dev:setup` and no linters,
and its tasks are `ws:`-prefixed - see `POLYREPO.md`. Everything in this section
describes the code-bearing profiles:

- **`mise run dev:setup`** - the one-command local environment. **Idempotent**:
  safe to rerun anytime. It starts the Compose services (`docker compose up -d
  --wait`), applies database migrations, and seeds local dev data. The ordering
  is **declared** (`dev:setup` -> `db:seed` -> `db:migrate` -> `docker:up` via
  `depends`), not a hand-written command list - see *Declaring task ordering*.
- **`mise run docker:up` / `docker:down`** - just the backing services.
- **`mise run db:migrate` / `db:seed`** - just the database steps. In Node repos
  these fan out with `pnpm --recursive --if-present run ...`, so each app/package
  owns its own `db:migrate`/`db:seed` script and packages without one are
  skipped; Python repos call `uv run ...` instead.
- **`mise run docs:build` / `docs:serve`** - the app guide built as static
  in-app help into `build/help/`, or previewed while you write it
  (`/steer:reference traceability` section 4).
- **`mise run pre-commit`** - the sub-second commit gate: hygiene + lint, no
  typecheck and no tests. `/steer:init` and `/steer:adopt` wire it to
  `.git/hooks/pre-commit` with `mise generate git-pre-commit
  --task=pre-commit --write` (a workspace's task is `ws:pre-commit`).
  `.git/hooks/` is **not versioned**, so this is
  per-clone state, not a committed file: a teammate's fresh clone has no hook
  until they run that command or `/steer:sync`. Linked worktrees share the
  primary checkout's hooks, so `claude --worktree` needs nothing extra. It stays
  deliberately thin - its job is to stop a lint failure before it costs a CI
  run, not to be a second `ci`. `git commit --no-verify` bypasses it; CI does not.
- **`mise run check`** - the fast gate: hygiene (actionlint, zizmor, shellcheck,
  version-pin policy), lint/format, typecheck. No containers, no coverage. Run
  it before every commit.
- **`mise run ci`** - the full gate: everything the required `ci` status check
  runs (`check` plus tests, IaC checks, the image build, and the changed-line
  coverage gate). Run it before push / PR.

  These two are **not a re-implementation of CI** - `.github/workflows/ci.yml`
  invokes the very same `ci:*` tasks, whose logic lives in `scripts/ci-*.sh`, so
  the gate is defined once and cannot drift between a laptop and a runner. That
  is also what makes a repo verifiable when no runner is available at all (an
  org out of Actions minutes, an air-gapped checkout): `mise run ci` is the
  whole check, not an approximation of it. Each leaf task detects its own stack
  and no-ops with a notice when it is absent, so pruning this file to the
  product's stack never leaves a `depends` pointing at a task you deleted.

mise is the single task **entry surface**, not the single home. The split:

- **Environment/orchestration tasks live in `mise.toml`** - they orchestrate
  tooling **outside** the workspace (Docker, the DB), which mise already owns,
  and are **polyglot**: `mise run dev:setup` works identically in a Python (uv)
  product with no root `package.json` workflow.
- **App-level scripts stay in `package.json`** (`dev`, `build`, `test`,
  `typecheck` fanning out across workspace packages) - pnpm owns that fan-out.
  Don't relocate them into mise. When you want them discoverable from one place,
  add a thin mise task that **delegates** (`run = "pnpm build"`), rather than
  moving the logic - so `mise tasks` lists the whole repo's vocabulary while pnpm
  still owns the workspace graph.

The delegation is **one-way**. A mise task may wrap a `package.json` script; a
`package.json` script must **never** wrap a mise task or shell out to a non-Node
toolchain (`uv`/Python), and **no task is defined in both files**. `package.json`
owns the Node workspace graph and nothing else.

**Polyglot app (Node web + Python `apps/api`).** When the sanctioned API split
exists (a Python `apps/api` alongside the Node `apps/web` - see the `apps/`
README, recorded as an ADR), the backend is **outside** the pnpm workspace, so by
the rule above it is an **orchestration task in `mise.toml`**, run with `uv run` -
never a root-`package.json` script. Compose the two long-running servers with a
mise `dev` task that fans out over `dev:*` in parallel (mise runs `depends`
concurrently; bump `--jobs` if you have more than four). The root `package.json`
carries no `dev:api`, no `uv`, and no `concurrently` cross-stack runner:

```toml
# mise.toml - mise is the polyglot entry point; web stays in package.json
[tasks."dev:web"]
run = "pnpm --filter web dev"
[tasks."dev:api"]
run = "uv run uvicorn app.main:app --reload --port ${API_PORT:-8000}"
[tasks.dev]
description = "Run the full app locally (web + api)"
depends = ["dev:*"]
```

```jsonc
// apps/web/package.json - Node app script lives with its package, no uv, no api task
{ "scripts": { "dev": "next dev" } }
```

`mise run dev` is the one command; `dev:web` delegates into pnpm, `dev:api` runs
uv directly. Nothing is duplicated and no `pnpm` <-> `mise` loop can form.

The template ships these tasks wired to the default stack (Postgres in
`compose.yaml`, migrate/seed fan-out). **Adapt them to the product during
`/steer:init`** - wire real migrate/seed commands, add services, swap pnpm for uv,
or delete the docker/db tasks if the product has no backing services - and keep
`dev:setup` green as the stack evolves: in a code-bearing repo, a fresh clone plus
`mise install && mise run dev:setup` must always produce a working local
environment. (A workspace spine has no `dev:setup` to keep green; its equivalent
is `ws:clone` + each member's own setup.)

### Declaring task ordering

Order tasks with **declared dependencies**, never a manual
`run = ["mise run a", "mise run b"]` chain (a chain hides the graph, re-runs
steps already satisfied, and doesn't fail fast):

```toml
[tasks."docker:up"]
run = "docker compose up -d --wait"

[tasks."db:migrate"]
depends = ["docker:up"]
run = "pnpm --recursive --if-present run db:migrate"

[tasks."db:seed"]
depends = ["db:migrate"]

[tasks."dev:setup"]
depends = ["db:seed"]
```

- **`depends`** - dependencies run **before** the task, in dependency order;
  a failed dependency aborts the task. Put the ordering on each task so it is
  intrinsic, and have the umbrella task (`dev:setup`) depend on the terminal step.
- **`depends_post`** - runs **after** the task; use for teardown/cleanup
  (e.g. a `docker:clean` that should follow an integration-test task).
- **`wait_for`** - soft ordering: "run after X *if* X is also scheduled this
  run, but don't trigger X." Niche; reach for `depends` first.

### Auto-installing workspace dependencies

Don't hand-roll an `install` task. The scaffold declares mise **`[deps]`
providers** that install workspace deps automatically before any `mise run` /
`mise x`:

```toml
[settings]
experimental = true        # [deps] auto-install is gated experimental in mise

[deps.pnpm]
auto = true
[deps.uv]
auto = true
```

- Each provider is **content-hashed against its lockfile** and runs **only when
  stale**, and is active **only when both configured and its lockfile exists** -
  so a Node-only repo's `[deps.uv]` simply no-ops until a `uv.lock` appears (and
  vice versa). This is the "install no-op on unchanged" property for free.
- It rides on `experimental = true`. mise may change experimental behavior
  between releases; steer accepts that trade because the toolchain (mise
  included) is **pinned via `mise.lock`**, so the surface only moves on a
  deliberate `mise upgrade`.
- Escape hatch: `mise run --no-deps <task>` skips auto-install for one command.
- The same provider shape (`auto` / `depends` / `run` / `sources` / `outputs`)
  covers non-package-manager bootstrap too - e.g. the infra profile's commented
  `[deps.ansible-galaxy]` provider installs roles from `requirements.yml`.

### Skipping unchanged tasks (`sources` / `outputs`)

For tasks that **produce files** (codegen, asset/build steps) and aren't covered
by a `[deps]` provider, declare `sources` and `outputs` so mise skips the task
when nothing changed:

```toml
[tasks.codegen]
run = "pnpm gen"
sources = ["schema/**/*.graphql"]
outputs = ["src/generated/**/*.ts"]
```

- **`sources` alone** is enough for a step with no meaningful output file: mise
  records a marker after each **successful** run and skips while the sources are
  unchanged. A failed run records nothing, so a failing step is never skipped.
  The scaffold's `ci:deps` works this way - `ci:typecheck`, `ci:test` and
  `ci:coverage` each depend on it, and the install runs once per lockfile change.
- **Not on a gate.** Lint, typecheck and test read far more than any glob you
  would write; a missed input turns a real failure into a silent skip. Cache
  steps that produce something, never steps that judge something.
- `mise run --force <task>` ignores freshness for one run.

### One `mise run` per graph

mise resolves `depends` **once per invocation**: inside one `mise run`, a shared
dependency runs once; across two invocations it runs twice. That is why
`mise run ci` locally is cheaper than calling each `ci:*` task in turn, and why
the scaffold's CI workflow - one step per task, for readable logs - calls
`mise run --skip-deps ci:coverage`: the Test step already produced the reports,
and without the flag every PR would run the suite a second time. Use
`--skip-deps` only where an earlier step in the same job provably ran the
dependencies.

### Task arguments (`usage`)

A task that takes input declares it with a `usage` spec instead of an ad-hoc
environment variable or a positional `$1`. mise then parses, validates and
documents it - `mise run <task> --help` prints the spec:

```toml
[tasks."convert:doc"]
usage = 'arg "<file>" help="The document to convert"'
run = 'uvx --from "markitdown[all]" markitdown "{{usage.file}}"'
```

- **The trap:** once a task has a `usage` spec, mise **stops appending** CLI
  arguments to `run`. Every declared arg must appear in `run` as
  `{{usage.<name>}}`, or reach a script as the `usage_<name>` environment
  variable - `tests/test_scaffold_mise_tasks.py` asserts it for the scaffold.
- `flag "--kind <kind>" env="KIND"` accepts either the flag or the variable,
  which keeps an established `KIND=... mise run` form working. The script sees
  the flag as `usage_kind` and the variable as `KIND`; read both.
- Quote a `{{usage.*}}` value with double quotes - the inline shell is
  `cmd.exe` on Windows, where single quotes are not quoting.

### Guard rails: `min_version`, `timeout`, `mise tasks validate`

- **`min_version`** at the top of every root `mise.toml` - the scaffold's and
  each profile's, above `[settings]` - is the oldest mise that understands the file. An older binary
  then fails with "upgrade mise" instead of `unknown field: deps`. Raise it in
  the same change that adopts a newer mise feature, or when mise changes a
  format teammates share: from 2026.11.15 mise writes a `mise.lock` older
  releases cannot read, so that is the floor. CI's `mise-action` sets no
  `version:` and installs the newest mise, which reads every older format;
  pinning it would let a developer's newer lock break CI.
- **`timeout`** on a task that waits on something external (`docker:up`'s
  `--wait` on a health check) turns a hang - which an agent cannot see as
  one - into a failure with a message.
- **`mise tasks validate --errors-only`** runs inside `ci:hygiene`: it fails on a
  `depends` naming a task that no longer exists, a cycle, or a broken `usage`
  spec - the breakage pruning `mise.toml` to the product's stack can leave.

### Features steer deliberately does not use yet

Leave these out of the scaffold until they leave experimental or prove portable;
a product may adopt one with an ADR.

- **Task output cache** (`cache = { enabled = true }`, `--task-cache`),
  **`secrets`**, **`daemons`** and **`git::` / `oci::` task includes** - all
  experimental in mise.
- **Sandboxing** (`deny_net`, `deny_write`, ...) - unsupported on Windows.
- **`confirm`** - an agent or a hook runs without a TTY, where a confirm prompt
  fails the task; `docker:clean` must stay non-interactive.
- **`mise fmt --check`** as a gate - it reorders every existing file's keys.
- **`[monorepo]`** in an app repo - pnpm owns the Node workspace graph; the
  workspace profile is the one place monorepo mode applies.

### File tasks vs `scripts/`

mise can auto-discover **file tasks** - standalone executable scripts in a
task directory (default `mise-tasks/`), each a task named after the file with a
`#MISE description=...` header. This is an option when a task outgrows an inline
`run` string. steer keeps loose project helpers in **`scripts/`** (invoked from a
task's `run`, or via `${CLAUDE_PLUGIN_ROOT}` for plugin scripts); adopt
`mise-tasks/` deliberately if a repo prefers file tasks - don't move `scripts/`
wholesale.

## Commit messages

Write commit subjects in the [Conventional Commits](https://www.conventionalcommits.org/)
format. It is the org default because it makes history scannable, groups GitHub's
auto-generated "What's Changed" release notes cleanly, and reads consistently
across every managed repo - for the cost of a one-line convention with no tooling
to install. The always-on Commit-autonomy rule carries the condensed version;
this is the full shape.

```text
type(scope)!: short imperative summary

Optional body explaining the *why*, wrapped at ~72 cols.

BREAKING CHANGE: what broke and how to migrate.
Refs: #123
```

- **Subject line** - `type(scope): summary`. Imperative mood ("add", not "added"
  / "adds"), no trailing period, lower-case summary, keep it under ~72 chars. The
  `scope` is optional but encouraged: the area touched, in the repo's own
  vocabulary (`ci`, `docs`, `hooks`, a package or app name).
- **Types** - use the one that fits the change:
  - `feat` - a new user-facing capability (minor-level change).
  - `fix` - a bug fix (patch-level change).
  - `docs` - documentation only.
  - `refactor` - behavior-preserving code change (no feature, no fix).
  - `perf` - a change that improves performance.
  - `test` - adding or correcting tests only.
  - `build` - build system, dependencies, or packaging.
  - `ci` - CI/CD configuration and scripts.
  - `chore` - routine maintenance that doesn't fit above (e.g. a release commit).
  - `style` - formatting/whitespace only, no code meaning change.
  - `revert` - reverts a previous commit.
- **Breaking changes** - mark with a `!` before the colon (`feat!:`, `refactor!:`)
  **and/or** a `BREAKING CHANGE:` footer describing the break and the migration.
  Either signals a major-level change, and its changelog fragment is kind
  `Breaking` (see Changelog). The fragment sets the version; at a promotion,
  a breaking commit whose fragment is not `Breaking` still raises it to major.
- **Body & footers** - optional. Use the body for the *why* when it isn't obvious
  from the summary. Reference issues in a footer (`Refs: #123`, `Closes #123`);
  `Closes #N` on the merged commit auto-closes the issue (see Issue-first).

Deliberately **not** adopted:

- **No commit-lint gate.** The PR review is the gate, not each commit (see the
  Commit-autonomy rule), and commits are freely rewritable before a squash-merge -
  so a per-commit linter would gate the wrong thing and drag a Node/commit-lint
  dependency into every product repo. The convention is guidance, enforced by
  habit and review.
- **Commits are not the changelog.** The release changelog is **curated** - one
  fragment written deliberately per change, never derived by parsing commit
  types. Conventional Commits here buy readable history, not automated release
  notes. See Changelog below.

## Changelog

Every repo carries a **changelog**: `.changes/` holds the entries and
`CHANGELOG.md` is **generated** from them by `changie merge`, so never edit it by
hand - it does not even exist until the first cut. What you write is a
**fragment**: one YAML file per change under `.changes/unreleased/`.

```sh
mise run changelog:new --kind Fixed --slug vendor-search-timeout \
  --body='- **Fixed: vendor search no longer times out on large tenants.** ...'
```

`--body=` takes the `=` form because the value starts with `-`. The
`KIND` / `SLUG` / `BODY` environment variables still work in place of the flags,
and `mise run changelog:new --help` lists them.

For an entry longer than a shell variable comfortably carries, write the file
directly as `.changes/unreleased/<kind>-<YYYYMMDD>-<HHMM>-<slug>.yaml` with a
`body: |` block. The body carries its own `- ` bullet and `**Kind: ...**`
lead-in, so it reads identically in the fragment and in `CHANGELOG.md`; `kind`
is metadata driving the version bump and grouping, and is not rendered.

- **Pick the kind by what the reader must do.** `Breaking` when someone who
  uses the product, calls its API or operates it has to change something to
  keep working - a removed or renamed endpoint, field, flag or config key, a
  changed default, a dropped runtime - and the body says what to change.
  Otherwise `Added`, `Changed`, `Fixed`, `Security` or `Docs`.
- **Why fragments rather than one appended file.** Two PRs write two different
  paths, so a changelog merge conflict cannot happen. `spec/history/` is a
  directory for exactly this reason, and its README explains why the obvious
  alternative - git's `union` merge driver - is unsafe: union is *line*-based
  and splices multi-line entries together, silently dropping content with no
  conflict marker.
- **Why curated rather than generated from commits.** A commit subject is
  written for a reviewer reading a diff; a changelog entry is written for
  someone deciding whether to care. Deriving one from the other gives you neither.
  changie automates assembly and the version bump - never the prose.
- **Cutting a release.** Every profile versions with semver, `vX.Y.Z`:
  `changie batch auto && changie merge`, where each kind's `auto:` level picks
  the bump and the highest pending one wins: `Breaking` major, `Added` /
  `Changed` minor, `Fixed` / `Security` / `Docs` patch. Below `1.0.0` a
  breaking change is cut as a minor (`changie batch minor`), and `1.0.0` itself
  is a deliberate `changie batch major`. For an `app` / `service` the release moment is the **`prod`
  promotion** (see Deployment & environments): `scripts/promote.sh` picks the
  bump by those rules and makes the cut as a commit on the
  `release/vX.Y.Z` branch, and a production hotfix cuts `changie batch patch` in
  its own PR. Either way the cut reaches `main` through the merge-back, so
  between a release's cut and its merge-back `main` still lists the fragments
  that release consumed. Where production deploys from the default branch, a
  hotfix ships every fragment pending there, so it is cut like any release. A repo that cut date versions
  (`2026.9.15`) before keeps going from its last one - it is valid semver, so
  `auto` bumps it like any other.
- **Publishing is automatic.** `.github/workflows/release.yml` tags `vX.Y.Z`
  and publishes a GitHub Release when the cut reaches the branch production
  runs from (`prod` by default, else `main`); nobody runs `gh release create`.
- **CI enforces it.** `ci:changelog` fails a PR that changes shipping code
  without *adding* a fragment. Editing an existing fragment is amending someone
  else's pending entry, not recording yours. It also fails while any pending
  fragment is one changie cannot read (malformed YAML, an unknown `kind`), and
  names the file: the release would stop on it. Paths that ship nothing - `spec/`,
  `docs/`, `.github/`, test directories, colocated test files (`*.test.ts`,
  `*.spec.tsx`, `test_*.py`, ...), Markdown anywhere, and the tooling steer
  installs (`mise.toml`, its `policy/` files, its `scripts/`) - are exempt;
  `scripts/ci-changelog.sh` is the authoritative list. A Dependabot PR is exempt
  too, and so is the push its merge makes: it cannot carry a fragment, and
  auto-merge refuses a commit that is not Dependabot's. A `hotfix/*` PR into
  `prod` needs more than a fragment: it fails until it carries its own cut,
  because merging it is the release.

### Changelog vs. the other two logs

Three logs, three audiences - keep them distinct and none of them will rot:

| | Audience | Trigger | Answers |
|---|---|---|---|
| `CHANGELOG.md` | developers, integrators | every shipping change | *what changed* |
| `/spec/app/release-notes.md` | the PO and end users | a change a user would notice | *what it means for me* |
| `/spec/history/` | auditors, future maintainers | a ratified decision or notable event | *why we chose this* |

So: every behaviour change gets a **fragment**; a change a user would notice
*also* gets a plain-language line in the app guide. Most changes get one, not
both - a refactor is changelog-only, a copy change may be release-notes-only.
`/spec/history/` overlaps neither: an ordinary merged change writes no entry
there at all.

## Backend placement

For the UI web app, keep the backend **inside** the Next.js app - Route
Handlers (`app/api/**`), Server Actions, and server components / server-side
data fetching - rather than standing up a separate API app. This is the default
to keep the stack simple. Only split out a standalone `apps/api` when the
intent clearly warrants it: a non-web consumer, independent scaling/deploy
needs, or a different runtime. Switch to Python + FastAPI + PostgreSQL when the
project intent calls for it - data- or ML-heavy work, or a Python-ecosystem
dependency. Either split is a deliberate choice: record it as an ADR.

## Local services

Run backing services (PostgreSQL, Redis, etc.) with Docker Compose via a
committed `compose.yaml`, so local matches deployed:

- **Don't author `compose.yaml` from scratch** - start from the plugin's
  bundled scaffold one and adapt, so generated services can't reintroduce
  stale image majors (the version-pin hook enforces the common path; see
  Versioning policy -> Enforcement).
- **Do not substitute a different engine for local dev** (e.g. SQLite in place
  of PostgreSQL) - develop against the same database you deploy, or you'll ship
  behavior the real engine doesn't have.
- **Make published host ports overridable.** A PO or dev often has several
  products running at once, and every repo that hardcodes `"5432:5432"` collides
  on the second `docker compose up` (`Bind for 0.0.0.0:5432 failed: port is
  already allocated`). Bind through an env var with the canonical port as the
  default - `"${POSTGRES_PORT:-5432}:5432"` - and list that var in `.env.example`.
  A dev hitting a collision then moves the checkout's ports together: `echo 10 >
  "$(git rev-parse --git-dir)/steer-worktree-offset"` adds 10 to each, and to the
  one in `DATABASE_URL`, from the next `mise run`. Setting the port in `.env` does
  not: `scripts/worktree-env.sh` exports its own, and Compose prefers the
  environment to `.env`. Container-internal ports never move. The
  scaffold `compose.yaml` already does this for Postgres - keep the
  pattern when you add Redis, MinIO, or any other service. (Container, network,
  and volume *names* don't need this - Compose namespaces them per project
  directory automatically; only host port bindings collide.)
- `pnpm dev` / `uv run` assume the Compose services are up; the standard entry
  point is `mise run dev:setup` (see Standard mise tasks).
- **Never set `container_name` or a fixed host port in `compose.yaml`.** Parallel
  Claude Code worktrees of one repo are isolated by `scripts/worktree-env.sh`
  (sourced by `mise.toml`): each linked worktree gets its own `POSTGRES_PORT`
  offset and a unique `COMPOSE_PROJECT_NAME`, so two agents can run
  `mise run docker:up` side by side and `docker:clean` tears down only its own
  stack. A hardcoded name or port defeats that. The offset space is 89 slots
  (+10 ... +890) shared by every repo on the machine, so two worktrees can draw
  the same one; `docker:up` then stops before compose and names the project
  holding the port. Pin the worktree to a free offset in
  `$(git rev-parse --git-dir)/steer-worktree-offset` (per worktree, never copied
  by `.worktreeinclude`), or set `STEER_WORKTREE_OFFSET` for one run - never edit
  the shared script. Re-taking `worktree-env.sh` from a newer scaffold renames a *running*
  linked worktree's Compose stack - `docker compose -p <old-name> down -v`
  first, or its containers and volumes are orphaned.
- **`.worktreeinclude` lists only git-ignored, boot-critical files** (`.env*`,
  `.mise.local.toml`, `.claude/settings.local.json`) for Claude Code to copy
  into each `claude --worktree` (Orca reads the same file); committed files
  arrive via git refs and caches, virtualenvs and build output rebuild. The
  copied `.env` keeps its fixed `POSTGRES_PORT`; `worktree-env.sh` re-derives the
  per-worktree port on top, so there is no clash.
- **A worktree another tool manages needs that tool's teardown.** steer keys
  off the `.git` file's `gitdir:` pointer, so trust inheritance and
  `worktree-env.sh` work wherever the worktree lives - Orca's
  `~/orca/workspaces/<repo>/<name>` included. No tool tells steer a worktree is
  going away: Claude Code removes its own without raising `WorktreeRemove` (the
  primary checkout's session check then reports the stack left behind), and
  Orca, Conductor or a plain `git worktree remove` leave theirs running.
  `/steer:setup worktrees` checks a repo, installs the tool's hook (for Orca, an
  `orca.yaml` `scripts.archive` from `templates/worktrees/`) and sweeps the
  stacks deleted worktrees left behind.

## Native Claude Code delivery features

Claude Code ships its own delivery tools. Each one fits the standards as below.
Merge and deploy stay human-gated (rule `45-delivery`); `/steward` and `/ship`
need the precautions below to keep it that way.

- **`/batch`** splits one large change into 5-30 units. Each unit runs as a
  background subagent in its own worktree, which publishes its change. The
  batch takes **one umbrella issue**, not one per unit. Cut `batch/<slug>` off
  the default branch and push it. Then say in the `/batch` instruction that
  each unit opens its PR against `batch/<slug>` and references the umbrella
  with `Refs #N`, never `Closes`. The docs do not say which base a unit's PR
  targets, so check the first one. The unit PRs are siblings (rule
  `45-delivery`). The single `batch/<slug>` -> default PR closes the umbrella
  and carries the changelog fragment; `ci` runs on the unit PRs too, without
  asking them for one.
- **`/steward`** watches your own open PR from the session you type it in, for up
  to 7 days: it works on failing checks, merge conflicts and review comments,
  and pushes the fixes. It fits after `/steer:work` has opened the PR. Only the
  user can start it, so suggest it and never call it. It acts under your GitHub
  account, needs that branch to stay checked out, and does not start in plan
  mode, `bypassPermissions` or a background session.
  - **It can lead to a merge.** Claude Code blocks its direct merge commands
    only while it acts without a message from you, and resolving a thread can
    complete an armed auto-merge. Use it where the default branch requires
    another person's approval, and turn auto-merge off on that PR first.
  - **It takes no instructions on the command line.** A drift flag blocks merge
    until a human reviewer resolves it (rule `50-done`), so tell it to leave
    drift flags and product questions alone in the repo's
    `.claude/skills/steward/SKILL.md`.
  - Run it only where you trust everyone who can push to the branch or merge to
    its base: what they push can run on your machine with your credentials.
- **`/ship`** gets a change to an open PR, reviews it with `/code-review`, then
  starts the same watch, with the same limits. Only the user can start it. It
  does not replace `/steer:work`: it claims no issue, runs no code gate, and
  does not open a draft or fill in the repo's PR template. On a PR that is
  already open and reviewed, use `/steward`.
- **`/autofix-pr`** starts a cloud session that watches the current branch's
  PR and pushes fixes for CI failures and review comments. It fits pr-flow
  because it only pushes to the PR branch. The docs describe no merge step, so
  treat it as a tool that does not merge. It posts its review-thread replies
  under your GitHub account. A drift flag blocks merge until a human reviewer
  resolves it (rule `50-done`), so leave flags out of its scope:
  `/autofix-pr fix CI failures and code review comments; leave drift flags and
  product questions to me`. It needs the Claude GitHub App on the repo and
  does not react to merge conflicts.
- **Plan mode** produces an acceptable plan for a Behavioral change (rule
  `80-change-class`). Leave `plansDirectory` unset. A plan file is a working
  note, like a chat summary. Its decisions go into `intent.md`, `contract.md`
  or an ADR, and a plan worth sharing goes in the issue or the PR description.
  If a team wants plan files beside the code, point `plansDirectory` at a
  git-ignored path. A committed plan becomes a second, unreviewed source of
  truth.
- **Worktrees.** `claude --worktree "#<n>"` takes a **pull request**, not an
  issue. It fetches that PR's head into `.claude/worktrees/pr-<n>` so you can
  review or fix the PR. To start an issue, run `/steer:work start #N` in any
  worktree. It cuts `issue/<n>-<slug>` from the default branch and writes the
  work marker, even when the worktree opened on a `worktree-<name>` branch.
  `--worktree` and subagent worktrees (`isolation: worktree`) branch from the
  default branch unless `worktree.baseRef` is `head`. That default already
  satisfies rule `45-delivery`'s "off the default branch", so leave
  `worktree.baseRef` unset. Trust inheritance, the port offset and the
  teardown gap in Local services above apply to every one of these worktrees.

## Internal monorepo layout

Code lives at the repo root in three top-level directories:

- **`/apps`** - deployable applications. Each app is independently buildable and
  deployable, with its own deploy target - confirm it per app. A deployable app
  carries a `Dockerfile`, which CI builds when present.
- **`/packages`** - shared libraries consumed by apps or other packages. Not
  independently deployed.
- **`/configs`** - shared tooling configuration (lint, base tsconfig, formatter,
  test presets) referenced by apps and packages.

A single product repo may hold multiple apps and packages. The org stays
polyrepo *across* products (SOC2 isolation); the monorepo is internal to this
one product.

An app-profile monorepo keeps its IaC tools in `infra/mise.toml`, not the root
toolchain, so the root `ci` workflow runs `tofu fmt` only when the *root* pins
tofu; otherwise that step skips with a notice rather than failing the required
check, and `/infra` is validated from its own toolchain.

## Workspace tooling

These are the **default biases**, not mandates - lean toward them, and if a
project warrants a different tool, record the choice as an ADR under
`/spec/decisions`. `mise` still pins the underlying runtimes regardless of which
package manager you use.

- **Node.js -> [pnpm](https://pnpm.io).** Use pnpm for installs and for workspaces
  (`pnpm-workspace.yaml`) across `/apps` and `/packages`. Prefer it over npm or
  yarn; don't mix lockfiles in one repo. Dependency versions are centralized in
  the pnpm `catalog:` and referenced as `"catalog:"` from each `package.json`, so
  every app and package shares one version and a bump happens in one place
  (exact versions stay pinned in `pnpm-lock.yaml`). pnpm gates dependency build
  scripts behind `allowBuilds`: a dependency that legitimately needs its
  postinstall (esbuild via tsx, linking its native binary) must be listed there
  or `pnpm install` fails with `ERR_PNPM_IGNORED_BUILDS`.

  **Why pnpm over npm or yarn.** Three properties the standards lean on:
  - **Strict `node_modules`.** A package resolves only the dependencies it
    declares, never a sibling's hoisted one, so an undeclared import fails
    locally instead of in a clean environment - the "every import resolves to a
    declared dependency" baseline, enforced by the layout. npm's flat tree lets
    that phantom dependency work until it doesn't.
  - **Workspaces without a second tool.** `pnpm-workspace.yaml`, `catalog:` and
    `--recursive --filter` cover the monorepo layout natively; npm has no
    catalog, and Yarn's Plug'n'Play mode trades the same strictness for tooling
    compatibility.
  - **Supply-chain defaults on.** Dependency build scripts are off unless listed
    (`allowBuilds`), and `minimumReleaseAge` holds back fresh releases - the
    guards above, on by default rather than configured per repo.

  A content-addressed store makes installs fast and cheap on disk; that is a
  benefit, not the reason.
- **Python -> [uv](https://docs.astral.sh/uv/).** Use uv for environments,
  dependency resolution, and locking (`uv add`, `uv sync`, `uv run`). Prefer it
  over pip/Poetry/pip-tools.

Layered task runners (turbo, nx) remain a per-project call - record them in an
ADR if adopted.

### Editor & IDE

**[Visual Studio Code](https://code.visualstudio.com/) is the default editor.**
A default bias, not a mandate - use whatever editor you're productive in - but
the *shared, committed* workspace config targets VS Code, and that's where the
team's setup is documented and kept in sync.

- **Workspace config is committed, in `.vscode/`.** `extensions.json` lists the
  recommended extensions (VS Code prompts contributors to install them on first
  open); `settings.json` carries shared editor defaults (Biome as the
  format-on-save formatter, so the editor matches `pnpm format` / CI). Both ship
  in the plugin's bundled scaffold and install during `/steer:init` -
  per-user overrides go in a git-ignored `.vscode/settings.local.json`, never in
  the committed file. `.vscode/mcp.json` is committed too: Copilot in VS Code
  does not read the plugin's MCP config, so this per-repo file is how a Copilot
  teammate gets the same MCP servers. The rest of `.vscode/` stays ignored.
- **Prefer in-editor extensions over standalone apps for adjacent activities.**
  Lean on VS Code's extension ecosystem to keep day-to-day work in one place
  rather than juggling separate tools - for example **database access** (browse
  and query the PostgreSQL instance from the editor), Tailwind IntelliSense,
  Terraform/HCL for `/infra`, GitHub Actions authoring, ShellCheck, and `.env`
  ergonomics. Each recommended extension maps to a tool already in the stack, so
  the list stays aligned with the toolchain (e.g. Biome, not ESLint/Prettier).
- **Keep `extensions.json` aligned with the stack.** When the stack gains a tool,
  add the matching extension (and drop ones for tools you remove) so a fresh
  clone's "recommended extensions" prompt reflects the real toolchain. The
  Python path (Ruff, Python) is recommended only once you enable Python in
  `mise.toml`.

Database access through an editor extension is for **browsing and ad-hoc
queries** during development - application data access still goes through the ORM
(Drizzle/SQLAlchemy), parameterized and migration-tracked (see Baseline
patterns). The extension is a window onto the same local Compose database, not a
second access path in the app.

### Linting & formatting

One linter+formatter per language, installed via mise (single fast binaries, so
they fit the lockfile model above):

- **Node / TypeScript -> [Biome](https://biomejs.dev).** One tool for both lint
  and format. Prefer it over ESLint + Prettier; don't run them alongside Biome.
  Init per workspace with `biome init`, then `biome check` (lint) and
  `biome format`. Pinned in the root `mise.toml`. JavaScript in a repo with no
  Node workspace (a Python app's static files) is linted once a root
  `biome.json` is committed; until then `ci:lint` reports it as unlinted.
- **Python -> [Ruff](https://docs.astral.sh/ruff/).** One tool for both lint
  (`ruff check`) and format (`ruff format`). Prefer it over Flake8 / Black /
  isort. Uncomment `ruff` in the root `mise.toml` for Python products.

These are the defaults, not mandates - swap one only with an ADR under
`/spec/decisions`. Wire them into the CI `lint` step (see
`.github/workflows/ci.yml`) once the stack exists so a green `ci` enforces them.
A lint step the scaffold does not run goes in a repo-owned `mise.toml` task
listed in the `depends` of `ci:lint`: sync splices additively, so it survives,
and CI runs it through `mise run ci:lint`.

### Testing

One test runner per language:

- **Node / TypeScript -> [Vitest](https://vitest.dev).** Use it for unit and
  integration tests across `/apps` and `/packages`; run with `pnpm test`. Prefer
  it over Jest; don't run both in one repo.
- **Python -> [pytest](https://docs.pytest.org/).** Run with `uv run pytest`.

The "tests in the same PR" rule is in the always-on Testing rules. CI deliberately
has **no test-file-name gate**: a filename check cannot tell a real test from an
empty one. Test presence is enforced by "stack detected but no test contract ->
fail", the Definition of Done, and review.

#### What earns a test

A test exists to catch a broken promise, so tests follow the promises, not the
lines. Each rule in the owning `contract.md`, or each acceptance criterion where
there is no contract, is proven **once** - its boundaries and error paths
included - at the lowest level that can prove it through a public entry point:
an exported domain function, a server function or route, a rendered component.
Never through a private helper.

- **Domain logic** (a calculation, a parser, a state machine) -> a unit test of
  its module, with no mocks.
- **A rule about stored data** (a constraint, a tenant boundary, a transaction)
  -> an integration test against the real engine, not a mocked query layer.
- **A pass-through layer gets no test file of its own.** A handler that
  validates, authorizes and forwards is proven by the test of the rule it
  serves. The one exception is access: the denied path is tested at every
  entry point.
- **Mock only what leaves the process** - the network, the clock, randomness, a
  third party. A test that mocks a module of the same repo only to assert it
  was called restates the implementation: it fails on a refactor and passes on
  a bug. The denied path above is the other way round - refused, and nothing
  called - and always earns its place.
- **One level per rule.** A rule an integration test proves is not proven again
  in a unit test and a third time in the browser. End-to-end tests cover the
  few journeys that cross the whole stack, not each rule.
- **Not tested:** framework behavior, generated code, static configuration and
  copy, and what the type checker already rejects.

**A regression test is for a defect that landed.** A defect that reached the
default branch escaped every test the suite had, so its fix adds the test that
would have caught it. A defect caught before its change lands - a review
finding, a red check, a QA pass on the branch - never regressed anything: the
fix corrects or extends the tests the change already carries, and earns a new
test only when it exposes a rule none of them proves.

**Pruning is upkeep, not weakening.** The Testing rule forbids removing a test
*because it fails*. A test that restates the implementation, repeats a rule
proven at another level, or cannot fail on any plausible bug is removed in a PR
that names it and says why. A suite that only grows makes every later change
pay for tests that protect nothing.

#### Security scanning

`ci:security` blocks the required check on **high and critical** findings:

- **Secrets** - gitleaks over every commit reachable from `HEAD`, in every
  repo. It reads git history, not the working tree, so a git-ignored `.env` never fails a local run, and a
  secret committed then deleted still fails: it is compromised, so rotate it.
  This is the secret gate on every plan; GitHub secret scanning on a private
  repo needs the paid Secret Protection add-on.
- **Dependencies** - Trivy reads `pnpm-lock.yaml` and `uv.lock` (production
  dependencies), skipping every dir git ignores, so a vendored tool's manifest
  is not read as the repo's own; a repo with its own Trivy skip list (a
  `trivy.yaml`, `TRIVY_CONFIG` or `TRIVY_SKIP_DIRS`) keeps a full scan. A CVE
  with no fixed version yet does not block: it stays a Dependabot alert until a
  fix exists.
- **No dependency file is passed over in silence.** Trivy picks a file by its
  exact name, so the stage names every other pip requirements file for it
  (`requirements-prod.txt`, `requirements.lock`, `requirements/base.txt`). One
  whose own name says development (`dev`, `test`, `docs`, `lint`, `local`, ...)
  stays out, and a notice lists it. A lock Trivy has no parser for (`pdm.lock`,
  `bun.lockb`) fails the stage until a lock it reads sits beside it. A repo with
  its own Trivy `file-patterns` keeps them, and then names these files itself.
- **Code** - Semgrep's `p/default` rules at `ERROR` (high) severity. The log
  shows each finding's rule id, path and line only, never the matched source,
  and only the number of its scan errors (syntax errors, timeouts);
  run Semgrep locally to see the match.
- Code is scanned only with a Node or Python stack. Dependencies are scanned
  there, and wherever the repo holds a lock or requirements file.
- **Images** - `ci:image` builds every `apps/*/Dockerfile` (and a root
  `Dockerfile`) and runs `trivy image` on the result: the base image's OS
  packages and bundled tools, which no lockfile names. Same threshold, same
  fixable-only rule, same `.trivyignore.yaml`. The Dockerfile templates keep
  it green: the runtime stage applies Debian's security updates, which
  official base images trail, and deletes what never runs in production (npm
  and Node's C headers, pip).
- **Waivers are the exceptions register.** A dependency finding is waived in
  `.trivyignore.yaml` with a `statement` (why) and an `expired_at` date, so it
  comes back for review on its own; a code finding by `# nosemgrep: <rule-id>`
  with a why-comment; a workflow finding (zizmor, in `ci:hygiene`) by
  `# zizmor: ignore[<rule>] - <why>` on its line. A deliberate fake secret (a test fixture) takes a trailing
  `gitleaks:allow` comment on its line, or - in a file with no comments, like
  JSON - a path in a `.gitleaks.toml` `[[allowlists]]` block beside
  `[extend] useDefault = true`. A rotated secret no longer in the tree takes its
  fingerprint in `.gitleaksignore`; a fingerprint names its commit, so a squash
  merge re-commits a line still in the tree under a new one. All of them land
  through a reviewed PR, which is the approval.
- **Not here:** IaC misconfiguration, and CVEs disclosed after an image
  shipped. A deployed image ages while its code does not change: the registry
  rescans it continuously, with an explicit monitoring window and findings
  routed to alerting (the scaffold's `infra/README.md` -> Vulnerability
  scanning, or an infra repo's own README), and a
  finding means rebuild and redeploy.

#### Coverage

Coverage is a **signal to find untested behavior, not a target** - see the always-on
Testing rule. Measure it every run and keep it visible; gate only the lines a PR
**changes**, never a global percentage.

One coverage tool per language, emitting a standard report:

- **Node / TypeScript -> Vitest `--coverage`** (`@vitest/coverage-v8`). Run
  `pnpm test -- --coverage`; emits `coverage/lcov.info`.
- **Python -> [`pytest-cov`](https://pytest-cov.readthedocs.io/).** Run
  `uv run pytest --cov --cov-report=xml`; emits `coverage.xml`.
- **Changed-line regression -> [`diff-cover`](https://github.com/Bachmann1234/diff_cover).**
  Language-agnostic: it consumes `lcov.info` / `coverage.xml`, compares against the
  base branch, and fails when too little of the **changed** code is exercised
  ("cover what you touch"). CI wires this into the test step; there is deliberately
  **no** global `--cov-fail-under` gate. The changed-line run also fires on a
  **push to `main`**: that is the solo-trunk Definition-of-Done floor, where no PR
  gated the lines. In pr-flow the PR already did, and re-gating the post-merge
  push would wedge `main`, so the push run is skipped there.

**No global floor.** A percentage the whole repo or a whole package must reach
(`thresholds` in a Vitest config, Jest's `coverageThreshold`, coverage.py's
`fail_under`, pytest-cov's `--cov-fail-under`) turns the signal into a target.
An agent that loops until its checks are green reaches the number with whatever
test moves it, and a floor set just under today's figure makes every new line
owe one. `/steer:audit code` and `/steer:setup sync` report a floor they find
and never edit it. A team that wants one says what it protects in a
why-comment directly above the threshold - in the product `CLAUDE.md` where
the file takes no comments (`package.json`) - and the report then names it as
kept. A floor an existing ADR records reads as kept too.

### Auth & error tracking

- **Auth -> [Better Auth](https://better-auth.com/)** for the Node/Next.js stack.
  Auth is a high-risk area - record an ADR and vet the plan before wiring it
  in (rule `60-high-risk`).
- **Error tracking -> [Sentry](https://sentry.io)** for error capture on both
  frontend and backend. Keep DSNs and auth tokens in encrypted config at rest -
  SSM Parameter Store `SecureString` by default (cheaper), Secrets Manager when
  you need rotation / cross-account / large values - never commit them.

## Deployment & environments

A repo declares its own delivery model in `policy/delivery.yml`, and the always-on
"Deployment & environments" rule follows that file. What follows is the **org
default** that file is seeded with, and the rationale for its shape - not a
requirement on a repo that delivers differently. Full operational detail lives in
the scaffold's [`infra/README.md`](../scaffold/infra/README.md).

The fields map onto this shape directly: `environments: [non-prod, prod]`,
`deploy_on_merge: non-prod`, `production_gate: prod-branch-pr`,
`release_hold: non-prod`, `review_apps: true`, `observability: [sentry]`.
Change a value and the rule follows it; a gate *weaker* than this default says
why in the file (Policy deviations, below).

- **Environments** - `non-prod` (shared validation; it runs the open release
  branch while a Release PR is open) and `prod`, plus a **review app** per open
  feature PR (torn down on merge/close). The review-app mechanism is
  product-specific - pick one and record it in an ADR.
- **Branch-driven promotion** - promotion moves code between branches rather than
  triggering environments by hand:
  - merge to `main` -> **auto-deploy non-prod**, unless a release is open;
  - **release snapshot** - `/steer:work promote` cuts a `release/vX.Y.Z` branch
    from `main`, commits the changelog cut on it, and opens the **Release PR**
    into a long-lived **`prod` branch** - one PR per release, none into `main`.
    That PR is the **production approval gate**; merging it -> **auto-deploy
    prod**. Prod gets exactly what QA tested while `main` keeps taking merges;
  - **the hold** - while the Release PR is open, the `release_hold` environment
    runs the release branch and the PO tests it there, for as long as QA needs;
    merges into `main` land but deploy only once it closes. Steer ships no deploy workflow: a product's deploy job asks
    `scripts/release-target.sh` which branch to deploy;
  - **QA fixes** - a `qa-fix/<n>` PR into the release branch, `ci` green, no
    changelog fragment (the release's entries describe the work it repairs).
    Merging it redeploys the held environment and dismisses the Release PR's
    approvals;
  - **merge-back** - after a `release/*` or `hotfix/*` PR merges into `prod`,
    `merge-back.yml` pushes `merge-back/<pr>-to-main` at prod's tip (and, for a
    hotfix during QA, one for the release branch) and comments a link; a dev
    opens the PR and merges it with **Create a merge commit**, never squash.
    Conflicts are resolved on the merge-back branch, never on `prod`. Features
    still squash, so `main` gains only these merge commits. `ci:promotion` fails
    a PR into `prod` whose head is not `release/*` or `hotfix/*`, or a release
    that does not contain `prod` - a squashed merge-back is caught there;
  - **who runs promote** - a dev or the PO, in a session. The opt-in
    `promote.yml` cuts from the Actions tab instead, with no agent: the same
    `scripts/promote.sh`, a read-only plan first, then the cut under a GitHub
    App token - `GITHUB_TOKEN` cannot stand in, because a branch it pushes
    starts no workflow run. The Release PR's author is then the App, so whoever
    ran the workflow may be one of its approvers - which is why `promote`
    dispatches it wherever it is installed. It cuts in the session where the
    workflow is not installed, under `--allow-unprotected`, or, when the
    workflow's App is not set up, on the asker's explicit yes;
  - **who approves** - a PR into `main`, a QA fix and a merge-back PR: one dev.
    A Release PR or hotfix PR into `prod`: a PO team member **and** a dev team
    member (a repository ruleset, 2 approvals, last-push approval, no bypass;
    both teams need Write). An author never approves their own PR, so a one-dev
    repo runs `profile: solo`: every PR needs a green `ci` and no approval, a
    Release PR included. After the merge, automation deploys, tags and
    publishes, and GitHub deletes the release branch
    (`delete_branch_on_merge`).
  - **Why a branch, not an environment approval?** GitHub's native
    deployment-environment "required reviewers" gate is Enterprise-only for
    private repos; a protected `prod` branch (required PR review, no direct push,
    no admin bypass) gives the same human gate on any plan. `/steer:setup protect`
    applies that protection as the `steer: prod approvals` repository ruleset -
    see the `prod` entry in `policy/branch-protection.yml`.
  - **Policy precedence.** A repo's own `policy/branch-protection.yml` overrides
    the plugin default, consumer-first, exactly like `policy/versions.yml`.
    Tighten freely; a *weaker* per-repo policy says why in the file (Policy
    deviations, below).
  - **Dependabot auto-merge rides `ci` in the same run.** `ci.yml`'s
    `dependabot-auto-merge` job (`needs: ci`) merges a patch or minor bump on
    the exact head `ci` tested, and only when every commit on the PR is
    Dependabot's. It never approves - no repo-wide Actions approval grant, no
    native auto-merge - so it fires only where protection requires no review;
    under `team` a human approves the bump like any PR. Majors stay
    human-reviewed because they may need a `policy/versions.yml` floor
    decision.
- **Observable by default** - a deployed environment ships logs, metrics with
  alarms, error tracking (Sentry), per-app health checks, and alerting routed to a
  human. "Deployed but unobservable" is not done; capture the wiring in
  `ARCHITECTURE.md`. An empty `observability` list in `policy/delivery.yml` is
  a flag to raise with the dev, not a licence to skip it.
- **Rollback & migrations** - every prod deploy has a known rollback (a revert
  shipped as a `hotfix/*` PR into `prod`, or a redeploy of the prior SHA; the
  merge-back bot flags a revert for a human); migrations are **expand/contract**
  so the running version survives the deploy and a rollback never leaves schema
  ahead of code.

### Policy deviations

A repo's `policy/*.yml` may differ from what steer seeds. A stricter value needs
nothing. A **weaker** one - fewer approvals, a lighter production gate, branch
protection the repo's GitHub plan cannot apply - is recorded in the policy file
itself, on a comment line directly above the value, not in an ADR:

```yaml
# steer:allow-weaker 2026-03-02 @handle: two code owners, so a release has one possible approver; revisit when a third joins
required_approving_review_count: 1
```

- **Date and decider** - the day it was decided and the handle of the human who
  decided it. Weakening a gate changes how production is approved, so it stays
  a human decision (rule `60-high-risk`); the note is its record and the PR
  that lands it is its review.
- **Reason** - the constraint, in one clause.
- **`revisit when`** - the condition that ends the deviation, or `never` when it
  is the repo's settled policy.

A deviation that cannot sit above one value - protection unavailable on the
plan - goes at the top of `policy/branch-protection.yml` in the same form. A
deliberately older version pin is the same idea with its own marker, on the
pin's line: `# steer:allow-pin <reason>` (Versioning policy -> Enforcement).

It is not an ADR because nothing is built on it: the value is one line to change
back, and the reason belongs beside it, where the next person to touch the line
reads it. `/steer:audit` reads the notes - a weaker value with none is a
finding, and so is a note whose condition now holds.

## Baseline patterns & anti-patterns (full prose)

The always-on rules carry the condensed baseline; this is the full version for
the default stack (Next.js + TS + Tailwind; Node/TS + PostgreSQL + Drizzle
inside the Next.js app; Biome; Vitest/pytest; Better Auth; Sentry).

Patterns:

- **Data access through Drizzle, always parameterized.** Use the query builder /
  prepared statements; let Drizzle generate SQL. Manage schema changes with
  Drizzle Kit migrations, checked into git and reviewed.
- **Validate at every boundary through a defined schema.** Route Handler /
  Server Action inputs, external API responses, config and data files
  (JSON/YAML), and environment variables are parsed through a schema before use;
  derive TS types from the schema rather than hand-writing them.
- **Server-first.** Prefer Server Components and server-side data fetching;
  secrets and DB access stay server-side. Mark Client Components explicitly and
  keep them lean. Only expose `NEXT_PUBLIC_*` for genuinely public values.
- **Keep route/action handlers thin.** Put reusable domain logic in `packages/`
  so it is testable in isolation and shared across apps.
- **Strict typing.** TS `strict` on; prefer `unknown` + narrowing over `any`;
  infer types from the Drizzle schema and your validation schemas. A
  `@ts-expect-error` carries a comment explaining why.
- **Explicit error handling + Sentry.** Catch where you can act; otherwise let
  it propagate. Report unexpected errors to Sentry with context; never swallow.
- **One validated config module** for environment access instead of scattered
  `process.env` reads.
- **`async/await` with no floating promises** - handle or `await` every promise.
- **Comments carry weight or don't exist.** Code is self-documenting through
  names and structure; reserve comments for the non-obvious *why* (plus the
  why-comment an escape hatch requires). A dense file is not a licence: write new
  code to this rule regardless, and trim adjacent noise only where the change
  already touches those lines.
- **ASCII everywhere.** Non-ASCII "typographic" characters - em/en dashes,
  arrows, smart quotes, ellipsis, bullets and middle dots, non-breaking spaces,
  section and math signs, box-drawing trees, check/cross/warning marks and
  emoji - do not appear in anything we produce. Not in code, identifiers, config
  keys/values or any string bound for an external API, and not in comments,
  specs, docs, commit messages or PR text either. Use the ASCII equivalent (`-`,
  `->`, `"`, `'`, `...`, `*`, `>=`, `x`, `|--`, a plain space, or a word such as
  `yes`, `no`, `section 2`); when you copy text in from anywhere, ASCII-clean
  it first. Review is the enforcement - no hook denies the write - and a repo
  that wants a machine backstop can grep its own tracked files in CI.
  `steer:allow-typographic` in the content marks a genuine exception (a fixture
  asserting the character, a Unicode table) for a reader or such a sweep.
  Scope note: this is about those characters, not about non-English text -
  accented letters, guillemets and CJK are unaffected. It is **not** a
  carve-out for a language's typesetting conventions, though: the apostrophe is
  `'` in every language, French included, and a narrow no-break space inside
  `« »` is still a non-breaking space. Those forms are what typesetting inserts
  and what an editor should never contain; write the ASCII form and let
  rendering do the rest.
- **English is the repo language.** Everything a developer reads is English,
  whatever language the session is held in: code, identifiers, file and
  directory names, comments, log messages, test names, commit messages, branch
  names, PR text, the `/spec` spine (vision, intent, contract, ADRs, history)
  and repo docs (README, `CLAUDE.md`, `ARCHITECTURE.md`, `DESIGN.md`).

  The **main product language**, declared in the product `CLAUDE.md` ->
  Product (the `<!-- steer:product-language=<code> -->` marker, which the
  status band shows and offers to change) and English by default, is the source language of what end users
  read: UI strings, the app guide's user-facing pages, and release notes. It is
  also the language of `spec/glossary.md`, the bridge between the two worlds:
  each term is defined in the product language and names its English code
  identifier (**Mandat** (code: `Engagement`) - ...), so the domain vocabulary
  users see and the names developers write stay mapped one to one. Other
  locales the same line lists are **translations** of the main language, never
  a second source: once there is more than one locale, UI strings live in
  per-locale message files keyed in English, the main language's file is the
  one edited first, and a string missing from another locale falls back to it.

  Two failure modes to avoid: an artifact that mixes languages - English
  template headings over French prose is the common one - and a product-language
  domain term leaking into an identifier or path (`donnees-pilote/`) instead of
  its English code identifier from the glossary. Chat follows the user's
  language, and a report rendered
  for a reader (`/steer:status`, `/steer:status feature`) follows that reader.
  A product whose PO does not read English may name PO-read spec artifacts
  (`vision.md`, `intent.md`) in that same `CLAUDE.md` line as following the
  main product language; each such file is then written wholly in it, template
  headings included.

Anti-patterns to avoid:

- **Raw SQL at all** - `db.execute`, tagged-template SQL, or hand-built query
  strings - even when parameterized. The standard is data access through Drizzle;
  parameterizing a raw query clears the injection risk but not the bypass of the
  ORM's typing and migration tracking. String-interpolating user input is the
  worst case (injection), but raw SQL is the anti-pattern regardless.
- **`any` casts or blanket `@ts-ignore`** to silence the compiler instead of
  modeling the type, and disabling Biome rules wholesale rather than fixing.
- **Trusting unvalidated input** from requests, params, env, or external APIs
  reaching the DB, filesystem, or shell.
- **Leaking server-only code or secrets to the client** - server modules
  imported into Client Components, sensitive values behind `NEXT_PUBLIC_`.
- **Silent failures** - empty `catch`, swallowing errors, or returning a
  fallback that hides a real fault.
- **Business logic inside React components or route handlers** instead of a
  shared, testable `packages/` module.
- **N+1 query patterns** and fetching whole tables to filter in JS - push
  filtering/joins into the query.
- **Untracked or non-reproducible DB changes** - no schema defined in code at
  all (schema living only in a running database), ad-hoc schema edits outside
  Drizzle migrations, or a missing migrations history; destructive migrations
  without a reviewed forward path.
- **Deleting or ignoring a lockfile to make an error go away** - fix the
  resolution problem or regenerate the lock with its owning tool; a dependency
  change without the matching lockfile diff is an incomplete change.
- **Noise comments** - comments that restate the code, narrate obvious steps,
  decorative section banners, or commented-out dead code left in the file. They go
  stale and drown the why-comments that earn their place; delete on sight.
- **Non-ASCII typographic characters, anywhere** - an em/en dash, arrow, smart
  quote, or ellipsis, whether in an identifier, a config value, a string sent to
  an external system, a comment, a spec or a doc. Strict validators reject them:
  AWS IAM's `description` allows only ASCII plus Latin-1, so an em dash in a
  Terraform `role_description` fails `apply`. They also read as machine-written.
  Prose is not an exemption - use the ASCII equivalent everywhere.

For the Python/FastAPI path the same principles map: SQLAlchemy 2.x + Alembic
(parameterized, migration-tracked), Pydantic v2 for boundary validation, type
hints checked with a type checker (mypy, pyright or ty - `ci:typecheck` runs the one the repo names, and fails without one), Ruff for lint/format.

## Windows: use WSL

Do **CLI and IDE work** - local Claude Code, the terminal, your editor - inside
**WSL2** (Windows Subsystem for Linux), not native Windows. The toolchain (mise,
uv, pnpm, OpenTofu/Terragrunt) and the shell scripts CI lints all assume a POSIX
environment, so WSL avoids a class of path, line-ending, and shell-incompatibility
issues. The **Claude Desktop Code tab** runs its own environment where **Git for
Windows** is enough (builds included). Setup steps are in the product README.

The scaffold `.gitattributes` pins `* text=auto eol=lf` (plus per-extension
pins) as the backstop: a Git for Windows checkout with `core.autocrlf=true`
would otherwise write CRLF, and a CRLF `scripts/*.sh` fails to *parse* while a
CRLF Docker entrypoint fails to run. Binaries are marked `binary` so they are
never normalized. Merge the file additively if one exists
(`scripts/scaffold_reconcile.py`).

## Where things live

This layout is the **app** profile: a monorepo of apps + shared packages. A
**library** / **cli** is a single package (no `/apps` split); an **infra** repo
uses IaC (`live/` + `modules/`, or Ansible `roles/` + `playbooks/`) -
see Stack; a **workspace** hosts the spine and no app code. The `/spec` spine
is identical across profiles **except** in a polyrepo: the workspace holds the
product spine, a member only its own (`/steer:reference polyrepo`).

- **`/apps`** - applications (e.g. `apps/web`), each independently
  buildable and deployable (backend placement: see Stack).
- **`/packages`** - shared libraries consumed by apps/packages; not deployed.
- **`/configs`** - shared tooling config (lint, base tsconfig, test presets).
- **`/spec`** - source of truth for what the product does and
  why. Design exports: `/spec/design` (product) or
  `/spec/features/[id]/design-export/` (feature). Also `/spec/history/`
  (action history) and `/spec/tracker.md` (issue-tracker declaration).
- **`/spec/app`** - the app guide, one file per page, published as the
  product's in-app help: usage, workflows, roles, configuration, limitations,
  troubleshooting, release notes. Dev-facing operational runbooks in
  `runbooks/<slug>.md`, indexed from `runbooks/README.md`, never published.
- **`/spec/decisions`** - ADRs.
- **`/spec/learnings`** - non-obvious lessons no test, lint rule,
  contract or `CLAUDE.md` pattern could carry; created on first use.
- **`/spec/testing`** - UAT / QA scripts; each QA run's report in
  `runs/YYYY-MM-DD-HHMM-<slug>.md`, immutable once merged. Created on first
  use.
- **`/spec/sources`** - **recurring**, versioned PO source documents,
  maintained by `/steer:spec intake`.
- **`/spec/reference`** - **one-off** source/research materials feeding the
  spec, never a living doc such as a runbook. The `/steer:reference` prose
  ships with the plugin, not here.
- **`/infra`** - infrastructure-as-code and deploy scripts.
- **`/policy`** - org policy data: version pins, branch protection.
- **`ARCHITECTURE.md`** (root) - *how it's built*: stack, the apps/packages
  map, request flow. `/spec/app` is *how to use/operate it*,
  `/spec/design` the *diagrams* it links to, `/spec/decisions` the *why*;
  `README.md` is the front door to all of them.

Specs are organized by user-facing feature; code however the stack wants - a
feature may span several apps/packages (coupling rules: `/steer:spec`).
