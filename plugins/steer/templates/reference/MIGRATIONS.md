# Spec-spine migration ledger

Append-only, ordered record of **non-additive** structural changes to the spec
spine and bundled scaffold - renames, moves, deletions, default changes,
**in-file token rewrites** (replacing a string that already exists in a
materialized file), and **whole-file or whole-section re-takes** that
the [purely-additive Template reconciliation](SPEC-FRAMEWORK.md) convention
cannot express. A reconciliation diff sees a renamed file as *old-present +
new-absent* and would happily add the new file while orphaning the old one; only
an explicit migration knows the two are the same artifact.

This ledger covers non-additive transforms of artifacts that **already exist**.
Whole-file *presence + wiring* of capability-critical scaffold (a file entirely
missing, or present-but-not-enabled) is a separate, third axis owned by
[`CAPABILITIES.md`](CAPABILITIES.md), which `/steer:sync` walks every run - do
**not** add "create the missing file" entries here.

This ledger is the **single source of truth** for those transforms. `/steer:sync`
consumes it to carry an already-bootstrapped repo forward when the plugin's
conventions change, and `/steer:adopt` consumes the same entries so a repo first
touched under an older plugin version picks up structural changes too - not just
additive ones. `/steer:build` has no ledger step of its own: it reaches these
transforms by handing off to `/steer:adopt`. **Add an entry here in the same change
that lands any non-additive transform** - a rename, move, deletion, default change,
in-file token rewrite, or whole-file/whole-section re-take - in `templates/spec/` or
`templates/scaffold/`; do not hand-code the transform inline in a skill. The test is
not "did a file move" but **"can additive reconciliation carry it?"** - it splices in
what is missing and never rewrites, reorders, or deletes, so *replacing an existing
line* in a materialized file needs an entry just as much as moving the file does. A
procedural instruction a skill or a human then follows (a step in
`spec/tracker.md`, a documented command in a profile `README.md`) is squarely in
scope: leaving the old wording in place keeps the consumer executing the behaviour
the change exists to remove. **Below the bar:** a comment or prose line that only
*describes* behaviour - one no skill reads and no human executes - needs no entry,
even though it is technically a replaced line. The distinguishing question is whether
anything acts on the words. **A removal is never below the bar:** a line or block
the template no longer carries at all, with no replacement, stays in every
instantiated copy until an entry removes it, whether or not anything reads it.

## How a migration is applied

Each migration is keyed by the **plugin version that introduced it** and is
**idempotent and self-detecting**: it carries a *precondition* (how to tell it
still needs doing) and an *action*. Apply a migration only when its precondition
holds - so re-running is safe and a repo with no `/spec/.version` stamp (touched
before stamping existed) can be brought current by walking the whole ledger and
applying only the entries whose precondition still fires.

**Every precondition runs under POSIX `sh`**, never the user's interactive
shell: feed the entry's `sh` block, or the check derived from its prose, to `sh`
through a quoted heredoc (`sh <<'EOF'` ... `EOF`). zsh's default `nomatch`
aborts a command whose glob matches nothing, dropping every other file it names,
so the same check answered differently by shell. Under `sh` an unmatched glob
reaches `grep` as a literal path and draws `No such file or directory` - nothing
of that shape exists, which is never a match and never satisfies a negated (`!`)
check; a block fires on what it prints, not on its exit status. So write an
entry's check in POSIX `sh` alone - no brace expansion, `[[`, or other bash/zsh
syntax; `sh` is `dash` on Debian and Ubuntu, which passes `{a,b}` through as a
literal path.

The `/spec/.version` stamp records the plugin version a repo's spine was last
materialized or synced at. It is an **optimization, not the safety mechanism**:
a consumer skips entries at or below the stamp, then applies the rest by
precondition. Because every entry is self-detecting, a wrong or missing stamp
costs extra no-op checks, never a bad transform. Resolve the current plugin
version from `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` - never from
memory - and re-stamp to it after applying.

**Author a new entry as `### [Unreleased] - <what>`, never a guessed version
number.** An entry lands in an implementation PR, which merges *before* the
release that names it, so the introducing version is not knowable at authoring
time - and guessing it is not a cosmetic error. A key **below** the version the
entry actually shipped in is silently **skipped** by every repo stamped in
between (they read it as "at or below the stamp"), so the migration never runs
and nothing reports it. The release renames this heading to `### vX.Y.Z` in the
same PR that bumps `plugin.json` - exactly as it renames `CHANGELOG.md`'s
`### [Unreleased]`. Forgetting the rename is safe and self-correcting: an
`[Unreleased]` heading is never "at or below" any stamp, so the entry is always
walked and applied by its precondition. A guessed number is the only unsafe
option.

All migrations follow the spine discipline: **read-then-propose, never clobber**,
preserve filled-in content, and land on a `feat/*` branch through a PR. Use
`git mv` (not copy+delete) for renames so history follows the file. An **in-file
token rewrite** is read-then-propose too: scan only the exact old->new pairs the
entry lists, show the diff, and replace **only** those tokens - never a broader
regex, never a string the entry doesn't enumerate. Its precondition must be a grep
that fires only while a stale token is still present and that cannot match a
legitimate look-alike (e.g. an unchanged marketplace id).

The fourth action class is a **whole-file or whole-section re-take**: the entry names
a shipped file - or one delimited region inside it - whose *content* has moved on so
far that no enumerable set of old->new pairs describes it, so the current template
version replaces that whole file or region. A section re-take must say where the
region starts and ends (a heading, a comment banner, a table) so the replacement is
bounded and re-runnable; everything outside it is left untouched. It is
read-then-propose like every other class - **show the diff, never a blind
overwrite** - and it must **carry the consumer's own edits forward** rather than
discard them. Reserve it for a file additive reconciliation cannot reach (that
splices in what is missing and never rewrites or deletes) and that is *not* a
`verbatim` capability file - a `verbatim` file is re-copied by
[`CAPABILITIES.md`](CAPABILITIES.md)'s own repair path and needs no ledger entry.
Name the file and say what to carry forward.

## Entries

> Newest first. Each entry: the introducing **version** - `[Unreleased]` until the
> release renames it, never a guessed number - **what & why**, a **precondition**
> (apply only if true), and the **action**.

### [Unreleased] - CI and releases run on the repo's own default branch

- **What & why:** `ci.yml` and `release.yml` name `main` in their `push:` trigger,
  and the release script compared with that name too. In a repo whose default
  branch is called something else, a push to it ran no CI and published no
  release. A trigger takes no expression, so each repo writes its own name there;
  the script now reads it from the event. The same line of the script also took a
  comment after `production_gate:` for part of the value.
- **Precondition:** any check prints a line -

  ```sh
  w=.github/workflows
  d="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)"
  d="${d#origin/}"
  [ -n "$d" ] && for f in "$w/ci.yml" "$w/release.yml"; do
    test -f "$f" && awk -v d="$d" '/^  [a-z_]+:/ { p = ($1 == "push:") }
      p && /^    branches: *\[/ && !index($0, d) { print FILENAME }' "$f"
  done
  grep -q 'release_branch=main$' "$w/release.yml" 2>/dev/null && echo script
  ```

  No output => already migrated, or neither file => no-op. An unset `origin/HEAD`
  hides the first check: run `git remote set-head origin -a` before it.
- **Action:** read-then-propose; show the diff and apply on a yes.
  - a file name: in that file's `push:` trigger, replace `main` with the repo's
    default branch. Leave the other branches it lists.
  - `script`: in `.github/workflows/release.yml`, take the publish step's
    `DEFAULT_BRANCH` env and its `gate=` and `release_branch=` lines from
    `templates/github/workflows/release.yml`.

  **No history entry is earned.**

### [Unreleased] - `promote.yml` may read issues

- **What & why:** `scripts/promote.sh` now stops a release on a blocking question
  left open on a feature it ships, and the feature's tracker issue says whether it
  ships. The installed `promote.yml` grants no issue read, so in a private repo
  the script can only warn that it cannot tell, and only in the run's summary.
- **Precondition:** prints a line -

  ```sh
  f=.github/workflows/promote.yml
  test -f "$f" && ! grep -q 'STEER_ISSUES_TOKEN' "$f" && echo stale
  ```

  No output => already migrated, or the workflow is not installed => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy three
  things from `templates/github/workflows/promote.yml`: `issues: read` in the job's
  `permissions:`; `STEER_ISSUES_TOKEN` in the `env:` of the step that cuts the
  release, whose App token cannot read issues; and the end of that step, whose
  comment on the Release PR now carries the warnings. **No history entry is
  earned.**

### [Unreleased] - the README's cure for a port clash works under mise

- **What & why:** the README and `.env.example` told a developer whose ports
  clash with another product's to change `POSTGRES_PORT` in `.env`, and the
  workspace README to give each member a base port there. `scripts/worktree-env.sh`
  exports its own value under `mise run`, and Compose prefers the environment to
  `.env`, so nothing moved. The texts now name what does: the offset file in a
  checkout's git dir, and a port variable per member.
- **Precondition:** prints each stale line -

  ```sh
  test -f scripts/worktree-env.sh && grep -nF \
    -e 'Set a distinct `POSTGRES_PORT`' \
    -e 'give each a distinct base port in its own `.env`' \
    -e 'Override only when several products collide on 5432' \
    README.md .env.example 2>/dev/null
  ```

  No output => already migrated, or the team rewrote the lines => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Replace only
  the sentence or comment each printed line belongs to, copying the new text from
  `templates/scaffold/README.md`, `templates/scaffold/env.example` (installed as
  `.env.example`) or, in a workspace, `templates/scaffold/profiles/workspace/README.md`.
  In a workspace whose members still share `POSTGRES_PORT`, say so in the PR: the
  rename happens in each member's repo. **No history entry is earned.**

### [Unreleased] - a repo that deploys nothing declares no `prod` gate

- **What & why:** setup copied `production_gate: prod-branch-pr` into every repo.
  A library, a CLI or a workspace deploys nothing and has no `prod` branch, so
  `release.yml` waited for one: a version cut on the default branch was neither
  tagged nor published, and only a notice in the run said so.
- **Precondition:** prints a line -

  ```sh
  grep -Eq '^[[:space:]]*<!--[[:space:]]*steer:profile=(library|cli|workspace)[[:space:]]*-->' CLAUDE.md 2>/dev/null &&
    grep -Eq '^production_gate:[[:space:]]*prod-branch-pr' policy/delivery.yml 2>/dev/null &&
    ! git rev-parse --verify --quiet refs/remotes/origin/prod >/dev/null 2>&1 && echo stale
  ```

  No output => the file already says what the repo does => no-op.
- **Action:** ask the dev whether this repo will have a production. On a yes,
  change nothing. On a no, show the diff and apply it: the values of the
  "deploy nothing" line in `templates/scaffold/MANIFEST.md` -> "Settle
  `policy/delivery.yml` first", with the `# steer:allow-weaker` line above
  `production_gate`. Tell the dev that a version cut before this change goes out
  once they run the Release workflow by hand. **No history entry is earned.**

### [Unreleased] - CI runs on a PR into any branch

- **What & why:** `ci.yml` ran only on PRs into `main`, `prod` and `release/**`
  (`main` alone in a workspace). A PR into a `batch/<slug>` branch or another
  work branch never got a `ci` run, so it was reviewed and merged unchecked. The
  `pull_request` trigger now has no `branches:` filter. Two things follow from
  it: `ci:changelog` passes a PR into `batch/*`, whose own PR into the default
  branch brings the fragment, and Dependabot auto-merge stays on the default
  branch, because another base may have no protection to hold a merge.
- **Precondition:** any check prints a line -

  ```sh
  f=.github/workflows/ci.yml
  awk '/^  [a-z_]+:/ { pr = ($1 == "pull_request:") }
    pr && /^    branches:/ { print "trigger" }' "$f" 2>/dev/null
  grep -q '^  dependabot-auto-merge:' "$f" 2>/dev/null &&
    ! grep -q 'github.base_ref == github.event.repository.default_branch' "$f" && echo auto-merge
  test -f scripts/ci-changelog.sh && ! grep -q '^batch/' scripts/ci-changelog.sh && echo batch
  ```

  No output => already migrated, or none of these files => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes, every line
  printed in the same PR.
  - `trigger`: in `.github/workflows/ci.yml`, delete the `branches:` line under
    `pull_request:`, and the comment above it that explains the filter. Leave
    `types:` and the `push:` trigger alone. Say in the PR that a ready PR into a
    batch or stacked branch now costs the CI run it was missing.
  - `auto-merge`: in the `dependabot-auto-merge` job's `if:`, add
    `github.base_ref == github.event.repository.default_branch &&` after
    `github.event_name == 'pull_request' &&`, with the template's comment.
  - `batch`: in `scripts/ci-changelog.sh`, add the template's `batch/*)` arm to
    the `case "${STEER_CI_BASE_REF:-}" in` block, or that whole block, before the
    Dependabot check, where the script has none.

  **No history entry is earned.**

### [Unreleased] - a release run stays green in a repo with no `docs:pdf` task

- **What & why:** the `docs-pdf` job of `release.yml` runs `mise run docs:pdf`,
  which a workspace does not define, and which a repo that got the workflow from
  a sync may not have either. There, every release run ended red although the
  Release was published. The job now says that there is no PDF, and passes. Where
  the repo should have the task, the `release-publish` capability installs it.
- **Precondition:** prints a line -

  ```sh
  f=.github/workflows/release.yml
  grep -q 'mise run docs:pdf' "$f" 2>/dev/null && ! grep -q 'mise tasks info docs:pdf' "$f" && echo stale
  ```

  No output => already migrated, or the workflow renders no PDF => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In
  `.github/workflows/release.yml`, insert the template's `if ! mise tasks info
  docs:pdf` block, through its `fi`, directly above the line that runs `mise run
  docs:pdf production`. **No history entry is earned.**

### [Unreleased] - `ci:changelog` checks a hotfix's cut and passes a merged Dependabot bump

- **What & why:** `scripts/ci-changelog.sh` passed every PR into `prod`, so a
  hotfix that never ran `changie batch patch` merged green and shipped with no
  version, tag or changelog entry. It also failed `main` after a person merged a
  Dependabot PR: that push names no PR author, so the bump looked like a shipped
  change with no fragment. A `hotfix/*` PR into `prod` now needs its own cut, and
  a push made only of Dependabot's commits passes. The script is not verbatim,
  so a repo carrying the older one needs this entry.
- **Precondition:** either check prints a line -

  ```sh
  f=scripts/ci-changelog.sh
  test -f "$f" && ! grep -q 'A hotfix into prod' "$f" && echo hotfix
  test -f "$f" && ! grep -q 'merged Dependabot' "$f" && echo dependabot
  ```

  No output => already migrated, or the repo has no changelog gate => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy each
  block from `templates/scaffold/scripts/ci-changelog.sh`, never from memory,
  and leave the rest of the script, the product's own `is_exempt` paths
  included, as it is.
  - `hotfix`: replace the block that opens with `# Promotion carries changes`,
    through its `fi`, with the template's, which sets `hotfix`. Then insert the
    template's `if [ -n "${hotfix}" ]; then` block directly above the line that
    sets `added=`.
  - `dependabot`: insert the template's `# Merged by a person` block, through its
    `fi`, directly after the block that opens with `if [ ! -f .changie.yaml ]`.

  Then run `mise run ci:changelog`.

  **No history entry is earned.**

### [Unreleased] - an OpenSpec repo's docs build and spec check read `openspec/steer/`

- **What & why:** an OpenSpec repo keeps the app guide, the ADRs and the tracker
  declaration under `openspec/steer/`, but the scaffold read them from `spec/`.
  The image build stopped on `COPY spec/app`, `docs:build` had no pages, the
  technical PDF left out the runbooks and the ADRs, `ci:spec` never checked the
  guide, and the advisory `spec-drift` step warned on every behavior change. And
  `ci:changelog` asked for an entry on a PR that only proposes a change, because
  of its `.openspec.yaml`. Repos with a `spec/` spine are unaffected.
- **Precondition:** each file to change prints its name -

  ```sh
  if [ -d openspec/steer ]; then
    grep -l '^docs_dir = "spec/app"' zensical.toml 2>/dev/null
    find Dockerfile apps -name Dockerfile -exec grep -l '^COPY spec/app ' {} + 2>/dev/null
    for f in scripts/ci-spec.sh scripts/docs-pdf.sh; do
      grep -q 'spec/app' "$f" 2>/dev/null && ! grep -q 'openspec/steer' "$f" && echo "$f"
    done
    f=scripts/ci-changelog.sh
    test -f "$f" && ! grep -qF 'openspec/*' "$f" && echo "$f"
    grep -qF '^spec/features/' .github/workflows/ci.yml 2>/dev/null &&
      ! grep -qF '^openspec/' .github/workflows/ci.yml && echo .github/workflows/ci.yml
  fi
  ```

  No output => already migrated, or not an OpenSpec repo => no-op.
- **Action:** read-then-propose; show the diff. Change only the files printed.
  - `zensical.toml`: `docs_dir = "openspec/steer/app"`.
  - Each `Dockerfile`: `COPY openspec/steer/app openspec/steer/app`.
  - `scripts/ci-spec.sh`, `scripts/docs-pdf.sh`: take the scaffold's file, and
    carry the repo's own edits forward.
  - `scripts/ci-changelog.sh`: add `openspec/*` to the first arm of `is_exempt`,
    beside `spec/*`.
  - `.github/workflows/ci.yml`: in the `spec-drift` step, take the template's
    `spec=` filter and its message.
  - Run `sh scripts/ci-spec.sh` and say in the PR what it finds: it reads the
    guide's pages for the first time.

  **No history entry is earned.**

### [Unreleased] - `ci:changelog` asks no fragment for the tooling steer installs

- **What & why:** `scripts/ci-changelog.sh` counted `mise.toml`, `policy/` and the
  scripts steer installs as shipped code. A `/steer:setup sync` PR that changed
  nothing else failed the required check, and its only way through was an entry
  about tooling in the product's own changelog. Those files are now exempt, by
  name: a product's own `scripts/` and `policy/` files still count.
- **Precondition:** prints a line -

  ```sh
  f=scripts/ci-changelog.sh
  test -f "$f" && ! grep -q 'The tooling steer installs' "$f" && echo stale
  ```

  No output => already migrated, or the repo has no changelog gate => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In
  `is_exempt`, in `scripts/ci-changelog.sh`, insert the template's `# The tooling
  steer installs` comment and the arms under it directly after the arm that lists
  `conftest.py`. Leave the product's own arms as they are. Apply it in the same PR
  as the rest of this sync: the check then reads the new list. **No history entry
  is earned.**

### v7.44.0 - `ci:hygiene` fails on a high-severity workflow flaw (zizmor)

- **What & why:** actionlint checks a workflow's syntax, not who can make it run
  what: it passes a `pull_request_target` job that checks out and runs the PR's
  own code with a write token. The stage now also runs zizmor over `.github`. The
  script is not verbatim and the `drift-gate` capability checks presence only, so
  a repo carrying the older script needs this entry. So does one that got the
  current script alone, from the v6.2.0 entry: without a zizmor config that
  accepts exact tags, every `uses:` fails the stage. An older `claude.yml` also
  lacks the comment that waives its `issue_comment` trigger.
- **Precondition:** any check prints a line -

  ```sh
  test -f scripts/ci-hygiene.sh && ! grep -q zizmor scripts/ci-hygiene.sh && echo script
  grep -qs zizmor scripts/ci-hygiene.sh &&
    ! grep -qs unpinned-uses .github/zizmor.yml .github/zizmor.yaml zizmor.yml zizmor.yaml &&
    echo config
  grep -q '^  issue_comment: *$' .github/workflows/claude.yml 2>/dev/null && echo claude
  ```

  No output => already migrated, or neither file => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes.
  - `script`: in `scripts/ci-hygiene.sh`, insert the template's zizmor group, with
    its comment, directly after the `steer_ci_endgroup` that closes the
    `actionlint` group; carry every other line forward unchanged. Then do
    `config`, which that group needs.
  - `config`: copy `${CLAUDE_PLUGIN_ROOT}/templates/github/zizmor.yml` to
    `.github/zizmor.yml`; if the repo has a zizmor config, add its
    `unpinned-uses` policy there instead. Where `mise.toml` `[tools]` lacks it, add
    `"aqua:zizmorcore/zizmor" = "latest"` beside the actionlint entry. Run `mise
    install`, which adds it to a committed `mise.lock` for every platform
    (`CONVENTIONS.md` -> "Adding a tool"), and commit the `mise.lock` diff, which
    only adds lines.
  - `claude`: give the `issue_comment:` line the template's trailing
    `# zizmor: ignore[dangerous-triggers] - ...` comment. Its reason is that the
    action refuses actors without write access, so if the workflow sets
    `allowed_non_write_users`, leave the line and report it in the PR.

  Then run `mise run ci:hygiene` (`ws:ci:hygiene` in a workspace) and say in the
  PR what it finds. Each finding is fixed, or waived on its line with
  `# zizmor: ignore[<rule>] - <why>`: the reviewer's call, never the sync's.

  **No history entry is earned.**

### v7.44.0 - `ci:security` scans the dependency files Trivy passes over

- **What & why:** Trivy picks a dependency file by its exact name, so the stage
  was green on a `requirements-prod.txt`, a `requirements.lock` or a
  `requirements/base.txt` with known critical CVEs, and on a `pdm.lock` or
  `bun.lockb`, which it has no parser for. A repo with no root `package.json` and
  no `pyproject.toml` skipped the scan, even with a `requirements.txt` or a
  nested lock. The stage now names each such file for Trivy, fails on a lock it
  cannot parse, and scans wherever a lock or requirements file exists. The script
  is not verbatim and the `security-gate` capability checks wiring only, so a
  repo carrying the older script needs this entry.
- **Precondition:** this prints a line -

  ```sh
  test -f scripts/ci-security.sh && grep -q 'trivy ' scripts/ci-security.sh &&
    ! grep -q -- '--file-patterns' scripts/ci-security.sh && echo patterns
  ```

  No output => already migrated, or no stage => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy each
  block from `templates/scaffold/scripts/ci-security.sh`, never from memory:
  1. Replace the block that opens with
     `if ! steer_ci_has_node && ! steer_ci_has_python; then`, through its `fi`,
     with the template's lines from its `# Every lock and pip requirements file`
     comment through the `fi` that closes `if [ -n "${unread}" ]; then`.
  2. Directly above `steer_ci_group 'trivy fs`, insert the template's lines from
     its `# Trivy picks a file by its exact name` comment through the `fi` that
     closes that block. It appends to the `set --` argument list the trivy line
     expands as `"$@"`; if the script builds Trivy's arguments some other way, do
     not apply - report it in the PR for the dev to adapt.
  3. Directly after the `steer_ci_endgroup` that follows the trivy line, insert a
     blank line and the template's block that exits with `no code to scan`.

  Leave every other line unchanged. Then run `mise run ci:security` and say in
  the PR what it finds: a file read for the first time can carry CVEs that were
  always there. Fixing or waiving each is the reviewer's call.

  **No history entry is earned.**

### v7.43.0 - `REVIEW.md` checks specification scenarios and duplicated logic

- **What & why:** the template's *Always check* section shipped as a placeholder
  only. It now asks every reviewer to try the rules a changed contract states,
  and to search for logic the branch wrote a second time. Without the second
  paragraph, reviews of branches known to hold a duplicate reported none. Sync's
  additive step compares headings, so it never sees text inside a section the
  repo already has.
- **Precondition:** either check prints a line -

  ```sh
  test -f REVIEW.md &&
    ! grep -qF '**Specification scenarios.**' REVIEW.md && echo scenarios
  test -f REVIEW.md &&
    ! grep -qF '**Duplicated logic.**' REVIEW.md && echo duplicated
  ```

  No output => already migrated, or no `REVIEW.md` => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy each
  paragraph the check names from `templates/scaffold/REVIEW.md`, never from
  memory, to the top of the repo's `## Always check` section, and add that
  heading at the end of the file where the team removed it. Leave the team's own
  checks and every other line as they are; drop only a bare `None yet.`, which is
  no longer true. A team that already has an equivalent check, or does not want
  one, declines that paragraph.

  **No history entry is earned.**

### v7.42.0 - `.claude/settings.json` stops enabling `commit-commands` and `pr-review-toolkit`

- **What & why:** the scaffold enabled two upstream plugins whose jobs steer or
  Claude Code already does. `commit-commands` commits, pushes and opens a PR,
  which `/steer:work` does with the issue and the code gate that
  `/commit-push-pr` skips. `pr-review-toolkit` reviews a diff, which Claude
  Code's own `/code-review` and `/simplify` and steer's reviewers do. One
  command has no replacement: `/clean_gone`, which deletes local branches whose
  remote is gone, with their worktrees. A team that uses it keeps
  `commit-commands`.
- **Precondition:** the installed file still enables either plugin -

  ```sh
  grep -nE '"(commit-commands|pr-review-toolkit)@claude-plugins-official": *true' .claude/settings.json 2>/dev/null
  ```

  No output => already migrated, or the dev disabled or removed them => no-op.
- **Action:** read-then-propose; show the diff. Remove only the keys the check
  printed from `enabledPlugins`; leave every other plugin and the
  `claude-plugins-official` marketplace entry, which `security-guidance` still
  needs. A team that uses one of the two keeps its key: decline that line.

  **No history entry is earned.**

### v7.41.0 - app guide: one file per page, published as in-app help

- **What & why:** the app guide was one `spec/app/README.md` that split a
  section into its own file only once it outgrew the page. It is now one file
  per page from bootstrap, because the pages outside `runbooks/` are published
  as the product's in-app help for readers with no repo access: paths must not
  move as the guide grows, dev content (the runbook index, *Environments*)
  must not sit beside user workflows, and authoring text and links out of the
  guide must not reach a reader. Layout and rules: `/steer:reference
  traceability` section 4.
- **Precondition:** this prints a file -

  ```sh
  for f in spec/app/README.md openspec/steer/app/README.md; do
    test -f "$f" && grep -qE '^## (How to use the app|Roles & permissions|Configuration concepts|Known limitations|Troubleshooting|Operational runbooks? \(dev-facing\)|Release notes|Glossary)$' "$f" && echo "$f"
  done
  for d in spec/app/runbooks openspec/steer/app/runbooks; do
    test -d "$d" && grep -rlF --include='*.md' '`## Operational runbooks` index' "$d"
  done
  ```

  No output => already split, or the team retitled every section => no-op.
  An OpenSpec repo keeps the guide at `openspec/steer/app/`; the pages go
  beside the file the check named.
- **Action:** read-then-propose; show the whole split and apply on a yes. In
  the guide's folder, for each old section, by its heading:
  - **Still the template's placeholder** (the bracketed guidance, an empty
    table) - drop it, and create its page from the template instead, so every
    page exists.
  - **Filled in** - move its content to its page, under the page template's
    frontmatter and heading: `## How to use the app`'s workflow subsections to
    `workflows/<slug>.md` (`app-workflow.md`, one per `###`), `## Roles &
    permissions` to `roles.md`, `## Configuration concepts` to
    `configuration.md`, `## Known limitations` to `limitations.md`,
    `## Troubleshooting` to `troubleshooting.md`, `## Release notes` to
    `release-notes.md` (each `###` entry becomes a `##`). `## Operational
    runbooks (dev-facing)` and its `### Environments` go to
    `runbooks/README.md` (`app-runbooks-readme.md`); runbook files do not move,
    and their links are rewritten relative to the new index. A page file that
    already exists (the team split it before) keeps its content: append the
    section's content below it and say so in the PR.
  - `## Glossary` - delete it: the help does not link the glossary.
  - Then rewrite `README.md` from `app-docs.md`: the team's orientation prose
    from `## How to use the app` (the text above its first `###`) replaces the
    orientation placeholder, and the workflow list links each new
    `workflows/` page.
  - In each runbook the check named, replace the two lines `listed in the
    app guide's` / `` `## Operational runbooks` index.`` with the runbook
    template's (`templates/spec/runbook.md`), which point at
    `runbooks/README.md`.

  Text the template carries as `>` authoring guidance is dropped, never
  carried into a page. Run `sh scripts/ci-spec.sh` and fix what it reports in
  the moved pages: a link out of the guide (the root `README.md`,
  `../glossary.md`) is removed, and an internal id in user-facing copy is
  reworded with the team. **No history entry is earned.**

### v7.41.0 - `mise.toml` requires mise 2026.11.15

- **What & why:** from mise 2026.11.15 a newly written `mise.lock` uses a
  format older releases cannot read, yet the scaffold's `min_version` still
  allowed 2026.4.18. A developer on an older mise failed on a lock a teammate
  committed, with an error that did not name the fix. The floor is now
  2026.11.15, so an older mise stops with "upgrade mise".
- **Precondition:** this prints `stale` -

  ```sh
  test -f mise.toml &&
    sed -n 's/^min_version *= *"\([0-9][0-9.]*\)".*/\1/p' mise.toml |
    awk -F. '$1 * 10000 + $2 * 100 + $3 < 20261115 { print "stale" }'
  ```

  No output => already migrated, the product set a later floor, or no
  `min_version` => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In the root
  `mise.toml`, replace the `min_version` line with the template's. Then run
  `mise version`: an older local mise needs upgrading the way it was installed
  before the next `mise run`.

  **No history entry is earned.**

### v7.40.0 - `ci:changelog` fails on a fragment changie cannot read

- **What & why:** `scripts/ci-changelog.sh` checked that a fragment exists, not
  that changie can read it. A malformed one, such as an unescaped apostrophe in
  a single-quoted `body`, merged green and then stopped the promotion to
  production. The gate now has changie read every pending fragment and names
  each one it cannot.
- **Precondition:** this prints `stale` -

  ```sh
  test -f scripts/ci-changelog.sh &&
    ! grep -q unreadable_fragments scripts/ci-changelog.sh && echo stale
  ```

  No output => already migrated, or the repo has no changelog gate => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In
  `scripts/ci-changelog.sh`, splice in two template blocks and leave the rest of
  the file, the product's own `is_exempt` paths included, as it is:
  - the `changie_reads` and `unreadable_fragments` functions, after `is_exempt`;
  - the `if [ -f .changie.yaml ] && ...` block that calls them, with its
    comment, after the `strays` check and before the first early `exit 0`.

  Then run `mise run ci:changelog`. A fragment it names was already broken: fix
  that file in the same PR.

  **No history entry is earned.**

### v7.39.1 - `ci:typecheck` checks the targets mypy's config names

- **What & why:** `scripts/ci-typecheck.sh` ran `uv run mypy .`, and a path on
  the command line overrides the `files`, `packages` or `modules` mypy's config
  names. A repo that scopes mypy to a subtree went red on code it never meant
  to check. The script now passes no path when the root config names targets,
  and `.` otherwise.
- **Precondition:** this prints `stale` -

  ```sh
  test -f scripts/ci-typecheck.sh && grep -q 'uv run mypy \.' scripts/ci-typecheck.sh &&
    ! grep -q mypy_config_names_targets scripts/ci-typecheck.sh && echo stale
  ```

  No output => already migrated, the product names its own mypy target, or no
  stage script (a workspace) => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes.
  - `scripts/ci-typecheck.sh`: **whole-file re-take** from the template. Carry
    forward any check the product added to it.

  **No history entry is earned.**

### v7.39.0 - `ci:lint` covers JavaScript outside a Node workspace

- **What & why:** `scripts/ci-lint.sh` linted JavaScript only in a Node
  workspace, so a Python repo shipping browser JavaScript got Ruff alone and a
  green lint stage that said nothing about it. It now runs `biome ci .` on
  tracked JavaScript or TypeScript outside a Node workspace when a root
  `biome.json` or `biome.jsonc` exists, and prints a notice naming it unlinted
  when none does.
- **Precondition:** this prints `stale` -

  ```sh
  test -f scripts/ci-lint.sh && ! grep -q biome.jsonc scripts/ci-lint.sh && echo stale
  ```

  No output => already migrated, or no stage script (a workspace) => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes.
  - `scripts/ci-lint.sh`: **whole-file re-take** from the template. Carry
    forward any check the product added to it.
  - A repo with a root `biome.json` and JavaScript outside a Node workspace
    can go red on `ci:lint` once this lands: `biome ci` checks formatting and
    assists as well as lint rules, and fails when `biome` is not in `[tools]`.
    Say so before applying; offer `biome check --write .` for the formatting and
    adding `biome` to `[tools]` (`mise install` adds it to a committed
    `mise.lock`).
  - `mise.toml`: a repo-owned Biome task in the `depends` of `ci:lint` now
    overlaps this stage. Offer to remove it only when `biome ci` covers it; keep
    one that adds something, such as `--error-on-warnings`.

  **No history entry is earned.**

### v7.39.0 - `ci:typecheck` checks Python and fails a Python stack with no checker

- **What & why:** `scripts/ci-typecheck.sh` checked only a Node workspace and
  exited 0 in a Python-only repo, so `mise run ci` reported a type check that
  never ran. It now runs each Python checker the repo names (mypy, pyright or
  ty, in a `pyproject.toml`, `uv.lock` or the checker's own config file) and
  fails a Python stack that names none, as `ci-test.sh` fails one with no tests.
- **Precondition:** this prints `stale` -

  ```sh
  test -f scripts/ci-typecheck.sh && ! grep -q steer_ci_has_python scripts/ci-typecheck.sh && echo stale
  ```

  No output => already migrated, or no stage script (a workspace) => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes.
  - `scripts/ci-typecheck.sh`: **whole-file re-take** from the template. Carry
    forward any check the product added to it, keeping it beside the Node and
    Python blocks.
  - `mise.toml`: a repo-owned task that already runs a Python type checker for
    `ci:typecheck` (in its `depends`) now runs twice. Offer to remove it from
    the `depends` and delete the task.
  - A Python repo that names no checker goes red on `ci:typecheck` once this
    lands. Say so before applying, and offer `uv add --dev <checker>` with the
    checker the team uses; never pick one silently.

  **No history entry is earned.**

### v7.38.0 - Dependabot holds version updates for a 7-day cooldown

- **What & why:** the template has given every ecosystem block `cooldown:
  default-days: 7` since 7.1.0, so a compromised publish is usually caught
  before auto-merge lands it. No entry carried it: additive reconciliation
  never edits inside an existing block, so a `dependabot.yml` materialized
  earlier still auto-merges a release the day it is published.
- **Precondition:** an uncommented block has no `cooldown:` and no opt-out
  comment -

  ```sh
  test -f .github/dependabot.yml && awk '
    function close_block() { if (eco != "" && !cool) stale = 1 }
    /^[[:space:]]*- package-ecosystem:/ { close_block(); eco = $NF; cool = 0; next }
    /^[[:space:]]*cooldown:/ || /^[[:space:]]*# no cooldown/ { cool = 1 }
    END { close_block(); if (stale) print "pending" }
  ' .github/dependabot.yml
  ```

  No output => already migrated, or no config => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In each
  uncommented `package-ecosystem` block without `cooldown:`, insert the
  template's two lines (`cooldown:` / `default-days: 7`) after
  `open-pull-requests-limit`, else after the `schedule` block. A team that
  wants a block undelayed writes `# no cooldown - <reason>` inside it instead;
  the check then stays quiet. Leave every other key as the product has it.
  **No history entry is earned.**

### v7.38.0 - `REVIEW.md`: a vetted plan clears a high-risk change, and a pin's reason replaces its ADR

- **What & why:** two Must-fix bullets changed with no entry. 7.30.0 accepts a
  vetted plan under the PR's *Notes for the reviewer* as scoping for a
  high-risk change; 7.36.0 drops the ADR beside a deliberately older pin, so
  the `steer:allow-pin` reason is the whole record. Code Review and Copilot
  code review act on these bullets, so the old wording keeps flagging a PR the
  rules now accept.
- **Precondition:** either check prints a line -

  ```sh
  test -f REVIEW.md &&
    grep -qF 'and release logic - with no scoping in the linked issue' REVIEW.md && echo high-risk
  test -f REVIEW.md &&
    grep -qF 'kept with `steer:allow-pin` and no ADR' REVIEW.md && echo pin
  ```

  No output => already migrated, or the team rewrote the bullets => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy the
  new text from `templates/scaffold/REVIEW.md`, never from memory, and leave
  every other line as the team has it.
  - `high-risk`: replace the bullet starting `- A change to a high-risk area`
    with the template's bullet of the same start.
  - `pin`: replace the bullet starting `- An older image or tool major kept
    with` with the template's bullet of the same start.

  **No history entry is earned.**

### v7.38.0 - policy file headers: an older pin and a weaker policy take no ADR

- **What & why:** 7.36.0 moved both records next to the value: a deliberately
  older pin says why in its `# steer:allow-pin <reason>`, and a weaker policy
  value carries a dated `# steer:allow-weaker` note. The headers of
  `policy/versions.yml` and `policy/branch-protection.yml` still tell the
  reader to write an ADR, in either the one-line form or the long form the
  scaffold carried before 6.1.0. A dev who follows them writes the record the
  rules retired.
- **Precondition:** any check prints a line -

  ```sh
  test -f policy/versions.yml &&
    grep -qF 'on its line, plus an ADR.' policy/versions.yml && echo versions-short
  test -f policy/versions.yml &&
    grep -qF '# and record an ADR (versioning policy).' policy/versions.yml && echo versions-long
  test -f policy/branch-protection.yml &&
    grep -qF '# should be backed by an ADR.' policy/branch-protection.yml && echo protection-long
  ```

  No output => already migrated, or the team rewrote the headers => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In-file
  rewrites of exactly these lines; values, schema and every other comment are
  left as the team has them.
  - `versions-short`: replace the header line ending `on its line, plus an
    ADR.` with the template's comment line on a deliberate old pin
    (`templates/scaffold/policy/versions.yml`).
  - `versions-long`: replace `and record an ADR (versioning policy).` with
    `saying what the pin waits for.` on that line.
  - `protection-long`: on the line ending `a weaker per-repo policy`, cut
    from `Tighten, don't quietly loosen:` to the line end and delete the next
    line, `# should be backed by an ADR.`. If no line holds
    `steer:allow-weaker`, add the `steer:allow-weaker` header line of
    `templates/scaffold/policy/branch-protection.yml` in their place.

  **No history entry is earned.**

### v7.38.0 - `worktree-env.sh` drops the pre-6.1.0 advice to pin an offset in `.mise.local.toml`

- **What & why:** the long header the scaffold carried before 6.1.0 says to
  pin `STEER_WORKTREE_OFFSET` in your shell or `.mise.local.toml`. Since
  7.31.0 the pin lives in `steer-worktree-offset` under the worktree's own git
  dir, because `.worktreeinclude` copies `.mise.local.toml` into every new
  worktree, so a pin there makes the next worktree collide. A synced file now
  carries both pieces of advice. The 7.31.0 entry adds the new comment but
  never removed the old paragraph.
- **Precondition:** prints a line -

  ```sh
  test -f scripts/worktree-env.sh &&
    grep -qF 'to pin a distinct one' scripts/worktree-env.sh && echo stale
  ```

  No output => already migrated => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Delete the
  header paragraph from the line starting `# Escape hatch:` through the bare
  `#` line that ends it. Everything else stays, the `BASELINE` port block and
  the comment above the offset `if` included; run the 7.31.0 `pin` action
  first if that comment is missing. **No history entry is earned.**

### v7.38.0 - spine templates: three lines skills act on, rewritten without an entry

- **What & why:** three spine templates rewrote an existing line between
  7.26.0 and 7.36.0, and additive reconciliation carries none of them:
  - `spec/design/architecture-diagram.md` (7.33.0): on Tier 2 only the blocks
    the LikeC4 model generates are hands-off. The old sentence calls every
    block below it generated, so it forbids editing the hand-authored Data
    flow, Deployment and Data model sections sync adds.
  - `spec/app/README.md` (7.33.0): `## Operational runbook (dev-facing)`
    became `## Operational runbooks (dev-facing)`, the index of every runbook.
    The section reconcile matches by heading, so it adds the new section
    beside the old one instead of replacing it.
  - `spec/PRODUCTIONIZATION.md`: the brief routes an undecided architectural
    choice to `/steer:spec questions` first, and an ADR only once it is
    decided and hard to reverse (7.36.0); `/steer:work issues
    publish-adoption` reads that routing, so the old line keeps opening
    Proposed ADRs. Its freshness check runs `uvx pip index versions` (7.26.0);
    uv has no `uv pip index` subcommand.
- **Precondition:** any check prints a line -

  ```sh
  test -f spec/design/architecture-diagram.md &&
    grep -qF 'When on Tier 2 the blocks below' spec/design/architecture-diagram.md && echo diagram
  for f in spec/app/README.md openspec/steer/app/README.md; do
    test -f "$f" && grep -qx '## Operational runbook (dev-facing)' "$f" && echo "runbooks $f"
  done
  test -f spec/PRODUCTIONIZATION.md &&
    grep -qF -- '-> `/steer:spec adr` (Proposed) or' spec/PRODUCTIONIZATION.md && echo brief-adr
  test -f spec/PRODUCTIONIZATION.md &&
    grep -qF 'uv pip index versions' spec/PRODUCTIONIZATION.md && echo brief-uv
  ```

  No output => already migrated, or the team rewrote the lines => no-op. An
  OpenSpec repo keeps the app guide at `openspec/steer/app/README.md`, so the
  `runbooks` check reads both paths and names the file it found.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy new
  text from the named template, never from memory; everything else in each
  file is left as the team has it.
  - `diagram`: replace the sentence starting `When on Tier 2 the blocks below`
    with the template's sentence of the same start
    (`templates/spec/design-architecture-diagram.md`).
  - `runbooks`: in the file the check named, rename the heading to
    `## Operational runbooks (dev-facing)`.
    When the section still holds the old placeholder (`[Only once deployed:
    how to check health`), replace it with the index table of
    `templates/spec/app-runbooks-readme.md`; when it holds the team's own
    runbook, keep it and add the index table above it, its first row linking
    that runbook. The app guide split above then moves the section to
    `runbooks/README.md`. If sync already added a second `## Operational runbooks
    (dev-facing)` section, delete it only while it still holds the
    template's placeholder and an empty table; a team that filled it in gets
    its rows and prose merged into the renamed section instead.
  - `brief-adr`: replace the two-line bullet starting `> - **Architectural
    choices requiring decision**` up to `(never infer a decision from code).`
    with the template's three lines (`templates/spec/productionization.md`).
  - `brief-uv`: replace `uv pip index versions` with `uvx pip index versions`.

  **No history entry is earned.**

### v7.38.0 - `CLAUDE.md` and `README.md`: raw SQL and the inert-PR claim

- **What & why:** two scaffold lines read every session or by every reviewer
  were rewritten with no entry. The product `CLAUDE.md` names the baseline as
  "Drizzle/parameterized SQL", which permits parameterized raw SQL that the
  rules now forbid (7.26.0). The README's protection section says an open PR
  is inert until you merge it; since 7.37.0 a Trivial PR `/steer:work` armed
  for auto-merge merges on your approval, so a reviewer who trusts the old
  line approves a merge without knowing it.
- **Precondition:** either check prints a line -

  ```sh
  test -f CLAUDE.md &&
    grep -qF 'The baseline (Drizzle/parameterized SQL,' CLAUDE.md && echo claude
  test -f README.md &&
    grep -qF '**your merge review is the one human gate** - an open PR is inert' README.md && echo readme
  ```

  No output => already migrated, or the team rewrote the lines => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy new
  text from the named template, never from memory.
  - `claude`: replace `The baseline (Drizzle/parameterized SQL,` with the
    template's `The baseline (data access through the ORM only - never raw
    SQL,` line, keeping the rest of the sentence
    (`templates/scaffold/CLAUDE.template.md`).
  - `readme`: replace the sentence from `and **your merge review is the one
    human gate**` to `until you merge it.` with the template's sentence from
    `and **your review is the one human gate**` to `once its checks pass.`
    (`templates/scaffold/README.md`).

  **No history entry is earned.**

### v7.38.0 - a `Breaking` changelog kind cuts the major version

- **What & why:** no changelog kind mapped to a major bump, so a breaking
  change was a judgment made at the release cut, by whoever read the pending
  entries. The scaffold's `.changie.yaml` now declares `Breaking` with `auto:
  major`: the PR that makes the breaking change records it, and `changie batch
  auto` picks the bump from the fragments alone. A repo whose `.changie.yaml`
  predates the kind rejects `--kind Breaking`.
- **Precondition:** prints a line -

  ```sh
  grep -Eq 'auto:.*major' .changie.yaml 2>/dev/null ||
    { test -f .changie.yaml && echo stale; }
  ```

  No output => a kind already cuts major, or the repo has no changelog config
  => no-op.
- **Action:** read-then-propose; show the diff.
  - `.changie.yaml`: add the template's `Breaking` kind (`- label: Breaking` /
    `auto: major`) as the first entry under `kinds:`, so breaking entries lead
    each version. Leave every other kind and setting as the repo tuned it.
  - A repo that wants no major kind writes the reason as a comment above
    `kinds:` instead (`# no auto: major kind - <reason>`); the check then stays
    quiet.

  **No history entry is earned.**

### v7.37.0 - `allow_auto_merge` returns, so an approval merges a Trivial PR

- **What & why:** `/steer:work` now arms GitHub auto-merge on a Trivial PR it
  opens ready on the default branch, so the approval the PR still needs merges
  it, and an approved typo fix no longer waits for someone to click merge. It
  arms only where a ruleset requires an approval and dismisses it on a new
  push, so a `solo` repo is unaffected. The repo-wide "Allow auto-merge"
  setting has to be on: `policy/branch-protection.yml` declares it again as
  `allow_auto_merge: true` (schema 8).
- **Precondition:** prints a line -

  ```sh
  grep -q '^allow_auto_merge:' policy/branch-protection.yml 2>/dev/null ||
    { test -f policy/branch-protection.yml && echo stale; }
  ```

  No output => already migrated, or the repo has no policy file => no-op.
- **Action:** read-then-propose; show the diff.
  - `policy/branch-protection.yml`: add the template's `allow_auto_merge:
    true` and the comment above it after `allow_merge_commit`, replace the
    last sentence of the `# Review-gate exception:` comment with the
    template's, and set `schema: 8` when the file says 7 or lower. A repo that
    wants no auto-merge writes `allow_auto_merge: false` with a `#
    steer:allow-weaker` line above it instead.
  - Name `/steer:setup protect` as the follow-up: it turns the setting on.
    Until then `/steer:work` reports each Trivial PR as not armed and leaves
    the merge to the reviewer, as before.

  **No history entry is earned.**

### v7.37.0 - `/steer:setup protect` writes repository rulesets only; classic protection is converted

- **What & why:** protect wrote classic branch protection for every field it
  could express, plus two rulesets for the rest. It now writes every protected
  branch as a repository ruleset (`steer: default branch`, `steer: prod
  approvals`, `steer: <name>`, `steer: release branches`), so one read and one
  diff cover the whole policy and its rules are readable without admin (the
  bypass list is not). A classic rule still
  on a branch is reported `legacy`: it keeps enforcing until protect converts
  it. The policy file is unchanged.
- **Precondition:** prints a line -

  ```sh
  if ! r="$(gh api 'repos/{owner}/{repo}' --jq '.default_branch + " " + (.permissions.admin | tostring)')"; then
    echo unknown-protection
  elif [ "${r#* }" = true ]; then
    for b in "${r% *}" prod; do
      if out="$(gh api "repos/{owner}/{repo}/branches/${b}/protection" --jq .url 2>&1)"; then
        echo "classic-protection ${b}"
      elif ! printf '%s\n' "${out}" | grep -q -e 'Branch not protected' -e 'Branch not found'; then
        echo "unknown-protection ${b}"
      fi
    done
  elif p="$(gh api "repos/{owner}/{repo}/branches/${r% *}" --jq .protected)" && [ "${p}" = false ]; then
    :
  elif ! n="$(gh api 'repos/{owner}/{repo}/rulesets' --jq '.[].name')" ||
    ! printf '%s\n' "${n}" | grep -qx 'steer: default branch'; then
    echo unknown-protection
  fi
  ```

  No output => already converted, or no classic rule on the default branch or
  `prod` => no-op. A non-admin cannot read classic protection: the check then
  stays silent only when the default branch is unprotected or `steer: default
  branch` exists.
- **Action:** read-then-propose.
  - `classic-protection`: a sync edits no GitHub setting. Tell the dev to run
    `/steer:setup protect`, which reports the branch `legacy` and, on a yes from
    a repo admin, writes its ruleset, reads it back active and compliant, and
    only then proposes deleting the classic rule on a yes of its own. Until
    then the classic rule keeps enforcing, so nothing is weaker.
  - `unknown-protection`: classic protection could not be read (no `gh`, or
    no admin). Say so and name `/steer:setup protect verify` as the check;
    never report this entry as applied.

### v7.32.0 - the infra README rescans deployed images at the registry

- **What & why:** `ci:image` scans an image once, when it is built, so a CVE
  published while it runs went unseen. The scaffold's `infra/README.md` gained
  a `## Vulnerability scanning` section: ECR enhanced scanning on continuous
  scan, an explicit Inspector monitoring window (the default closes a running
  image's findings a week after its push unless ECS or EKS reports it in use),
  findings routed to alerting, and a coverage check. A materialized README
  never gains a new section on its own, so an existing repo needs this entry.
- **Precondition:** prints the README that lacks the section -

  ```sh
  test -f infra/README.md && ! grep -q '^## Vulnerability scanning' infra/README.md &&
    echo infra/README.md
  grep -q 'steer:profile=infra' CLAUDE.md 2>/dev/null && test -f README.md &&
    ! grep -q '^## Vulnerability scanning' README.md && echo README.md
  ```

  No output => already migrated, or no infra README => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Only where
  the product deploys container images from ECR: insert the template's whole
  `## Vulnerability scanning` section, from
  `templates/scaffold/infra/README.md`, never from memory, before
  `## Useful commands` (else at the end), adapting the alert target to the
  destination the README's Observability section names. Elsewhere, say why it
  does not apply and stop. Prose only: never apply a `.tf` change or run the
  `aws` commands; provisioning is the dev's `/infra` work.

  **No history entry is earned.**

### v7.32.0 - `ci:image` scans each built image for HIGH/CRITICAL CVEs

- **What & why:** `ci:image` only built images, and `ci:security` reads
  lockfiles, so nothing scanned the base image's OS packages or the tools it
  bundles (npm, pip), where most of a deployed image's CVEs sit. The stage now
  runs `trivy image` on each build's image ID with `ci:security`'s threshold
  and `.trivyignore.yaml`. The Dockerfile templates' runtime stages now apply
  Debian security updates and delete npm, Node's C headers and pip, which keeps
  that scan green. `scripts/ci-image.sh` and each `apps/*/Dockerfile` are
  materialized per repo, so they need this entry.
- **Precondition:** prints a line -

  ```sh
  test -f scripts/ci-image.sh && grep -q 'docker build' scripts/ci-image.sh &&
    ! grep -q 'trivy image' scripts/ci-image.sh && echo pending
  ```

  No output => already migrated, or no stage => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes.
  1. Whole-file re-take of `scripts/ci-image.sh` from
     `templates/scaffold/scripts/ci-image.sh`, never from memory. Carry
     forward any flag or build arg the product added to its `docker build`
     lines.
  2. Run `mise run ci:image`. For each `apps/*/Dockerfile` (or root
     `Dockerfile`) whose scan fails, propose the template's runtime-stage
     `RUN apt-get update && apt-get upgrade ...` line, adapted to that stage's
     base: on a Node base, the npm, npx and `include/node` removals; on a
     Python base, the `pip uninstall`. Add it right after the runtime `FROM`
     and its `ARG`/`ENV` lines, before any `USER`. Leave the `FROM` major
     alone: a runtime upgrade is the product's decision. A Node 26 or newer
     base also drops `corepack enable` for the template's
     `COPY --from=ghcr.io/pnpm/pnpm` lines.
  3. If a finding survives, list it in the PR under *Notes for the reviewer*
     and stop there. Never add a `.trivyignore.yaml` entry without the dev's
     yes: a waiver is a risk acceptance.

  **No history entry is earned.**

### v7.31.0 - `docker:up` names a worktree port collision; a worktree can pin its offset

- **What & why:** `scripts/worktree-env.sh` hashes each linked worktree's path to
  one of 89 port offsets, shared by every repo on the machine, so two worktrees
  can draw the same one. `docker:up` then failed with compose's bare "port is
  already allocated", or left a container off its network to fail later, and
  `STEER_WORKTREE_OFFSET` had to be repeated on every command. The scaffold now
  runs `scripts/compose-port-check.sh` before `docker compose up`: it names the
  Compose project holding a port and how to move. A worktree pins its offset in
  `steer-worktree-offset` under its own git dir, which `.worktreeinclude` never
  copies. Reconciliation never rewrites an existing `run` line, and capability
  repair only creates a missing `worktree-env.sh`, so an existing repo needs
  this entry.
- **Precondition:** either check prints a line -

  ```sh
  test -f mise.toml && grep -q 'docker compose up -d --wait' mise.toml &&
    ! grep -q 'compose-port-check.sh' mise.toml && echo task
  test -f scripts/worktree-env.sh && grep -q '_wt_offset' scripts/worktree-env.sh &&
    ! grep -q 'steer-worktree-offset' scripts/worktree-env.sh && echo pin
  test -f mise.toml && grep -q 'compose-port-check.sh' mise.toml &&
    ! test -f scripts/compose-port-check.sh && echo script
  ```

  No output => already migrated, or no Compose stack => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy from
  `templates/scaffold/scripts/compose-port-check.sh` and
  `templates/scaffold/scripts/worktree-env.sh`, never from memory.
  - `task`: create `scripts/compose-port-check.sh` from the template, then in
    each task whose `run` holds `docker compose up -d --wait` (`docker:up`, or
    `ws:docker:up` in a workspace repo) insert `sh scripts/compose-port-check.sh`
    as the element just before it. A string `run` becomes a two-element array.
    Leave every other element as it is.
  - `script`: create `scripts/compose-port-check.sh` from the template. Without
    it `docker:up` fails before compose runs.
  - `pin`: in the offset block, insert the template's `elif` branch that reads
    `steer-worktree-offset` between the `STEER_WORKTREE_OFFSET` branch and the
    `_wt_linked` one, and the template's comment line above the block's `if`. Leave the
    `BASELINE` port block and any other product edit unchanged.

  **No history entry is earned.**

### v7.31.0 - `REVIEW.md` and the PR template scope the regression test to landed defects

- **What & why:** the Testing rule now asks for a regression test only when the
  defect reached the default branch, and treats a redundant test as something
  to remove. Code Review and Copilot code review read `REVIEW.md` instead of the
  injected rules, and authors tick the PR template, so both keep asking for a
  regression test on every fix until their wording follows.
- **Precondition:** either check prints a line -

  ```sh
  test -f REVIEW.md &&
    grep -qF 'A bug fix with no regression test that would fail without the fix.' REVIEW.md && echo review
  test -f .github/pull_request_template.md &&
    grep -qF '**Bug fix:** added a regression test' .github/pull_request_template.md && echo template
  ```

  No output => already migrated, or the team rewrote the lines => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In-file
  rewrites of exactly these lines, copying the new text from
  `templates/scaffold/REVIEW.md` and `templates/github/pull_request_template.md`,
  never from memory; everything else in both files, `## Always check` included,
  is left as the team has it.
  - `review`: replace the `A bug fix with no regression test` bullet with the
    template's `A fix for a defect already on the default branch` bullet;
    replace `- Tests deleted, skipped or weakened to get CI green.` with the
    template's two-line bullet; after the line `Style, naming, comment density
    and refactoring suggestions are Nit at most.` add the template's four lines
    on a test that earns no place.
  - `template`: replace the `**Bug fix:**` checkbox with the template's
    `**Fix for a defect on the default branch:**` one, the `Changed code is
    covered` checkbox with the template's `Changed behavior is covered` one,
    and `"changed code is covered"` in the section's first sentence with
    `"changed behavior is covered"`.

### v7.30.0 - `ci-iac.sh` formats and lints only git's non-ignored files

- **What & why:** `tofu fmt -check -recursive` and `yamllint .` walked
  git-ignored dirs, so a vendored third-party dir (`vendor/`, an installed
  plugin dir) failed the stage as if it were the repo's own code. The scaffold
  now passes `tofu fmt` the `.tf`/`.tofu`/`.tfvars`/`.tftest.hcl`/`.tofutest.hcl`
  files git lists (tracked plus untracked-not-ignored, dot paths left out as
  tofu's own walk left them), and lints the YAML that both
  `yamllint --list-files .` and git select. `scripts/ci-iac.sh` is
  materialized per repo and capability repair checks only that it is present,
  so the fix needs this re-take.
- **Precondition:** either check prints a line -

  ```sh
  test -f scripts/ci-iac.sh && grep -q 'tofu fmt' scripts/ci-iac.sh &&
    ! grep -qF '*.tofutest.hcl' scripts/ci-iac.sh && echo tofu
  test -f scripts/ci-iac.sh && grep -q 'yamllint@' scripts/ci-iac.sh &&
    ! grep -q -- '--list-files' scripts/ci-iac.sh && echo yamllint
  ```

  No output => already migrated, or no stage => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Section
  re-take of `scripts/ci-iac.sh`, copying from
  `templates/scaffold/scripts/ci-iac.sh`, never from memory:
  - `tofu`: replace the region from `steer_ci_group 'tofu fmt'` through its
    `steer_ci_endgroup` with the template's. Carry any flag the product added
    to its `tofu fmt` line onto the new `tofu fmt -check -diff "$@"` line.
  - `yamllint`: replace the region from the `if` line that tests for a
    yamllint config (`if [ -f .yamllint ] ...`, or the older
    `if ls .yamllint ...`) through its `fi` with the template's. This also
    covers the v7.24.0 rewrite of that `if` line. Carry any flag the product
    added to its yamllint command onto both new yamllint lines.

  Leave every other line unchanged.

  **No history entry is earned.**

### v7.30.0 - `ci:security` skips git-ignored dirs in Trivy and counts Semgrep errors

- **What & why:** `trivy fs .` scanned git-ignored dirs, so a manifest inside
  a vendored third-party dir failed the stage as the repo's own dependency.
  The stage now passes Trivy a `--skip-dirs=` for each dir git ignores, unless
  the repo may keep its own list - a `trivy.yaml`, `TRIVY_CONFIG` or
  `TRIVY_SKIP_DIRS` (a CLI list would replace it, not extend it). Semgrep's per-file errors and timeouts
  left no trace in the log since its output is withheld; the stage now prints
  their count, never a path or message. The script is not verbatim and the
  `security-gate` capability checks wiring only, so a repo carrying the older
  script needs this entry.
- **Precondition:** either check prints a line -

  ```sh
  test -f scripts/ci-security.sh && grep -q 'trivy ' scripts/ci-security.sh &&
    ! grep -q -- '--ignored --exclude-standard --directory' scripts/ci-security.sh && echo trivy
  test -f scripts/ci-security.sh && grep -q -- '--json --output' scripts/ci-security.sh &&
    grep -q '^STEER_SEMGREP_VERSION=' scripts/ci-security.sh &&
    grep -q '^STEER_SEMGREP_EXCLUDE_NEWER=' scripts/ci-security.sh &&
    ! grep -q 'scan error(s)' scripts/ci-security.sh && echo semgrep
  ```

  No output => already migrated, or no stage => no-op. The `semgrep` half
  waits for the v7.28.0 pins, which its notice names: apply that entry first.
- **Action:** read-then-propose; show the diff and apply on a yes. Copy each
  block from `templates/scaffold/scripts/ci-security.sh`, never from memory:
  - `trivy`: insert the template's block, from its `# Trivy reads no
    .gitignore` comment through the `fi` that closes
    `if [ ! -f trivy.yaml ] ...`, directly above
    `steer_ci_group 'trivy fs`. It appends to the `set --` argument list the
    trivy line expands as `"$@"`; if the script builds Trivy's arguments some
    other way, do not apply - report it in the PR for the dev to adapt.
  - `semgrep`: insert the template's three lines, from the `# Count only`
    comment through the `steer_ci_notice "semgrep: ...` line, directly after
    the line that prints `listed`, inside the Semgrep group.

  Leave every other line unchanged.

  **No history entry is earned.**

### v7.29.0 - `contract.md` drops the template's `Last updated` line

- **What & why:** 7.27.1 removed `> Last updated: YYYY-MM-DD` from the
  `templates/spec/feature-contract.md` header, because every PR touching a
  contract rewrote that one line and any two open PRs on a feature conflicted
  on it. Additive reconciliation never deletes, so every contract instantiated
  before then still carries it, and the conflicts go on.
- **Precondition:** a contract's header (the lines above its first `## `) still
  holds the line in the template's form, the placeholder or one ISO date with
  nothing after it -

  ```sh
  find spec/features -mindepth 2 -maxdepth 2 -name contract.md -exec awk '
    FNR == 1 { head = 1 }
    /^## / { head = 0 }
    head && /^> Last updated: (YYYY-MM-DD|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])[ \t\r]*$/ {
      print FILENAME ":" FNR
    }' {} + 2>/dev/null
  ```

  No output => already migrated, or no feature contracts => no-op. A polyrepo
  member and an `openspec` repo hold no `spec/features/*/contract.md`, so it
  is a no-op there.
- **Action:** read-then-propose; show the diff and apply on a yes. Delete
  exactly each line the precondition printed, matching it by content (a
  line number shifts once a line above it goes), nothing else. A header
  `> Last updated:` line in any other form (a note after the date, a list of
  changes) is the product's own wording: leave it, and report what this
  lists - in the sync PR, or in the `--check` report - so the dev can drop
  each by hand -

  ```sh
  find spec/features -mindepth 2 -maxdepth 2 -name contract.md -exec awk '
    FNR == 1 { head = 1 }
    /^## / { head = 0 }
    head && /^> Last updated:/ && !/^> Last updated: (YYYY-MM-DD|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])[ \t\r]*$/ {
      print FILENAME ":" FNR ": " $0
    }' {} + 2>/dev/null
  ```

  **No history entry is earned.**

### v7.29.0 - `.claude/settings.json` allows plain `git rm`, asks only for recursive and forced forms

- **What & why:** the scaffold asked before every `git rm` (`Bash(git rm:*)`
  under `permissions.ask`), which interrupts routine merge and rebase work,
  often inside unattended subagents. Plain `git rm` is low-risk: without `-f`
  git refuses a file with local or staged changes, so what it removes is
  normally still in `HEAD`. The exceptions are an unmerged path mid-merge,
  whose hand-resolved content it deletes, and a file marked
  `assume-unchanged`. The scaffold now allows `Bash(git rm:*)` and keeps
  recursive and forced deletes gated with ten narrower asks, which outrank the
  allow: `Bash(git rm* -r*)`, `Bash(git rm* -f*)`, `Bash(git rm* --f*)`
  (`--force` and its abbreviations), `Bash(git rm* --s*)` (`--sparse`, which
  deletes a `skip-worktree` file's local edits, and its abbreviations),
  `Bash(git rm* -n*)`, `Bash(git rm* -q*)`, `Bash(git rm*{*)`,
  `Bash(git rm*$*)`, `Bash(git rm*\n*)` and `Bash(git rm*\n*\n*)`, written
  here as their JSON strings (`\n` is a newline). The `-n` and `-q` asks exist
  because short flags cluster into one token (`-qr`, `-nf`), and git rm has no
  other short flags. The others exist because a brace or `$` expansion
  (`-{r,f}`, `$'-rf'`) or a backslash-newline inside a word (`-\` then `r` on
  the next line) hides the flag from the flag asks, and in auto mode the
  classifier would then decide. A security review
  that flags the `Bash(git rm:*)` allow on its own is reading it without these
  asks, which still prompt on every form it would object to. The settings
  reconcile cannot make this move: the new allow is the same string as the old
  ask, so its tier dedupe keeps the ask.
- **Precondition:** the installed file still asks for every `git rm` -

  ```sh
  test -f .claude/settings.json && \
    python3 -c "import json,sys; p=json.load(open('.claude/settings.json')).get('permissions',{}).get('ask',[]); sys.exit(0 if 'Bash(git rm:*)' in p else 1)" && echo pending
  ```

  No output => already migrated, or no file => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes, as one
  edit: remove `"Bash(git rm:*)"` from `permissions.ask`, add each of the ten
  narrow asks it lacks to `permissions.ask` (copy them from the scaffold
  template's `.claude/settings.json`, so the newline entries stay JSON escapes),
  then add `"Bash(git rm:*)"` to `permissions.allow`. Never write the allow
  unless all ten asks are present.
  Leave every other entry. If the repo keeps the broad gate on purpose (an ADR,
  or the PR that tightened it), surface the conflict instead of applying. A
  repo that declines keeps its broad ask, and every later settings reconcile
  reports the template's `Bash(git rm:*)` allow as added and then dropped
  again; that pair is expected, not drift.

  **No history entry is earned.**

### v7.28.0 - `ci:security` runs Semgrep pinned through `uvx`, not a `pipx:` tool

- **What & why:** the scaffold installed Semgrep as `"pipx:semgrep" = "latest"`.
  On a repo with a committed `mise.lock`, a `pipx:` tool can demand a lockfile
  format upgrade (`mise lock --upgrade`) that rewrites every entry, so the
  `security-gate` repair could not land as an additive lock change.
  `scripts/ci-security.sh` now runs
  `uvx --exclude-newer "${STEER_SEMGREP_EXCLUDE_NEWER}" --from "semgrep==${STEER_SEMGREP_VERSION}"`:
  an exact version, and a date that bounds Semgrep's transitive deps to the
  7-day cooldown, set together on two adjacent lines. `[tools]` drops the
  `pipx:` entry. The script is not verbatim and the capability checks wiring
  only, so a repo carrying the older script or tool entry needs this entry.
- **Precondition:** either check prints a line -

  ```sh
  test -f scripts/ci-security.sh && grep -q 'semgrep scan' scripts/ci-security.sh &&
    { ! grep -q '^STEER_SEMGREP_VERSION=' scripts/ci-security.sh ||
      ! grep -q '^STEER_SEMGREP_EXCLUDE_NEWER=' scripts/ci-security.sh; } && echo script
  grep -q '^[[:space:]]*"pipx:semgrep"' mise.toml 2>/dev/null && echo tools
  ```

  No output => already migrated, or no stage => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes.
  - `script`: in `scripts/ci-security.sh`, put the template's
    `STEER_SEMGREP_VERSION=` and `STEER_SEMGREP_EXCLUDE_NEWER=` lines with their
    three-line comment, and a blank line, directly above the Semgrep block's
    first comment (or above `steer_ci_group 'semgrep` when that comment is
    absent), replacing either line already there - the two are always set
    together. Copy both values from `templates/scaffold/scripts/ci-security.sh`,
    never from memory. Then rewrite only these tokens, so the pins live in one
    place:
    - the scan line's command prefix - a bare `semgrep scan `, or a hand-written
      `uvx ... semgrep scan ` carrying a literal pin - becomes
      `uvx --exclude-newer "${STEER_SEMGREP_EXCLUDE_NEWER}" --from "semgrep==${STEER_SEMGREP_VERSION}" semgrep scan `,
      the rest of the line (the product's own flags) unchanged;
    - in the double-quoted error messages, `run 'semgrep scan` (or a
      hand-written `run 'uvx ... semgrep scan`) becomes
      `run 'uvx --exclude-newer ${STEER_SEMGREP_EXCLUDE_NEWER} --from semgrep==${STEER_SEMGREP_VERSION} semgrep scan`.

    A hand pin moves to the template's version; say so in the PR.
  - `tools`: delete the `"pipx:semgrep"` line from `mise.toml` `[tools]`. With a
    committed `mise.lock`, run `mise lock --platform "${platforms}"` with no tool
    argument, with
    `platforms="$(sed -n 's/^\[.*platforms\.\([a-z0-9_-]*\).*/\1/p' mise.lock | sort -u | paste -sd, -)"`:
    it prunes the stale `pipx:semgrep` entry and its
    `.mise/locks/pipx-semgrep/` sidecar. Keep the result only if it removes
    nothing else and adds nothing beyond missing gitleaks or Trivy platform
    tables; otherwise restore `mise.lock` and `.mise/locks/` from `HEAD` and say
    in the PR that the stale entry stays - a locked install ignores it.

  Either way `uvx` needs `uv` in `[tools]`: re-add `uv = "latest"` if the repo
  pruned it, locked by name. Run `mise run ci:security` and report what it
  finds; fixing or waiving a finding is the reviewer's call. **No history entry
  is earned.**

### v7.28.0 - lock gitleaks and Trivy for every platform `mise.lock` covers

- **What & why:** the v7.23.0 gitleaks entry and the `security-gate` repair
  added `[tools]` entries with no lock step, and the mise of that time recorded
  a new tool's version but no `platforms.*` tables. On a multi-platform lock
  CI's locked install then fails with *"No lockfile URL found ... (--locked
  mode)"*. At the current mise floor `mise install` records every platform
  (`CONVENTIONS.md` -> "Adding a tool"); this entry repairs a lock written the
  old way.
- **Precondition:** the lock covers CI's `linux-x64` but its gitleaks or Trivy
  entry does not -

  ```sh
  if grep -qF 'platforms.linux-x64' mise.lock 2>/dev/null; then
    for t in aqua:gitleaks/gitleaks aqua:aquasecurity/trivy; do
      grep -qF "[[tools.\"${t}\"]]" mise.lock &&
        ! grep -qF "[tools.\"${t}\".\"platforms.linux-x64\"]" mise.lock && echo "${t}"
    done
  fi
  ```

  No output => already locked, or no multi-platform lock => no-op. Only these
  two aqua tools are checked: a `pipx:` or `npm:` entry legitimately has no
  platform tables, and keying on `linux-x64` alone keeps a platform an aqua
  tool has no build for from firing it forever.
- **Action:** read-then-propose. Run `mise lock --platform "${platforms}"`
  followed by each tool the precondition printed, with
  `platforms="$(sed -n 's/^\[.*platforms\.\([a-z0-9_-]*\).*/\1/p' mise.lock | sort -u | paste -sd, -)"`.
  Show that the
  `mise.lock` diff only adds lines, then commit it. **No history entry is
  earned.**

### v7.28.0 - keep the tags a 7.23.0 lock run wrote over SHA pins

- **What & why:** the v7.23.0 `actions.lock` entry told sync to leave the
  product's `@<sha> # vX.Y.Z` pins alone, while its lock run rewrote them to
  tags and locked only the tags. A repo that put the SHA pins back passes
  `gh actions-lock --verify`, but the runner refuses each such workflow at
  startup (0 jobs). A workflow no PR runs, such as a scheduled one, shows it
  only when it next runs. The v7.23.0 entry is fixed; this one reaches the
  repos that already ran it.
- **Precondition:** a workflow's `uses:` pinned to a full SHA that its own list
  under `workflows:` in `actions.lock` does not carry -

  ```sh
  test -f .github/workflows/actions.lock &&
    find .github/workflows/ -maxdepth 1 \( -name '*.yml' -o -name '*.yaml' \) |
    while read -r f; do
      listed="$(awk -v k="'.github/workflows/${f##*/}':" '
        /^[^[:space:]]/ { inwf = ($0 == "workflows:"); next }
        inwf && /:[[:space:]]*$/ { cur = ($1 == k); next }
        inwf && cur { print }' .github/workflows/actions.lock)"
      grep -v '^[[:space:]]*#' "$f" |
        grep -oE "uses:[[:space:]]*[\"']?[^[:space:]#\"']+@[0-9a-f]{40}" |
        sed -E "s/^uses:[[:space:]]*[\"']?//" | grep -v '/\.github/workflows/' |
        sed -E 's#^([^/]+/[^/@]+)[^@]*@#\1@#' |
        while read -r ref; do
          printf '%s\n' "${listed}" | grep -qF "'${ref}'" || echo "${f##*/}: ${ref}"
        done
    done
  ```

  No output => already migrated, or no lockfile => no-op. A SHA pin the lock
  run kept is on its workflow's list as `owner/repo@<sha>`, a path action's
  too, so it does not fire. A reusable workflow called from another repository
  is skipped: gh-actions-lock does not lock those (its README, "Limitations").
- **Action:** read-then-propose. Run
  `sh "${CLAUDE_PLUGIN_ROOT}/scripts/lock-workflows.sh"`; it rewrites each
  printed pin to the tag the lockfile records for it. Show the diff, call out
  each rewrite in the PR, and put back a `# zizmor: ignore[...]` it dropped. If
  it fails, change nothing and report why (scaffold MANIFEST -> "Lock every
  workflow you install or change").

  **No history entry is earned.**

### v7.27.0 - a release is one PR; the release ruleset stops asking for `ci` at creation

- **What & why:** `/steer:work promote` no longer opens a changelog cut PR into
  `main`. It commits the cut on the `release/vX.Y.Z` branch and opens the
  Release PR only; the merge-back brings the cut to `main`. GitHub applies a
  ruleset's status-check rule to a new branch's tip, and the cut is a commit no
  `ci` run has seen, so a `steer: release branches` ruleset applied before this
  version refuses the push (`Required status check "ci" is expected`).
- **Precondition:** either check prints a line -

  ```sh
  if ids="$(gh api 'repos/{owner}/{repo}/rulesets' --jq '.[] | select(.name == "steer: release branches") | .id')"; then
    for id in ${ids}; do
      if flag="$(gh api "repos/{owner}/{repo}/rulesets/${id}" \
        --jq '.rules[] | select(.type == "required_status_checks") | .parameters.do_not_enforce_on_create // false')"; then
        [ "${flag}" = true ] || echo stale-ruleset
      else
        echo unknown-ruleset
      fi
    done
  else
    echo unknown-ruleset
  fi
  grep -q 'cuts the changelog on `main`' infra/README.md 2>/dev/null && echo stale-readme
  ```

  No output => already migrated, or the repo has neither => no-op.
- **Action:** read-then-propose.
  - `stale-ruleset`: a sync edits no GitHub setting. Tell the dev to run
    `/steer:setup protect`, which reports the ruleset as `drifted` and, on a
    yes from a repo admin, sets `do_not_enforce_on_create: true` on its
    status-check rule; until then `promote` stops at the refused push. The
    pull-request rule and `ci` still bind every later push to a release branch.
  - `unknown-ruleset`: the rulesets could not be read (no `gh`, or no access).
    Say so and name `/steer:setup protect verify` as the check; never report
    this entry as applied.
  - `stale-readme`: in `infra/README.md`, propose the scaffold's step 3 of
    `## Release flow & promotion` in place of the repo's, carrying the
    product's own wording forward.

  A changelog cut PR still open from the old flow is the dev's to merge or
  close before the next `/steer:work promote`, which stops on it and asks.

### v7.26.0 - the `loop` skill retired; its Actions workflow is the repo's own

- **What & why:** the `loop` skill and its `steer-loop.yml` template are retired;
  `/steer:work drive` is the autonomous entry point, repeated by `/goal`,
  `/loop` or a cloud scheduled task. An installed `steer-loop.yml` keeps
  running - its prompt names only live skills - but nothing in steer verifies or
  updates it any more, and rule 53 now names `drive` as the way to loop.
- **Precondition:** `test -f .github/workflows/steer-loop.yml`.
- **Action:** ask the dev, never decide: **keep** it as the repo's own
  workflow (no change; steer no longer verifies or updates it), or **remove**
  it and re-run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/lock-workflows.sh"` so the
  lock matches the workflows left. Leave `policy/automation.yml` alone either
  way. Never delete the file without a yes. **No history entry is earned**
  unless it is removed: then the entry records who disarmed the loop and when.

### v7.25.0 - Dependabot groups security updates, and docker covers `apps/*`

- **What & why:** a `groups` entry without `applies-to` covers version updates
  only, so every Dependabot security update opened its own PR, each waiting for
  a review. The `docker` and `terraform` blocks had no groups at all, and
  `docker` at `directory: /` never saw the `Dockerfile` the scaffold puts in
  each `apps/<app>`. The template now gives every live block a `security`
  group (`applies-to: security-updates`, minor + patch), gives `docker` and
  `terraform` the `minor-and-patch` group, and points `docker` at
  `directories: [/, /apps/*]`. Additive reconciliation never edits inside an
  existing block, so a materialized `dependabot.yml` needs this entry.
- **Precondition:** checked per uncommented block - one lacks a security group,
  a `docker` or `terraform` block has no `groups:`, or `docker` sits at
  `directory: /` while an `apps/*/Dockerfile` exists -

  ```sh
  apps=$(find apps -mindepth 2 -maxdepth 2 -type f -name Dockerfile 2>/dev/null | grep -q . && echo 1)
  test -f .github/dependabot.yml && awk -v apps="$apps" '
    function close_block() {
      if (eco != "" && !sec) stale = 1
      if ((eco == "docker" || eco == "terraform") && !grp) stale = 1
    }
    /^[[:space:]]*- package-ecosystem:/ { close_block(); eco = $NF; sec = 0; grp = 0; next }
    /^[[:space:]]*applies-to:[[:space:]]*security-updates/ { sec = 1 }
    /^[[:space:]]*groups:/ { grp = 1 }
    eco == "docker" && apps && /^[[:space:]]*directory:[[:space:]]*\/[[:space:]]*$/ { stale = 1 }
    END { close_block(); if (stale) print "pending" }
  ' .github/dependabot.yml
  ```

  No output => already migrated, or no config => no-op (the
  `dependency-automation` capability creates a missing one from the template).
- **Action:** read-then-propose; show the diff and apply on a yes. For each
  uncommented `package-ecosystem` block:
  1. Under its `groups:` (add the key if absent), append the template's
     `security` group: `applies-to: security-updates`, `update-types: [minor,
     patch]`. If a group already sets `applies-to: security-updates`, leave
     that block alone.
  2. A `docker` or `terraform` block with no version-update group gets the
     template's `minor-and-patch` group.
  3. A `docker` block at `directory: /` becomes `directories: [/, /apps/*]`
     when the repo has an `apps/*/Dockerfile`; without one there is nothing
     under `apps/` to scan, so it stays. Any other `directory` value is the
     product's own choice: leave it.

  Carry every other key forward unchanged: schedules, limits, `ignore`
  entries, registries, the product's own groups and blocks. **No history entry
  is earned.**

### v7.24.0 - `ci:security` keeps Semgrep's matched source out of the CI log

- **What & why:** the Semgrep group printed Semgrep's text output, which quotes
  each matched line. A `generic.secrets` match put the secret in the job log,
  and GitHub's masking misses a long value the output wraps. The stage now
  writes Semgrep's JSON to a temp file outside the workspace, discards its
  stdout and stderr, and prints only rule id, path and line per finding; the
  exit code is unchanged. The script is not verbatim and the `security-gate`
  capability checks wiring only, so a repo carrying the older group never
  picks the fix up without this entry.
- **Precondition:** the script still runs Semgrep without the JSON file -

  ```sh
  test -f scripts/ci-security.sh && grep -q 'semgrep scan' scripts/ci-security.sh &&
    ! grep -q -- '--json --output' scripts/ci-security.sh && echo pending
  ```

  No output => already migrated, or no stage => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Section
  re-take of `scripts/ci-security.sh`: replace the region from
  `steer_ci_group 'semgrep` through its `steer_ci_endgroup` with the
  scaffold's Semgrep block, from the comment above its `STEER_SEMGREP_VERSION=`
  and `STEER_SEMGREP_EXCLUDE_NEWER=` lines through
  `[ "${rc}" -eq 0 ] || exit "${rc}"`: both pin lines, the `findings`
  temp file, both traps
  (`EXIT`, and `HUP INT TERM`), `rc=0`, the group with the extracted
  `listed` lines, and the error branches. Carry
  any flag the product added to its `semgrep scan` line (an extra `--config`,
  an `--exclude`) onto the new line; carry every other line forward unchanged.
  If a CI step writes a credential into a tracked file before `ci:security`,
  propose moving it after. Say in the PR that earlier CI logs may hold a
  secret Semgrep printed: deleting those runs' logs and rotating the
  credential are the dev's call, never the sync's.

  **No history entry is earned.**

### v7.24.0 - re-run the lockfile migration a 7.23.0 sync skipped

- **What & why:** the v7.23.0 `actions.lock` entry's precondition was
  `ls .github/workflows/*.yml .github/workflows/*.yaml && ...`. `ls` fails when
  either glob matches nothing, so it printed nothing in any repo without a
  `*.yaml` workflow - nearly all of them - and a sync read that as already
  migrated. That sync then stamped `spec/.version` at 7.23.0 or later, so no
  later sync walks the v7.23.0 entry again. Without a lockfile, the next
  workflow change fails CI's verify step once `ci.yml` sets
  `STEER_CI_ACTIONS_LOCK: verify`. The v7.23.0 precondition is fixed;
  this entry reaches the repos already stamped past it.
- **Precondition:** the repo has workflows and no lockfile - the same check as
  the v7.23.0 entry:

  ```sh
  find .github/workflows/ -maxdepth 1 \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null |
    grep -q . && [ ! -f .github/workflows/actions.lock ] && echo stale
  ```

  No output => already migrated, or no workflows => no-op.
- **Action:** if this sync already walked the v7.23.0 entry, whether the dev
  applied or declined it, list this one as covered by it and skip. Otherwise
  apply the action of the entry "v7.23.0 - shipped workflows use exact tags,
  locked in `actions.lock`", steps 1-5, as written there; skip any piece
  already present (additive reconciliation may have spliced
  `steer_ci_actions_lock`, the hygiene group or the `env:` already).

  **No history entry is earned.**

### v7.24.0 - `ci-iac.sh` runs yamllint when any one config exists

- **What & why:** the Ansible check ran yamllint only when
  `ls .yamllint .yamllint.yml .yamllint.yaml` succeeded, which needs all three
  files to exist, so a repo with one config never ran yamllint. The scaffold now
  tests each file. `scripts/ci-iac.sh` is materialized per repo, and capability
  repair only checks that it is present, so the fix needs this rewrite.
- **Precondition:** the old check is still in the script -

  ```sh
  grep -nF 'ls .yamllint .yamllint.yml .yamllint.yaml' scripts/ci-iac.sh 2>/dev/null
  ```

  No output => already migrated, or no stage => no-op.
- **Action - an in-file token rewrite** of `scripts/ci-iac.sh`; show the diff
  and replace only this line, keeping its indentation:

  ```sh
  if ls .yamllint .yamllint.yml .yamllint.yaml >/dev/null 2>&1; then
  ```

  with:

  ```sh
  if [ -f .yamllint ] || [ -f .yamllint.yml ] || [ -f .yamllint.yaml ]; then
  ```

  yamllint then runs for the first time in a repo with a config. Run
  `mise run ci:iac` and report what it finds in the PR: fixing a finding or
  relaxing the config is the dev's call, never the sync's.

  **No history entry is earned.**

### v7.23.0 - `ci:security` scans committed secrets with gitleaks

- **What & why:** the stage gained a gitleaks pass over every commit, run before
  the Node/Python check so every repo gets it. GitHub secret scanning on a
  private repo needs the paid Secret Protection add-on, so without this a
  private repo had no secret gate at all. The `security-gate` capability only
  checks wiring, so a repo already carrying the older script never picks it up.
- **Precondition:** the script exists without the secret pass -

  ```sh
  test -f scripts/ci-security.sh && ! grep -q gitleaks scripts/ci-security.sh && echo pending
  ```

  No output => already migrated, or no stage => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Section
  re-take of `scripts/ci-security.sh`: insert the scaffold's `gitleaks` group
  (comment, `steer_ci_group`, `gitleaks git --no-banner --redact --log-opts=HEAD .`,
  `steer_ci_endgroup`) directly after the `ci-lib.sh` source line, ahead of the
  stack check; carry every other line forward unchanged. Add
  `"aqua:gitleaks/gitleaks" = "latest"` to `mise.toml` `[tools]` beside the
  Trivy entry. Run `mise install`, which adds it to a committed `mise.lock` for
  every platform (`CONVENTIONS.md` -> "Adding a tool"), and commit the
  `mise.lock` diff, which only adds lines.
  Run `mise run ci:security` and report what it finds. A finding in history
  is a compromised secret: the dev rotates it, then its fingerprint goes in
  `.gitleaksignore`. A deliberate fake in a fixture takes a trailing
  `gitleaks:allow` comment, or a `.gitleaks.toml` path allowlist in a file
  with no comments. Both are the reviewer's call, never the
  sync's.

  **No history entry is earned.**

### v7.23.0 - shipped workflows use exact tags, locked in `actions.lock`

- **What & why:** GitHub Actions workflow lockfiles (GA 2026-10-28) record the
  commit every `uses:` runs, transitive dependencies included, in
  `.github/workflows/actions.lock`. The runner runs those commits and refuses a
  listed workflow whose action has no entry. The shipped templates now carry
  exact `vX.Y.Z` tags instead of `@<sha> # vX.Y.Z`: each repo generates its own
  lockfile, Dependabot regenerates its entries with each bump, and `ci:hygiene`
  checks it (`gh actions-lock --verify` in CI). Checked on a private repo on the
  Team plan before shipping.
- **Precondition:** the repo has workflows and no lockfile -

  ```sh
  find .github/workflows/ -maxdepth 1 \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null |
    grep -q . && [ ! -f .github/workflows/actions.lock ] && echo stale
  ```

  No output => already migrated, or no workflows => no-op.
- **Action:** read-then-propose, one PR; show each diff.
  1. **Steer-shipped workflows only** (`ci.yml`, `claude.yml`, `release.yml`,
     `merge-back.yml`, `steer-loop.yml`, `copilot-setup-steps.yml`): rewrite
     `uses: <action>@<40-hex sha> # vX.Y.Z` to `uses: <action>@vX.Y.Z`, keeping a
     `# zizmor: ignore[...]` as the trailing comment. Rewrite only where the
     comment names an exact version, and never change the version. Leave every
     other SHA pin, and every workflow the product wrote, to step 3.
  2. Splice `STEER_ACTIONS_LOCK_VERSION` and `steer_ci_actions_lock` from the
     template `scripts/ci-lib.sh`, and the `actions lockfile` group from
     `scripts/ci-hygiene.sh`. Give the hygiene step in `ci.yml` the template's
     `env:` - `GH_TOKEN: ${{ github.token }}` and `STEER_CI_ACTIONS_LOCK: verify`.
  3. Run `sh "${CLAUDE_PLUGIN_ROOT}/scripts/lock-workflows.sh"` and commit
     `actions.lock` with the workflows; list the locked commits in the PR. It also
     locks the product's own workflows, required because CI's verify step fails
     on any unlocked workflow, and rewrites `uses:` refs in every workflow: it
     narrows a partial tag (`@v4` -> `@v4.2.1`) and, where it finds one, turns
     a full-SHA pin into the tag at its commit (`@<sha> # v6.1.0` ->
     `@v6.1.0`), read from the commit, not the comment. Those rewrites are the only edits to the product's
     workflows this entry makes. Commit the `uses:` refs as it leaves them, show
     each rewrite in the diff and call it out in the PR, naming any tag that
     differs from the old comment. Never restore a SHA pin it rewrote: the
     lockfile records only the tag, `gh actions-lock --verify` still passes, and
     the runner refuses the workflow at startup. It drops the whole trailing
     comment on a line it rewrites; put a `# zizmor: ignore[...]` back. If it
     fails, drop this entry's changes and report why (scaffold MANIFEST -> "Lock
     every workflow you install or change"): step 2 without a lockfile turns CI red.
  4. If `gh api repos/{owner}/{repo}/actions/permissions --jq .allowed_actions`
     prints `selected`, warn in the PR: once a workflow is in the lockfile the
     allowed-actions list is matched against locked SHAs, so a tag entry such as
     `actions/checkout@v7` stops matching. The dev switches those to wildcards or
     SHAs before merge - a settings change, never made here.
  5. No history entry - CI scaffolding `/steer:sync` carries forward.

### v7.23.0 - `.claude/settings.json` retires the over-wide `Bash(git remote:*)` allow

- **What & why:** scaffolds before v3.10.0 allowed `Bash(git remote:*)`.
  v3.10.0 split it into the read-only `Bash(git remote -v)`,
  `Bash(git remote show:*)` and `Bash(git remote get-url:*)` allows plus denies
  for `set-url`, `add`, `remove` and `rename`. The settings reconcile only
  unions permission lists, so the wide allow survived every sync, and it still
  lets `git remote prune`, `set-head`, `set-branches` and `update` run without
  a prompt.
- **Precondition:** the installed file still allows the wide pattern -

  ```sh
  test -f .claude/settings.json && \
    python3 -c "import json,sys; p=json.load(open('.claude/settings.json')).get('permissions',{}).get('allow',[]); sys.exit(0 if 'Bash(git remote:*)' in p else 1)" && echo pending
  ```

  No output => already migrated, or no file => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. Remove
  `"Bash(git remote:*)"` from `permissions.allow` and add each of the three
  read-only allows it lacks. Leave every other entry. If the repo relies on an
  unprompted mutating `git remote` form (an ADR, or a script an agent runs),
  surface the conflict instead of applying.

  **No history entry is earned.**

### v7.23.0 - `.claude/settings.json` retires the wide `Bash(git add*.env*)` deny

- **What & why:** scaffolds before v3.8.0 denied `Bash(git add*.env*)`. v3.8.0
  narrowed it to `Bash(git add*.env)`, because the wide glob also
  matches the committed `.env.example`; `.env.local` and `.env.*.local` stay
  covered by the scaffold `.gitignore` and the `git add -f` / `--force` denies.
  The settings reconcile only unions permission lists, so the wide deny
  survived every sync, and `deny` outranks every `allow`: any `git add` that
  names `.env.example` is refused, which blocks the same-change `.env.example`
  update a new variable requires.
- **Precondition:** the installed file still carries the wide deny -

  ```sh
  grep -nF '"Bash(git add*.env*)"' .claude/settings.json 2>/dev/null
  ```

  No output => already migrated, or no file => no-op.
- **Action:** read-then-propose; show the diff and apply on a yes. In
  `permissions.deny`, replace `"Bash(git add*.env*)"` in place with
  `"Bash(git add*.env)"`, or drop it when the narrow entry is already there, so
  the file is never left without a `.env` deny. Leave every other entry. If
  the repo kept the wide deny on purpose (an ADR or a comment in the PR that
  added it), surface the conflict instead of applying.

  **No history entry is earned.**

### v7.22.0 - releases ship from a `release/*` snapshot, merge prod back into `main`, and need a PO and a dev

- **What & why:** `/steer:work promote` now opens the Release PR from a
  `release/vX.Y.Z` snapshot of `main`, not from `main`, so QA tests exactly what
  ships for as long as it takes while `main` keeps taking merges. While it is
  open the `release_hold` environment (default `non-prod`) runs the release
  branch; QA fixes are PRs into it with no fragment; after the merge
  `merge-back.yml` pushes a `merge-back/*` branch at prod's tip for a dev to
  merge into `main` with a merge commit; `ci:promotion` admits only `release/*`
  and `hotfix/*` into `prod` and fails a release that does not contain `prod`.
  Release and hotfix PRs need a PO team **and** a dev team approval (a
  repository ruleset); `prod` takes merge commits only, and `main` drops linear
  history so the merge-back lands. A dev or the PO runs `promote`.
- **Precondition:** the repo promotes through `prod` and lacks the gate -

  ```sh
  g="$(sed -n 's/^production_gate:[[:space:]]*//p' policy/delivery.yml 2>/dev/null)"
  [ "${g:-prod-branch-pr}" = prod-branch-pr ] && [ ! -f spec/workspace.yml ] &&
    ! grep -q 'ci:promotion' .github/workflows/ci.yml 2>/dev/null && echo stale
  ```

  No output => already migrated, or the repo has no `prod` gate => no-op.
- **Action:** read-then-propose; show each diff.
  - Repair the `promotion-gate`, `release-merge-back` and `release-hold`
    capabilities (`CAPABILITIES.md`), which add the three scripts,
    `merge-back.yml`, the `ci:promotion` task and step, the `release/**` and
    `edited` triggers in `ci.yml`, and `release_hold: non-prod`.
  - `scripts/ci-changelog.sh`: splice in the template's `release/*` base block
    (after the promotion-to-prod block) and its merge-back block (the
    `origin/prod` check just before `changed=`). Leave the rest as it is.
  - `policy/branch-protection.yml`: move the repo copy to `schema: 7` - set
    the top-level `required_linear_history: false`; add `delete_branch_on_merge:
    true` and `allow_merge_commit: true`; on the `prod` entry set `required_approving_review_count: 2`,
    `require_last_push_approval: true`, `required_linear_history: false`, and
    add `required_reviewers` (team slugs left `""` for `/steer:setup protect` to
    ask) and `allowed_merge_methods: [merge]`; add `release_branches`; add
    `require_last_push_approval: false` and `required_reviewers: []` to
    `profiles.solo`. Carry every value the repo
    changed forward.
  - `infra/README.md`: re-take the section from `## Release flow & promotion` to
    the next `## ` heading from the scaffold, carrying the product's own steps
    forward, and point the dev at its deploy-job contract - the product's deploy
    workflow must call `scripts/release-target.sh`; a sync never edits it.
  - Then name the human follow-ups in the PR: `/steer:setup protect apply`
    (the rulesets, linear history off on `main`, merge commits allowed, and
    `delete_branch_on_merge`, which deletes merged release, hotfix and
    merge-back branches; it asks for the PO and dev team slugs; both
    teams need Write), and that "Allow GitHub Actions to create and approve
    pull requests" stays off.
  - **Merge `prod` back into `main` once, before the first release.**
    `ci:promotion` fails a release that does not contain `prod`, and a `prod`
    built from squash or rebase copies of `main`'s commits does not
    (`git merge-base --is-ancestor origin/prod origin/main` fails). A human
    first reviews `git diff origin/main origin/prod`: a hunk only `prod` has is
    a fix `main` never got - land it on `main` by an ordinary PR. Then record
    `prod` as merged without changing `main`'s content: `git merge -s ours
    origin/prod` on a `merge-back/adopt` branch from `main`, through a PR into
    `main` merged with **Create a merge commit**. Say so in the PR rather than
    doing it.

  **No history entry is earned.**

### v7.21.0 - a workspace gets its own `ws:`-prefixed CI

- **What & why:** the `workspace` profile replaces the core `mise.toml` with one
  whose every task is `ws:`-prefixed, but it still installed the core `ci.yml`
  and the core commit hook. Both call unprefixed tasks (`mise run ci:hygiene`,
  `mise run pre-commit`) that a workspace never defines, so the required `ci`
  check failed on every PR and every `git commit` aborted. A workspace now runs
  `templates/github/workflows/ci-workspace.yml` as its `ci.yml`, backed by
  `ws:ci:hygiene`, `ws:ci:spec`, `ws:pre-commit`, `ws:check` and `ws:ci`.
- **Precondition:** a workspace that still runs the core tasks -

  ```sh
  test -f spec/workspace.yml && grep -q 'mise run ci:hygiene' .github/workflows/ci.yml 2>/dev/null && echo stale
  test -f spec/workspace.yml && ! { git grep -q --untracked --no-recurse-submodules -E "^[[:space:]]*(\[[[:space:]]*(tasks\.)?[\"']?ws:pre-commit[\"']?[[:space:]]*\]|[\"']?ws:pre-commit[\"']?[[:space:]]*=)" -- '*.toml' ||
    git -c core.quotePath=false ls-files --cached --others --exclude-standard | grep -Eiq '(^|/)ws/pre-commit(/_default)?(\.(sh|bash|zsh|ksh|fish|nu|ps1|cmd|bat|exe|com|vbs|py|rb|pl|php|lua|js|mjs|cjs|ts|mts))?$'; } 2>/dev/null && echo stale
  ```

  No output => already migrated, or not a workspace => no-op. The task may sit
  in any mise config file, a task include anywhere (`[task_config] includes`),
  or a file task, so the search covers every `.toml` the repo tracks or would
  add, never an ignored member checkout or a nested worktree; it counts a
  definition, never a mention in `depends` or a comment. It reads wider than
  `/steer:sync`'s capability scan, which looks only where mise does.
- **Action:** read-then-propose; show the diff.
  - `.github/workflows/ci.yml`: **whole-file re-take** from
    `${CLAUDE_PLUGIN_ROOT}/templates/github/workflows/ci-workspace.yml`. Carry
    forward any step or job the team added that is not in the core template,
    renaming a `mise run <task>` it calls to the workspace's `ws:` task.
  - `mise.toml`: splice in the template's verification block (`ws:ci:hygiene`
    through `ws:ci`, with its comment) just above `[tasks."convert:doc"]`.
  - Commit hook: if `.git/hooks/pre-commit` runs `mise run pre-commit`,
    regenerate it with `mise generate git-pre-commit --task=ws:pre-commit
    --write`; leave a foreign hook alone.
  - The code-stage scripts (`scripts/ci-deps.sh`, `ci-lint.sh`, `ci-typecheck.sh`,
    `ci-test.sh`, `ci-iac.sh`, `ci-image.sh`, `ci-security.sh`, `ci-coverage.sh`)
    no longer run. Offer to delete them; keep them if the dev prefers.

  **No history entry is earned.**

### v7.21.0 - CI stages fixed for monorepo coverage, accented paths and Dependabot

- **What & why:** three shipped stages misbehaved. `scripts/ci-coverage.sh`
  never failed in a Node monorepo: a per-package Vitest run writes lcov paths
  relative to the package, and diff-cover matched none of them to the diff.
  `scripts/ci-changelog.sh` counted an exempt `spec/` or `docs/` file with a
  non-ASCII name as shipping code, because git quotes such paths. And it failed
  every Dependabot npm, pip, docker or terraform bump - which carries no
  fragment and cannot take one - so `dependabot-auto-merge` never ran.
- **Precondition:** any of these prints `stale` -

  ```sh
  test -f scripts/ci-coverage.sh && ! grep -q 'rebased=' scripts/ci-coverage.sh && echo stale
  test -f scripts/ci-changelog.sh && ! grep -q 'core.quotePath=false' scripts/ci-changelog.sh && echo stale
  test -f scripts/ci-changelog.sh && ! grep -q 'STEER_CI_ACTOR' scripts/ci-changelog.sh && echo stale
  grep -q 'mise run ci:changelog' .github/workflows/ci.yml 2>/dev/null && ! grep -q 'STEER_CI_ACTOR' .github/workflows/ci.yml && echo stale
  ```

  No output => already migrated => no-op.
- **Action:** read-then-propose; show the diff, and leave the rest of each file
  as it is.
  - `scripts/ci-coverage.sh`: splice in the template's `rebased=` block (the
    comment, `mktemp`/`trap`, the loop and `reports="${rebased}"`) just before
    the `## Coverage` summary line.
  - `scripts/ci-changelog.sh`: replace each `git diff ` with
    `git -c core.quotePath=false diff `, and splice in the template's
    Dependabot block (`STEER_CI_PR_AUTHOR` + `STEER_CI_ACTOR`) just before the
    `steer_ci_base` call.
  - `.github/workflows/ci.yml`: add
    `STEER_CI_PR_AUTHOR: ${{ github.event.pull_request.user.login }}` and
    `STEER_CI_ACTOR: ${{ github.actor }}` to the `ci:changelog` step's `env:`, and in the `spec-drift` and `DESIGN.md` steps
    replace `git diff --name-only` with
    `git -c core.quotePath=false diff --name-only`.

  **No history entry is earned.**

### v7.20.0 - `ci:changelog` passes a hotfix back-port carrying its cut

- **What & why:** a `/steer:work --hotfix` PR into `prod` now cuts its own patch
  release, and its fix returns to `main` through a cherry-picked back-port PR.
  That PR changes shipping code but adds no fragment - the cut consumed it - so
  the old gate failed every back-port. `scripts/ci-changelog.sh` now passes a
  diff that adds a released version file (`.changes/*.md`).
- **Precondition:** the installed gate predates the cut check -

  ```sh
  test -f scripts/ci-changelog.sh && ! grep -q 'carries a release cut' scripts/ci-changelog.sh && echo stale
  ```

  No output => already migrated, or the repo has no changelog gate => no-op.
- **Action:** read-then-propose; show the diff. In `scripts/ci-changelog.sh`,
  splice the template's `cut=` block (the comment, the `git diff
  --diff-filter=A ... ':(glob).changes/*.md'` lookup and its early `exit 0`)
  in after the `.changie.yaml` check and before `changed=`. Leave the rest of
  the file as it is.

  **No history entry is earned.**

### v7.17.0 - `.claude/settings.json` stops enabling `typescript-lsp`

- **What & why:** the scaffold enabled `typescript-lsp@claude-plugins-official`
  alongside steer's own `typescript` language server (`plugin.json`
  `lspServers`). Both claim the same extensions, and when two enabled servers
  do, the first one registered handles them and the other never starts - so
  which server ran, and whether steer's `restartOnCrash: false` applied, was
  down to registration order. Steer's server now owns `.ts`/`.js`, as its
  `python` server already owns `.py`.
- **Precondition:** the installed file still enables the upstream plugin -

  ```sh
  grep -n '"typescript-lsp@claude-plugins-official": *true' .claude/settings.json 2>/dev/null
  ```

  No output => already migrated, or the dev disabled or removed it => no-op.
- **Action:** read-then-propose; show the diff. Remove only the
  `typescript-lsp@claude-plugins-official` key from `enabledPlugins`; leave
  every other plugin and the `claude-plugins-official` marketplace entry, which
  the other upstream plugins still need. The language server binary
  (`typescript-language-server`) must still be on `PATH`, as before.

  **No history entry is earned.**

### v7.12.0 - `.vscode/mcp.json` GitHub server drops the PAT prompt

- **What & why:** the scaffolded `.vscode/mcp.json` gave the `github` server its
  token through `Bearer ${input:github_pat}`. VS Code's Copilot harness, the
  default for new chat sessions from VS Code 1.142, does not forward servers
  that need a `${input:...}` value, so the GitHub server was missing from those
  sessions. The template now carries no token: VS Code signs in to GitHub's
  remote MCP server with the user's GitHub account. Tracked as issue #764.
- **Precondition:** the installed file still prompts for the PAT -

  ```sh
  grep -n 'input:github_pat' .vscode/mcp.json 2>/dev/null
  ```

  No output => already migrated, or the dev wired the token differently => no-op.
- **Action:** read-then-propose; show the diff. In `servers.github`, remove the
  `Authorization` header and the `headers` object if it is left empty. In
  `inputs`, remove the entry whose `id` is `github_pat`, and the `inputs` array
  if it is left empty. Leave every other server, header and input as it is.
  Tell the dev VS Code asks them to sign in to GitHub the first time the server
  starts; the PAT it stored for the old prompt is no longer used.

  **No history entry is earned.**

### v7.10.0 - Dependabot auto-merge moves into `ci.yml` and stops approving

- **What & why:** the standalone `dependabot-auto-merge.yml` approved with
  `GITHUB_TOKEN` after a wait, so a commit pushed onto the Dependabot branch in
  that window received the bot approval. It also needed the repo-wide "Allow
  GitHub Actions to create and approve pull requests" grant, which lets any
  workflow approve any PR. And it could never merge on a private GitHub Free
  repo, where no check can be required. It is now the `dependabot-auto-merge`
  job at the end of `ci.yml`: it runs after `ci` in the same run, refuses unless
  every commit on the PR is Dependabot's, and merges the tested head directly.
  It never approves, so under a review-requiring profile the bump waits for a
  human. Tracked as issue #736.
- **Precondition:** any of these fires -

  ```sh
  test -f .github/workflows/dependabot-auto-merge.yml && echo "standalone workflow present"
  grep -n '^actions_can_approve_pull_requests:' policy/branch-protection.yml 2>/dev/null
  grep -qE '^schema: *([89]|[1-9][0-9])' policy/branch-protection.yml 2>/dev/null ||
    grep -n '^allow_auto_merge:' policy/branch-protection.yml 2>/dev/null
  ```

  No output => already migrated, or the repo never had the exception => no-op.
  From schema 8 on, `allow_auto_merge` is a current key again (v7.37.0), so it
  does not fire this entry. When this fires, skip the older entries that edit the standalone workflow
  (v6.4.0, v7.2.1, v7.3.0, and step 4 of the SHA-pinning entry): this one
  deletes the file they edit.
- **Action:** read-then-propose; show the diff.
  - `.github/workflows/ci.yml`: splice in the `dependabot-auto-merge` job from
    `templates/github/workflows/ci.yml` after the last job, additively. Map each
    `GATING_CHECKS` entry the old workflow named beyond `ci` into the job's
    `needs` when it is a job in `ci.yml`. One that lives in another workflow
    cannot gate the merge this way; say so in the PR.
  - `git rm .github/workflows/dependabot-auto-merge.yml`. A repo that edited
    that file beyond `GATING_CHECKS` gets those edits named in the PR, not
    silently dropped.
  - `policy/branch-protection.yml`: remove the `allow_auto_merge` and
    `actions_can_approve_pull_requests` keys and the comment block above them,
    put the template's `# Review-gate exception:` comment in their place, and
    set `schema: 6` when the file says 4 or 5. At schema 8 or later keep
    `allow_auto_merge` and its comment.
  - Name `/steer:setup protect` as the follow-up: it reports a live "Allow
    GitHub Actions to create and approve pull requests" as drift and turns it
    off on confirmation. The repo-wide "Allow auto-merge" setting is no longer
    needed either; leave it unless the dev wants it off. If the repo's
    protection requires a review, tell the dev Dependabot patch/minor PRs now
    wait for a human approval.

  **No history entry is earned.**

### v7.8.0 - scaffold `mise.toml` adopts `min_version`, `usage`, `sources` and `--skip-deps`

- **What & why:** the CI workflow ran the test suite twice per PR - its Coverage
  step called `mise run ci:coverage`, whose `depends` re-ran `ci:test`, because
  mise dedupes dependencies only within one invocation. `ci:deps` likewise ran
  `pnpm install` up to three times. The scaffold now also declares task arguments
  with `usage` specs, and `ci:hygiene` validates the task graph.
- **Precondition:** any of these fires -

  ```sh
  grep -n 'run: mise run ci:coverage' .github/workflows/ci.yml 2>/dev/null
  grep -c '^min_version' mise.toml 2>/dev/null | grep -qx 0 && echo "mise.toml: no min_version"
  grep -n "markitdown'\s*$" mise.toml 2>/dev/null
  grep -L 'usage_' scripts/changelog-new.mjs 2>/dev/null
  ```

  No output => already migrated, or the repo rewrote these pieces => no-op for
  those pieces.
- **Action:** read-then-propose; show the diff, change only what is listed.
  - `.github/workflows/ci.yml`: `run: mise run ci:coverage` ->
    `run: mise run --skip-deps ci:coverage`. Only when the Test step
    (`mise run ci:test`) precedes it in the same job; otherwise leave it.
  - `mise.toml`: add `min_version = "2026.4.18"` as a top-level key above
    `[settings]` (keep a higher existing value). Add `timeout = "5m"` to
    `docker:up` (`ws:docker:up` in a workspace). Add the `sources` line from the
    template to `ci:deps` when the repo keeps the scaffold's `apps/` /
    `packages/` layout.
  - `convert:doc`: add `usage = 'arg "<file>" help="The document to convert"'`
    **and** append ` "{{usage.file}}"` to its `run` - **in the same edit**. A
    `usage` spec without the `run` change silently drops the file argument and
    breaks `/steer:spec intake`. A workspace's `convert:doc` must stay identical
    to the core one.
  - `changelog:new`: re-copy `scripts/changelog-new.mjs` from the scaffold
    **first** (it reads the `usage_*` variables), then add the template's
    `usage` block and description to the task. The `KIND` / `SLUG` / `BODY`
    form keeps working either way.
  - `scripts/ci-hygiene.sh`: splice the `mise tasks validate --errors-only`
    group in before the actionlint group, if the repo still runs the scaffold's
    stage script. Run `mise tasks validate` first and fix what it reports - a
    dangling `depends` there now fails CI.

  **No history entry is earned.**

### v7.4.0 - bundled workflows run on `ubuntu-26.04`, not `ubuntu-latest`

- **What & why:** GitHub moves `ubuntu-latest` to Ubuntu 26.04 between October 19
  and November 19, 2026 (actions/runner-images#14748), and warns on every run
  until then. The bundled workflows now name `ubuntu-26.04` explicitly, so the
  image is a reviewed choice rather than one that shifts under CI. actionlint's
  built-in runner list predates the label, so the scaffold also ships
  `.github/actionlint.yaml` declaring it - without that, `ci:hygiene` fails.
- **Precondition:** a bundled workflow still runs on `ubuntu-latest` - this fires:

  ```sh
  grep -l 'runs-on: ubuntu-latest' .github/workflows/ci.yml .github/workflows/claude.yml .github/workflows/copilot-setup-steps.yml .github/workflows/dependabot-auto-merge.yml .github/workflows/steer-loop.yml 2>/dev/null
  ```

  No output => already migrated, the files are absent, or the repo chose another
  runner => no-op.
- **Action:** an **in-file token rewrite** in each matched file: replace
  `runs-on: ubuntu-latest` with `runs-on: ubuntu-26.04`, nothing else. Workflows
  the product added are untouched. Copy
  `${CLAUDE_PLUGIN_ROOT}/templates/github/actionlint.yaml` to
  `.github/actionlint.yaml` if absent; if one exists, add `ubuntu-26.04` to its
  `self-hosted-runner.labels` list. Show the diff. A repo that depends on Ubuntu
  24.04-specific packages may pin `ubuntu-24.04` instead - say so, don't choose
  for it. **No history entry is earned.**

### v7.3.0 - `dependabot-auto-merge.yml` arms native auto-merge instead of polling

- **What & why:** the merge step looped `gh pr checks` + `sleep 30` on a hosted
  runner for up to 60 minutes, so every Dependabot PR paid for CI's whole
  wall-clock a second time in idle billed minutes. It now approves and arms
  GitHub's native auto-merge, so branch protection's required checks gate the
  merge, and it refuses to arm unless each `GATING_CHECKS` entry is required.
  Tracked as issue #687.
- **Precondition:** the workflow still carries the polling step - this fires:

  ```sh
  grep -l 'Wait for every check, approve, merge' .github/workflows/dependabot-auto-merge.yml 2>/dev/null
  ```

  No output => already migrated, the file is absent, or the repo rewrote the step
  => no-op.
  Superseded by the entry *Dependabot auto-merge moves into `ci.yml`*, whose
  precondition fires whenever this one does: skip this one. The re-take source
  named below no longer ships.
- **Action:** a **section re-take**. Replace the step from its `- name: Wait for
  every check, approve, merge (patch/minor)` line up to the next `- name:` with the
  step from `${CLAUDE_PLUGIN_ROOT}/templates/github/workflows/dependabot-auto-merge.yml`,
  and set the job's `timeout-minutes` to that file's `5`. Carry the repo's
  `GATING_CHECKS` value forward. Add `allow_auto_merge: true` to
  `policy/branch-protection.yml` if absent, and add each `GATING_CHECKS` entry to
  the default branch's `required_status_checks.contexts` if missing. Show the
  diff. Then name `/steer:setup protect` as the follow-up: until it enables
  "Allow auto-merge" and requires those checks, the step fails instead of merging.
  **No history entry is earned.**

### v7.3.0 - `ci.yml`'s advisory checks share one `advisory` job

- **What & why:** `design-lint`, `spec-drift` and `ai-slop` each ran as their own
  job on their own runner. GitHub bills every job rounded **up** to a whole minute,
  so three checks that take seconds cost three billed minutes per push - enough, on
  an agent-driven repo, to help exhaust the Actions budget. They are now steps of
  one `advisory` job with one checkout; each step still continues on error and
  writes its own summary and annotations, and spec-drift still runs on push to
  `main`. Tracked as issue #688.
- **Precondition:** any of the three old jobs is still present - this fires:

  ```sh
  grep -nE '^  (design-lint|spec-drift|ai-slop):' .github/workflows/ci.yml 2>/dev/null
  ```

  No output => already migrated, or the repo removed them => no-op.
- **Action:** a **section re-take**. Replace the region from the `# Advisory -`
  comment above `design-lint:` to the end of the `ai-slop` job with the `advisory`
  job from `${CLAUDE_PLUGIN_ROOT}/templates/github/workflows/ci.yml`. Everything
  outside it - the `on:` triggers, the `ci` job, any job the product added - is
  untouched. **Carry forward:** a check the repo made blocking (its
  `continue-on-error` dropped) stays a separate job or moves into `ci`, never into
  the advisory one; an edit to a check's own script carries into its step. If
  branch protection names one of the old job names as a required check, say so -
  that context no longer reports. Show the diff. **No history entry is earned.**

### v7.2.1 - `changelog:new` and `convert:doc` run under `cmd.exe` on Windows

- **What & why:** mise runs an inline task through `cmd.exe` on Windows. The
  scaffold's `changelog:new` was inline POSIX `sh` (`${KIND:?...}` expansions), so
  changie received the literal text and every Windows dev failed on their first
  fragment - which `ci:changelog` requires. `convert:doc` single-quoted
  `'markitdown[all]'`, and `cmd.exe` passes single quotes through, so uvx got an
  invalid requirement. Tracked as issue #671.
- **Precondition:** either task still carries the old text - this fires:

  ```sh
  grep -nE 'changie new -k "\$\{KIND|--from '"'"'markitdown\[all\]'"'"'' mise.toml 2>/dev/null
  ```

  No output => already migrated, or the repo rewrote the task => no-op.
- **Action:** copy `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/scripts/changelog-new.mjs`
  to `scripts/changelog-new.mjs` if absent. In `mise.toml`, replace **only** the
  matched `run` values:
  - `[tasks."changelog:new"]` -> `run = "node scripts/changelog-new.mjs"` (the
    whole multi-line `run = """..."""` body goes; the `description` stays).
  - `[tasks."convert:doc"]` -> `run = 'uvx --from "markitdown[all]" markitdown'`.

  Show the diff; leave every other task alone. Idempotent: once both are replaced
  the precondition is empty. **No history entry is earned.**

### v7.2.1 - `dependabot-auto-merge.yml` approves only after every check passed

- **What & why:** the shipped merge step approved the PR **first**, then waited on
  `gh pr checks --watch --required`. A non-required e2e job could still be running
  or failing when the bump merged, and `gh pr checks` reads a skipped check as
  green. The approval also needs "Allow GitHub Actions to create and approve pull
  requests", which nothing checked, so on most repos the step failed outright.
  Tracked as issue #660.
- **Precondition:** the workflow still carries the old step - this fires:

  ```sh
  grep -l 'gh pr checks "$PR_URL" --watch --required' .github/workflows/dependabot-auto-merge.yml 2>/dev/null
  ```

  No output => already migrated, the file is absent, or the repo rewrote the step
  => no-op.
  Superseded by the entry *Dependabot auto-merge moves into `ci.yml`*, whose
  precondition fires whenever this one does: skip this one. The re-take source
  named below no longer ships.
- **Action:** a **section re-take**. Replace the step from its `- name: Approve,
  wait for CI, merge (patch/minor)` line up to the next `- name:` with the step
  from `${CLAUDE_PLUGIN_ROOT}/templates/github/workflows/dependabot-auto-merge.yml`,
  and add that file's `timeout-minutes: 60` to the job. Carry forward any check the
  repo's old step named, into `GATING_CHECKS`. Show the diff. Then name
  `/steer:setup protect` as the follow-up for the Actions-approval setting - sync
  writes the file, it does not configure GitHub. **No history entry is earned.**

### v7.1.0 - unfilled `Q-001` placeholder seeds leave features past `draft`

- **What & why:** the feature-intent template seeds `## Open questions` with a
  `### Q-001 - [Anything ambiguous the PO needs to decide] <!-- steer:placeholder -->`
  example block (`status: open`, `impact: blocking`); `spec/vision.md` and
  `spec/PRODUCTIONIZATION.md` carry their own bracketed seed the same way. An
  open-question scaffold reconcile spliced that seed into features that were
  **already approved**, and
  nothing ever removes an unfilled one - an adopted repo was found with it in 23
  approved intents. steer's own readers skip the marker, but any consumer that
  doesn't know it reads each as an open blocking question, and the scaffolded
  `ci:spec` gate now fails on it. This is the complement of the fix that stopped
  reconciliation flagging the seed's *absence* (#231): nothing cleaned up its
  *presence*. Removal is a deletion, which additive reconciliation never does -
  and because `template-reconcile.sh` strips `steer:placeholder` lines from both
  sides, a removed seed is never proposed back.
- **Precondition:** the remover lists at least one seed (run from repo root):

  ```sh
  sh "${CLAUDE_PLUGIN_ROOT}/scripts/remove-question-seeds.sh" --list
  ```

  Empty output => no-op. It lists a seed only when its heading still carries its
  template's bracketed title **and** either its feature's `Status` is past `draft`
  or the same section already holds a real `### Q-NNN` question. A seed in a
  draft with nothing else is still the example and stays.
- **Action:** read-then-propose. Run the remover with no flag (it prints a
  unified diff and writes nothing), show it, and on a yes run it with `--apply`.
  Each seed block is deleted from its heading through its `_Resolution:_` line,
  with the surrounding blank lines collapsed to one. If the section's intro
  prose still says "the seed block below is marked ...", propose deleting that
  sentence in the same diff.
  **False-positive guard:** never delete a block whose title is not the
  bracketed template text - a real question someone wrote under the marker is
  hidden from every count, so propose dropping just the marker there instead,
  and name it in the PR. Nor one holding anything beyond the template's field
  bullets and `_Resolution:_` sentence. The remover enforces both - it matches
  the title by its text, so a seed written with the pre-ASCII em dash still
  qualifies - and reports each block it refuses on stderr; handle those by hand
  in the same PR, never by editing around the script. Idempotent: once applied, `--list` is empty.

### v7.1.0 - legacy `- [ ]` open questions become `### Q-NNN` blocks

- **What & why:** before the structured open-question format, a question was a
  bare `- [ ]` item under `## Open questions`. The v1.38.0 entry left converting
  them to `/steer:spec questions` "when it next touches a question", and the
  SessionStart hook counted them as backlog "for one deprecation window" that
  never ended. So a feature nobody revisited kept its checkboxes through every
  sync - an adopted repo was found with them in 23 of 26 intents after six syncs.
  A checkbox has no status, owner, gate, or date, so the staleness escalation
  could never see one, however old. The window is now **closed**: this entry
  converts them, and the hook reports any that remain on their own line instead
  of as backlog. **This supersedes the v1.38.0 entry's "opportunistic"
  clause.** Additive reconciliation cannot carry it: it rewrites lines a
  materialized file already has.
- **Precondition:** the converter lists at least one item (run from repo root):

  ```sh
  sh "${CLAUDE_PLUGIN_ROOT}/scripts/convert-legacy-questions.sh" --list
  ```

  Empty output => nothing to convert => no-op. It reports exactly the scope the
  hook flags: inside `## Open questions`, outside any `### ` block (a bullet in
  a block belongs to that question), bracketed `[placeholder]` items skipped.
- **Action:** read-then-propose, one pass over `spec/vision.md`,
  `spec/features/*/intent.md`, and `spec/PRODUCTIONIZATION.md`.
  1. Run the converter with no flag - it prints the proposed change as a
     unified diff and writes nothing. Show that diff.
  2. On a yes, run it again with `--apply`. Each item becomes a `### Q-NNN`
     block numbered after the file's highest id (an unfilled placeholder seed
     included, so a later seed removal can't collide), with `status: open`,
     `impact: non-blocking`, and a blank `owner:` / `required_before:` /
     `tracker:` - an honest "needs triage", never a guessed owner. Wrapped text
     after the question and any sub-bullets are kept as the block's context.
  3. `created:` is the author date of the **original checkbox line** (`git
     blame`), taken before the rewrite: afterwards, blame would date the new
     heading to this migration's commit and every old question would read as
     brand new. An uncommitted item gets a blank `created:` - **never today**,
     which would reset its clock and hide the rot. Say in the PR how many came
     out undated.
  4. If the section's own prose promises the old behaviour (for example "will
     convert them to structured `Q-NNN` entries as it touches them"), propose
     deleting that sentence in the same diff - it is no longer true.
  **False-positive guard:** never convert a `- [ ]` line outside `## Open
  questions` - `## PO acceptance`, acceptance criteria, and productionization
  checklists are gates `/steer:spec approve` ticks - and never a `- [x]` item.
  The converter enforces both; do not hand-edit around it.
  Idempotent: once applied, `--list` is empty.

### v7.0.0 - seven public skills: absorbed-skill invocations become front-door modes

- **What & why:** 7.0 cut the user-facing surface to seven skills - `setup`, `spec`,
  `work`, `audit`, `status`, `next`, `build` - and made the rest `user-invocable:
  false`, each reached as a **mode** of the door that absorbed it. The skills are
  unchanged and still do the same work; only the way in moved. A repo bootstrapped or
  synced before 7.0 carries the old invocations in its live prose - `/steer:init` in
  `CLAUDE.md`, `/steer:questions` in a feature's `intent.md`, `/steer:protect` in
  `policy/branch-protection.yml`'s header, `/steer:intake` in `mise.toml`'s
  `convert:doc` description - and **none of them resolves any more**: Claude Code
  matches a slash invocation against callable skills, and these are no longer in that
  set. These are neither new files (capability repair) nor new sections (additive
  reconciliation) - they are **rewrites of strings that already exist**, which only a
  migration may do. This is the one-shot, version-keyed carry-forward;
  `/steer:setup sync`'s invocation-hygiene step (`scripts/scan-invocations.sh`, the
  `absorbed-mode` class) is the standing backstop that derives the same front door
  from the same mode markers and catches later drift - but only across the three live
  instruction surfaces it scans (`CLAUDE.md`, `README.md`, the PR template). This
  entry is the **only** pass that reaches the rest: feature `intent.md` files,
  `mise.toml`, `policy/`, `spec/tracker.md`. `reference`, `report` and `loop`
  also went internal in 7.0 and are **deliberately absent** below: no door absorbed
  them, so no invocation string changed - the model still reaches them at the spelling
  already in the file. (The pre-rebrand `/e22-*` tokens are covered by the v2.0.0
  entry; the ledger walks oldest->newest, so that entry has already normalized them to
  `/steer:*` by the time this one runs, and both are idempotent.)
- **Precondition:** an absorbed skill's old invocation is still present outside
  append-only prose and the verbatim/generated set - this grep fires (run from repo
  root):

  ```sh
  grep -rIE '/steer:(init|adopt|sync|doctor|protect|questions|adr|intake|roadmap|issues|tidy|help|explain)([^a-z-]|$)' \
    --exclude-dir=.git --exclude-dir=node_modules . 2>/dev/null \
    | grep -vE '^(\./)?((spec|openspec/steer)/(history/|HISTORY\.md|AUDIT-REPORT\.md|DRIFT-REPORT\.md|decisions/|sources/[^/]+/|reference/)|\.agents/skills/|\.github/(copilot-instructions\.md|agents/|instructions/)|scripts/(scan-version-pins|version-policy|ci-lib)\.sh)'
  ```

  Empty output => already migrated (or a fresh post-7.0 repo) => no-op. The trailing
  filter carries both exclusions the action needs, so precondition and action see the
  same files and re-running is a true no-op. It anchors each excluded path at the
  **start of the line**, with `./` optional - `grep -r .` prefixes it on GNU and BSD
  grep but not on every implementation, and an unanchored path pattern would also
  match a file whose *content* happens to name `spec/history/`.
- **Action:** read-then-propose an **in-file token substitution** over every remaining
  file. Show the diff, then replace **only** these exact pairs. Old-token cells are
  shown **without** the leading `/` so this ledger file itself passes the
  phantom-skill lint guard; in a managed repo they carry the leading `/`, and the pair
  applies to that slash-prefixed form.

  | # | Old token | New | Lands in |
  |---|---|---|---|
  | 1 | `steer:init` (slash-prefixed) | `/steer:setup init` | CLAUDE.md, README.md, `mise.toml`, `spec/.version`, scaffold scripts |
  | 2 | `steer:adopt` (slash-prefixed) | `/steer:setup adopt` | same, plus `spec/PRODUCTIONIZATION.md` |
  | 3 | `steer:sync` (slash-prefixed) | `/steer:setup sync` | same, plus `scripts/ci-changelog.sh` |
  | 4 | `steer:doctor` (slash-prefixed) | `/steer:setup doctor` | CLAUDE.md, README.md |
  | 5 | `steer:protect` (slash-prefixed) | `/steer:setup protect` | README.md, `policy/branch-protection.yml` |
  | 6 | `steer:questions` (slash-prefixed) | `/steer:spec questions` | `spec/features/*/intent.md`, `spec/vision.md`, `spec/PRODUCTIONIZATION.md` |
  | 7 | `steer:adr` (slash-prefixed) | `/steer:spec adr` | CLAUDE.md, README.md, `.github/workflows/dependabot-auto-merge.yml` |
  | 8 | `steer:intake` (slash-prefixed) | `/steer:spec intake` | README.md, `mise.toml`, `spec/sources/README.md` |
  | 9 | `steer:roadmap` (slash-prefixed) | `/steer:spec roadmap` | `spec/tracker.md` |
  | 10 | `steer:issues` (slash-prefixed) | `/steer:work issues` | `spec/tracker.md`, `spec/PRODUCTIONIZATION.md`, PR template |
  | 11 | `steer:tidy` (slash-prefixed) | `/steer:work tidy` | CLAUDE.md, `spec/sources/README.md` |
  | 12 | `steer:help` (slash-prefixed) | `/steer:next capabilities` | CLAUDE.md, README.md |
  | 13 | `steer:explain` (slash-prefixed) | `/steer:status feature` | CLAUDE.md, README.md |

  Order does not matter - the thirteen tokens are distinct, and each is read straight
  after the colon. **Trailing arguments carry through the prefix**, because the door
  dispatches on the mode and passes the rest on: `/steer:adr accept 3` ->
  `/steer:spec adr accept 3`, `/steer:protect waive` -> `/steer:setup protect waive`,
  `/steer:issues publish-adoption` -> `/steer:work issues publish-adoption`,
  `/steer:sync --check` -> `/steer:setup sync --check`, `/steer:explain user-login` ->
  `/steer:status feature user-login`.

  **Scope - what is left alone, and why.** Two sets, both excluded from the
  precondition as well so the entry stays idempotent:

  - **Append-only prose**, where a past `/steer:adopt` records what was actually run:
    `spec/history/`, the frozen `spec/HISTORY.md`, `spec/AUDIT-REPORT.md`,
    `spec/DRIFT-REPORT.md`, `spec/decisions/` ADRs, the per-source directories under
    `spec/sources/*/`, and `spec/reference/`. `spec/sources/README.md` is **not** in
    that set - it is the live routing table for the directory, not a record.
  - **Verbatim and generated files**, which their own repair path replaces wholesale
    in the same sync rather than token-rewrites: the `.agents/skills/` tree and the
    three `.github/` Copilot artifacts (the `agent-surface-current` capability re-copies
    them), and `scripts/scan-version-pins.sh`, `scripts/version-policy.sh`,
    `scripts/ci-lib.sh`. Never hand-edit these here; a token rewrite would only make
    them differ from the plugin source and force a re-copy anyway.

  Everything else is rewritten in full, **including a dated mention inside an in-scope
  file** - `spec/PRODUCTIONIZATION.md`'s "Re-reconciled (2026-06-16, `/steer:adopt`
  resume)", a feature `intent.md`'s seeded "`/steer:questions` will convert them". The
  record stays true: it names the skill, and the skill did not change. A line-level
  carve-out was considered and rejected - it would leave matches the precondition
  still fires on, so the entry would re-propose itself on every sync.

  **False-positive guard:** the old token must come **directly after the colon** -
  never rewrite an already-migrated `/steer:setup init` (there `init` follows
  `setup `, not the colon) - and must be followed by a non-`[a-z-]` character, so
  `/steer:spec-scaffold` is never read as `steer:spec`. Idempotent: once applied the
  precondition is empty, so re-running is a no-op. Follow with additive
  [Template reconciliation](SPEC-FRAMEWORK.md) for any template-tracked file.

### v6.6.0 - `policy/org.yml` declares which org pack the repo follows

- **What & why:** the stack, useful-commands and infra-stack rules named one
  organisation's tools - Next/TS/Tailwind, Drizzle, OpenTofu on AWS, SSM
  Parameter Store - and every managed repo received them whether or not it was
  on that stack. Those three rules are now the **e22 org pack**, scoped
  `inject-when=org-e22`, and the core rules they left behind name no product:
  secrets say "the declared store", practices state each pattern as a principle.
  `policy/org.yml`'s `pack:` key selects the pack. An **absent** file reads as
  `e22`, so an existing repo receives exactly what it received before - this
  entry only makes the choice visible and editable.
- **Precondition:** the repo has a `policy/` directory (it was bootstrapped) and
  no org-pack declaration yet:

  ```sh
  test -d policy && ! test -f policy/org.yml && echo pending
  ```

  A repo with no `policy/` directory is `n/a` - seeding the whole directory is
  bootstrap's job, not this entry's.
- **Action:** copy `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/policy/org.yml` to
  `policy/org.yml` unedited, keeping `pack: e22`. Do **not** infer another value:
  the default is the repo's current behaviour, and changing packs drops the house
  stack rules, which is a decision for the dev and not a reconciliation. Say the
  file is new, what `pack: e22` delivers, and that any other value leaves the
  vendor-neutral core. Idempotent: once the file exists the precondition is
  false. **No history entry is earned** - this records existing behaviour.

### v6.5.0 - `policy/delivery.yml` declares how the repo delivers

- **What & why:** rule `45-delivery` -> Deployment & environments used to *impose* one delivery model - AWS,
  `non-prod`/`prod`, branch-driven promotion - on every managed repo, so a repo
  that deploys elsewhere, or nowhere, read a rule that was simply false about it
  and had no way to say so. The model is now **declared** in
  `policy/delivery.yml`: environments, what merging deploys, how production is
  approved, whether review apps exist, and what the repo reports to a human. The
  rule follows the file, and `/steer:setup protect` reads `production_gate` to decide
  whether a `prod` branch is expected here at all. An existing repo needs the
  file written with **today's behaviour as its values**, so nothing changes for it
  on upgrade.
- **Precondition:** the repo has a `policy/` directory (it was bootstrapped) and
  no delivery policy yet:

  ```sh
  test -d policy && ! test -f policy/delivery.yml && echo pending
  ```

  A repo with no `policy/` directory is `n/a` - seeding the whole directory is
  bootstrap's job, not this entry's.
- **Action:** copy
  `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/policy/delivery.yml` to
  `policy/delivery.yml` **unedited**, then reconcile its values against what the
  repo demonstrably does before proposing the diff - the point is to record
  today's behaviour, not to assign it the default:
  - no deploy workflow, or nothing deployed -> `environments: []`,
    `deploy_on_merge: none`, `production_gate: none`, `review_apps: false`;
  - a `prod` branch in `policy/branch-protection.yml`'s `protected_branches:`,
    or on the remote -> keep `production_gate: prod-branch-pr`;
  - a GitHub deployment environment with required reviewers and no `prod` branch
    -> `production_gate: github-environment`;
  - no Sentry DSN anywhere in the repo's config or `.env.example` ->
    `observability: []`, which is allowed and means "not wired yet".

  Say which values you inferred and from what, so the dev can correct one line
  instead of re-deriving the file. Idempotent: once the file exists the
  precondition is false, and a repo that has since edited it is never touched.
  **No history entry is earned** - this records existing behaviour rather than
  deciding anything.

### v6.4.0 - `dependabot-auto-merge.yml` gains the `checks`/`statuses` read scopes

- **What & why:** the shipped auto-merge workflow declares only `contents: write`
  and `pull-requests: write`. A Dependabot-triggered run gets **exactly** the
  permissions the workflow declares, and the step's `gh pr checks` resolves the
  GraphQL `statusCheckRollup` field, which reads check runs (`checks`) and commit
  statuses (`statuses`). With neither granted the field is inaccessible and the
  step exits 1 - so the job approves the PR, then dies: `Resource not accessible
  by integration (node.statusCheckRollup...)`. Every managed repo sees a red
  Actions run on its first Dependabot PR, and the bump never merges. Tracked as
  issue #566.
- **Precondition:** the workflow exists and its `permissions:` block is missing
  either scope - this fires:

  ```sh
  test -f .github/workflows/dependabot-auto-merge.yml &&
    { grep -q 'checks: read' .github/workflows/dependabot-auto-merge.yml || echo pending; } &&
    { grep -q 'statuses: read' .github/workflows/dependabot-auto-merge.yml || echo pending; }
  ```

  A repo without the file is `n/a` - creating it is
  [`CAPABILITIES.md`](CAPABILITIES.md)'s `dependency-automation` repair, not this
  entry's.
  Superseded once the entry *Dependabot auto-merge moves into `ci.yml`* fires:
  skip this one then.
- **Action:** add the two read scopes to the **top-level** `permissions:` map,
  leaving the existing write scopes alone:

  ```yaml
  permissions:
    contents: write
    pull-requests: write
    checks: read
    statuses: read
  ```

  Show the diff. Only this file, only that map - a workflow the product wrote is
  theirs. Idempotent: once both scopes are present the precondition is false.
  **No history entry is earned** - CI scaffolding `/steer:sync` carries forward.

### v6.4.0 - OpenSpec repos: steer's artifacts move under `openspec/steer/`

- **What & why:** a repo whose spec spine is OpenSpec keeps three artifacts
  OpenSpec does not model - the ADR log, the tracker declaration and the app
  guide. A repo carrying them in a thin `spec/` beside `openspec/` has two spine
  directories and no way to tell which is truth. They belong in **one** place,
  namespaced under `openspec/steer/` so the `openspec` CLI (which regenerates
  `openspec/AGENTS.md` wholesale and relocates whole change directories on
  archive) cannot claim the path. **Native repos are untouched** - `spec/` stays
  exactly as it was; this entry fires only where `openspec/` exists.
- **Precondition:** an OpenSpec repo still carrying any of the three at the old
  path - this fires:

  ```sh
  { test -f openspec/project.md || test -d openspec/specs || test -d openspec/changes; } &&
    { test -f spec/tracker.md || test -d spec/decisions || test -d spec/app; } && echo pending
  ```

  No `openspec/` => no-op, and this is the common case. If **both** locations
  hold a `tracker.md`, do **not** merge: surface the conflict and let the dev
  pick which is current - the hooks read the `openspec/steer/` one.
- **Action:** `git mv` each artifact that exists (never copy+delete - history
  follows the file), creating `openspec/steer/` first:

  ```sh
  mkdir -p openspec/steer
  git mv spec/tracker.md   openspec/steer/tracker.md     # if present
  git mv spec/decisions    openspec/steer/decisions      # if present
  git mv spec/app          openspec/steer/app            # if present
  ```

  Then an **in-file token rewrite** across the repo's tracked text files for
  exactly these pairs - never a broader match, and never inside `CHANGELOG.md`
  or `spec/HISTORY.md` / `spec/history/`, whose entries are historical record:

  | Old | New |
  |---|---|
  | `spec/tracker.md` | `openspec/steer/tracker.md` |
  | `spec/decisions/` | `openspec/steer/decisions/` |
  | `spec/app/` | `openspec/steer/app/` |

  Typical hit sites: `CLAUDE.md`, `README.md`, `ARCHITECTURE.md`, the PR
  template, and any ADR cross-references inside the moved files themselves.
  Show the diff before applying.

  Finally, if `spec/` is now empty of everything but an unused `.version` stamp,
  leave it - removing the last of a repo's `spec/` is the dev's call, not a
  migration's. Idempotent: once the old paths are gone the precondition is
  false, so re-running is a no-op.

  **On the version stamp:** an OpenSpec repo that never had a `spec/` has no
  `spec/.version` for `/steer:sync` step 3 to read, so it reports `unstamped` and
  walks the ledger from the beginning. That is safe, not a bug - every
  native-spine entry above no-ops on its own precondition, which tests for files
  such a repo does not have. Giving the OpenSpec shape a stamp of its own is
  follow-up work, not part of this move.

### v6.3.0 - every repo gets a real `CHANGELOG.md` (changie fragments)

- **What & why:** the standard has always said the release changelog is the
  curated `CHANGELOG.md` - rule `45-delivery` says it to every session,
  `CONVENTIONS.md` records the decision not to derive it from commit types, and
  the scaffold even shipped a `CHANGELOG.md merge=union` driver for it. Nothing
  ever installed the file. So every managed repo carried the rule and the merge
  driver for a changelog that did not exist. Entries now live as **one fragment
  per change** under `.changes/unreleased/` and `changie merge` assembles
  `CHANGELOG.md`; one file per change is also what removes the merge conflict the
  union driver was there to paper over - union is line-based and splices
  multi-line entries together wrongly.
- **Precondition:** `.changie.yaml` is absent. A repo that already has one is
  `n/a` - the config is the product's to tune, and is never re-copied over.
- **Action:** read-then-propose, show the diff.
  1. **Install** `changie.yaml` -> `.changie.yaml`, `changes/header.tpl.md` ->
     `.changes/header.tpl.md`, and `changes/unreleased/.gitkeep` from the
     scaffold (dotfiles ship without the leading dot - rename on copy).
  2. **An existing hand-written `CHANGELOG.md` is history the repo wants.** Do
     **not** parse, split, or import it - its shape is unknown and a bad split
     loses content silently. Rename it to `CHANGELOG-archive.md`, add a line to
     `.changes/header.tpl.md` pointing at it, and start fragments from empty.
     Say plainly in the PR that older entries live in the archive.
  3. **Wire the gate:** add `changie = "1.26.0"` to `[tools]` (with a committed
     `mise.lock`, `mise install` adds it for every platform: `CONVENTIONS.md`
     -> "Adding a tool"), the
     `changelog:new` / `changelog:merge` tasks and the `ci:changelog` task to
     `mise.toml` (adding `ci:changelog` to the `ci` task's `depends`), copy
     `scripts/ci-changelog.sh`, and add the `Changelog fragment` step to
     `.github/workflows/ci.yml`. `scripts/ci-lib.sh` gains `steer_ci_base()` -
     splice it in additively if the file already exists.
  4. **Drop `CHANGELOG.md merge=union`** from `.gitattributes` if present. It is
     dead under fragments, and leaving it invites the splice it used to cause.
  5. **No history entry is earned** - repo scaffolding `/steer:sync` carries
     forward. The changelog's own first fragment is the record.

### v6.2.0 - the shipped workflows are hardened (SHA pins, least privilege)

- **What & why:** the five shipped workflow templates referenced actions by tag
  (`@v7`, `@v1`), declared no `permissions:` in `ci.yml`, left the checkout
  credential persisted in every job, and gated Dependabot auto-merge on
  `github.actor` - which names the *last* actor to touch the context, not the PR
  author, so a crafted HEAD commit can make it read `dependabot[bot]` while the
  rest of the branch is the attacker's. A tag is a moving pointer the upstream
  owner can repoint at any commit, so every managed repo was executing whatever
  that tag meant on the day CI ran. These are copied into every managed repo, so
  one flaw multiplies across the org. Tracked as issue #492.
- **Precondition:** any steer-shipped workflow still references an action by tag
  while `.github/workflows/actions.lock` is absent, **or**
  `dependabot-auto-merge.yml` still contains `github.actor ==` - either check
  prints a line:

  ```sh
  [ ! -f .github/workflows/actions.lock ] &&
    grep -nE 'uses: [^@]+@v[0-9]' .github/workflows/ci.yml \
      .github/workflows/claude.yml .github/workflows/copilot-setup-steps.yml \
      .github/workflows/dependabot-auto-merge.yml \
      .github/workflows/steer-loop.yml 2>/dev/null
  grep -nF 'github.actor ==' .github/workflows/dependabot-auto-merge.yml 2>/dev/null
  ```

  No output => already migrated. A repo with none of those files is `n/a`.
- **Action:** read-then-propose, show the diff. **Only** the five steer-shipped
  files above; a workflow the product wrote is theirs, and hardening it is a
  suggestion to make in the PR description, never an edit.
  1. **Superseded - skip this step.** Leave tag refs as they are; the
     "shipped workflows use exact tags" entry locks them, and a SHA written here would
     only be rewritten back to its tag. Historical text, kept for the record:
     **Pin each `uses:` to a commit SHA with a `# vX.Y.Z` trailing comment.**
     Resolve the SHA **live** (`gh api repos/<owner>/<repo>/git/ref/tags/<tag>`,
     dereferencing an annotated tag via `git/tags/<sha>`) - never copy a SHA from
     this entry or from memory, which is how a stale or wrong pin spreads. **Never
     move a pin backwards:** a repo whose Dependabot has already advanced an action
     past the template's version keeps its newer pin. Unpinned refs only.
  2. **`ci.yml` gains a top-level `permissions: contents: read`** if it declares
     none. A job that already declares its own keeps it.
  3. **Add `persist-credentials: false`** to each `actions/checkout` in `ci.yml`
     and `copilot-setup-steps.yml`. **Not** in `claude.yml` or `steer-loop.yml` -
     `claude-code-action` carries no checkout of its own and writes through the
     workspace that step creates, so dropping the credential can break its
     delivery; those two keep a `# zizmor: ignore[artipacked]` with the reason
     inline. If a product added a checkout to a job that pushes, leave it and say so.
  4. **`dependabot-auto-merge.yml`:** replace `github.actor == 'dependabot[bot]'`
     with `github.event.pull_request.user.login == 'dependabot[bot]'`, and move
     `${{ steps.metadata.outputs.update-type }}` out of the `run:` body into an
     `env:` entry referenced as `$UPDATE_TYPE` (a `${{ }}` inside `run:` is
     substituted before the shell sees it).
  5. **No history entry is earned** - CI scaffolding `/steer:sync` carries forward.

  **Maintenance note to pass on:** once these land in a repo, its **own**
  Dependabot keeps the pins current - the shipped `dependabot.yml` has
  `package-ecosystem: github-actions` at `directory: /`, which covers
  `.github/workflows/`. Nothing further is needed per repo.

### v6.2.0 - CI skips draft PRs and supersedes its own in-flight runs

- **What & why:** the shipped `ci.yml` ran every job on every push to every PR,
  draft or not, and never cancelled a superseded run. On an agent-driven branch
  that pushes several commits a minute, that is the single largest consumer of a
  repo's Actions minutes, and almost all of it is spent on work that is not
  finished being written. CI now skips while a PR is a draft and starts on
  `ready_for_review`, and a PR's own in-flight run is cancelled when it is pushed
  again. `main` is deliberately excluded from the cancellation - every trunk
  commit keeps its own conclusive run.
- **Precondition:** `.github/workflows/ci.yml` exists **and**
  `grep -q 'ready_for_review' .github/workflows/ci.yml` does **not** fire.
  A repo with no `ci.yml` is `n/a`.
- **Action:** read-then-propose, show the diff first. Four edits to `ci.yml`:
  1. **`on.pull_request` gains a `types:` list** - `[opened, synchronize,
     reopened, ready_for_review]`. All four are required: naming `types` at all
     *replaces* the defaults, so omitting the first three would stop CI running on
     pushes. If the repo already declares `types`, union it with these rather than
     replacing the product's own entries.
  2. **A top-level `concurrency:` block** keyed on the workflow + ref, with
     `cancel-in-progress` true only for `pull_request`. If the repo already has a
     `concurrency:` block, **leave it alone and say so** - that is a product
     decision about its own runs.
  3. **Each job gains a draft guard** - `github.event_name != 'pull_request' ||
     github.event.pull_request.draft == false`. A job that already has an `if:`
     gets the clause **&&-ed onto its existing condition**, never replaced.
  4. Leave any product-added job's `if:` untouched unless the team asks.

  **Do not add `paths-ignore` while here**, however tempting as a further saving:
  a workflow that never fires leaves the required check **absent**, which - unlike
  `skipped` - never satisfies branch protection, and the PR is unmergeable with no
  visible cause.

  **Pair it with the skill side.** A repo on an older plugin whose `/steer:work`
  does not run `gh pr ready` before watching CI will see `finish` read a *skipped*
  check as green. The plugin ships both halves together, so a repo that takes this
  workflow edit from a current plugin already has the matching skill; call it out
  if you are applying the edit by hand against an older one. (A current
  `finish` readies a PR only after a clean code gate, then watches the run
  `ready_for_review` starts and never reads a skipped check as green.)

  **No history entry is earned** - CI scaffolding `/steer:sync` carries forward.

### v6.2.0 - the `ci` job's inlined steps -> `mise run ci:*` tasks

- **What & why:** the body of the required `ci` check lived only inside
  `.github/workflows/ci.yml` - stack detection, the test contract, pytest's exit-5
  handling, the changed-line coverage gate - so it was reachable **only** by a
  GitHub runner. A contributor could not run the gate that decides their PR, and an
  org that exhausts its Actions minutes loses the ability to validate a repo at all.
  The logic now lives in `scripts/ci-*.sh`, invoked by `ci:*` tasks in `mise.toml`;
  the workflow calls those same tasks. One definition, two entry points - `mise run
  check` (fast) and `mise run ci` (the whole required check) reproduce CI exactly
  rather than approximating it. This is a **section re-take**: the steps are
  replaced wholesale, because no set of old->new token pairs describes turning
  ~200 lines of inlined bash into eight task invocations.
- **Precondition:** `.github/workflows/ci.yml` exists **and**
  `grep -q 'steps\.detect\.outputs' .github/workflows/ci.yml` fires (the old
  inlined body). A repo whose `ci.yml` already calls `mise run ci:` is done and
  skips. A repo with no `ci.yml` is `n/a` - creating one is
  `drift-gate`'s repair path in [`CAPABILITIES.md`](CAPABILITIES.md), not this entry.
- **Action:** read-then-propose, show the diff first. The three parts land
  **together** - a `ci.yml` calling tasks that do not exist fails every PR.
  1. **Install the stage scripts.** Copy the nine
     `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/scripts/ci-*.sh` files to `scripts/`.
     `ci-lib.sh` is verbatim; the eight stage scripts are the product's to adapt
     afterwards.
  2. **Add the tasks.** Splice the `ci:*`, `check` and `ci` task blocks from
     `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/mise.toml` into the repo's
     `mise.toml` - additive, and skip any task name the repo already defines
     (a product that already had its own `check` keeps it; report the collision
     rather than overwriting a task the team wrote).
  3. **Re-take the `ci` job's steps.** The bounded region runs from the
     `- name: Setup mise` step to the end of the `ci` job (the line before the first
     advisory job - `design-lint`, or `advisory` once that migration ran). Replace it
     with the current template's version. Everything outside that region is
     untouched - the `on:` triggers, the advisory checks, and any job the product
     added.

     **Carry forward:** any product-specific step inside the region that is not one
     of the replaced stock steps (a deploy preflight, an extra linter, a secret
     fetch). Re-add it after the matching `mise run ci:*` step, or better, fold it
     into the corresponding `scripts/ci-*.sh` so the local gate runs it too - name
     that choice in the proposal rather than deciding silently.
  4. **No history entry is earned.** This is scaffolding `/steer:sync` carries
     forward, not a product-level event.

  **False-positive guard:** do not rewrite `steps.detect.outputs` mentions in
  append-only or provenance prose - `spec/history/` entries, ADRs under
  `spec/decisions/`, `spec/AUDIT-REPORT.md` - where the mention records what was
  true at the time.

### v6.0.0 - Copilot prompt files -> the cross-tool `.agents/skills/` tree

- **What & why:** the non-Claude skill surface was
  `.github/prompts/steer-<skill>.prompt.md` - one **intent capsule** per skill,
  carrying a purpose, a when-to-use and an argument list, then deferring: "the fully
  authored procedure lives in the steer plugin's `skills/<name>/SKILL.md`", a file the
  Copilot reader cannot open. That indirection existed because `SKILL.md` was assumed
  to be a Claude-Code-only format. It no longer is: the
  [Agent Skills](https://agentskills.io) format is an open standard, and GitHub
  Copilot (CLI, VS Code, JetBrains, cloud coding agent, code review), Cursor, Gemini
  CLI and Codex all discover project skills in **`.agents/skills/`**. So the surface
  now ships the **real skill bodies** - full procedures, guardrails and mode files -
  in one tree every agent reads, instead of a lossy per-surface rendering. The old
  path must be removed, not merely superseded: two skill surfaces claiming the same
  `/steer-<skill>` names is worse than one.
- **Precondition:** `.github/prompts/` exists (with `steer-*.prompt.md` files in it).
  A repo that never installed the Copilot surface is `n/a` and skips this entirely.
- **Action:** read-then-propose, show the file list first.
  1. **Install the new tree.** Copy `${CLAUDE_PLUGIN_ROOT}/templates/agents/skills/`
     to `.agents/skills/` **verbatim** - it is `Verbatim: yes` under
     `agent-surface-current`, so copy, never reconcile. This is what
     `/steer:sync` does on its own once the directory exists; the migration exists to
     create it the first time.
  2. **Delete `.github/prompts/`** - the whole directory, but **only** the
     `steer-*.prompt.md` files and, if nothing else remains, the directory itself. A
     prompt file the team wrote that is *not* `steer-`-prefixed is theirs: leave it,
     and leave the directory standing around it.
  3. **Rewrite the two live pointers** - an in-file token rewrite, only in these
     files, which additive reconciliation cannot reach:

     | File | What changes |
     |---|---|
     | `.vscode/settings.json` | the comment above the Copilot toggles naming the per-skill prompt-file slash-commands -> the `.agents/skills/` tree. `chat.promptFiles` itself **stays on** - it governs any prompt files the team keeps, which this migration does not touch. |
     | `.gitignore` | if a previous cleanup added `.agents/`, remove that line - the skill tree is committed, not local state. Most repos have no such line; skip when absent. |

  4. **No history entry is earned.** This is a surface swap that `/steer:sync`
     performs, not a repo-level event - see `agent-surface-current`'s "Repair".

  **False-positive guard:** do not rewrite `.github/prompts/` mentions inside
  append-only or provenance prose - `spec/history/` entries, ADRs under
  `spec/decisions/`, `spec/AUDIT-REPORT.md` - where the mention records what was
  true at the time.

### v6.0.0 - `export GITHUB_PAT` -> the plugin's `github_pat` config value

- **What & why:** the bundled `github` MCP server authenticated with
  `Bearer ${GITHUB_PAT}`, resolved from whatever shell launched Claude Code, so the
  repo README told every teammate to `export GITHUB_PAT` from `~/.zshrc` /
  `~/.bashrc` on every machine. The plugin now declares a `userConfig` field
  `github_pat` (`sensitive: true`) and `.mcp.json` reads `${user_config.github_pat}`:
  Claude Code prompts once at install and stores the value in the macOS Keychain, or
  in `~/.claude/.credentials.json` where no supported keychain exists. **This is a
  break for anyone who already had it working** - the shell export stops being read
  on update, and `github` reports disconnected until the token is supplied to the
  plugin. A materialized repo whose README still says "export it from your shell rc"
  is instructing the reader to do the thing that no longer works, which is what earns
  a ledger entry rather than just a changelog line.
- **Precondition:** `README.md` still carries the pre-change wording. A repo whose
  README never documented the GitHub MCP server is `n/a` and skips this. Once
  applied, re-running is a no-op - the match is **case-sensitive on purpose**, so
  the post-migration `github_pat` / `github_pat_...` spellings do not re-trigger it:

  ```sh
  grep -n 'GITHUB_PAT' README.md 2>/dev/null
  ```
- **Action - an in-file token rewrite,** read-then-propose, in `README.md` only:

  | Old | New |
  |---|---|
  | `${GITHUB_PAT}` | `${user_config.github_pat}` |
  | "export a `GITHUB_PAT`" / "Export it from your shell rc (`~/.zshrc` / `~/.bashrc`): `export GITHUB_PAT=...`" | "supply the steer plugin's `github_pat` config value" / "Give it to the plugin when Claude Code prompts at install, or set it later with `claude plugin install steer@e22-plugins --config github_pat=...`" |
  | "does **not** consume ... `GITHUB_PAT`" | "does **not** consume ... its `github_pat` config value" |

  Apply all three rows: two of them sit **outside** the "GitHub MCP server"
  section (the quickstart line and the GitHub-Actions paragraph), so re-taking
  that section alone leaves the precondition firing. The current
  `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/README.md` carries the post-change
  wording for every one of them.

  **Tell the human the out-of-repo half.** No file edit restores their access: they
  must supply the token to the plugin once per machine. Say so explicitly - this is
  the only migration in this ledger whose completion is not visible in the tree.

  **False-positive guard:** leave `GITHUB_PAT` alone inside append-only or
  provenance prose (`spec/history/`, ADRs under `spec/decisions/`,
  `spec/AUDIT-REPORT.md`), and inside any GitHub Actions workflow - a repo may use a
  same-named CI secret, which this change does not touch.

### v5.0.0 - `feature_status` narrows to `draft, approved, live`

- **What & why:** a feature's spec `> Status:` used to carry five values
  (`draft, approved, implemented, validated, live`) and was declared *derived*
  from the issue `steer:state` - but it was stored in `intent.md` and hand-edited, so
  it was a derived value nobody recomputed. Seven of the crosswalk's nine rows added
  no information the issue did not already hold, while every merge, close, and reopen
  had to be replayed by hand into a second file. `implemented` and `validated` are
  therefore **retired**: they were pure mirrors of issue `validate`/`done`. The spec
  now stores only the two facts no issue state implies - the PO approved this scope
  (`approved`) and users can see it (`live`) - so `Status:` moves at exactly two human
  events and a merged PR can no longer leave it stale.
- **Precondition:** apply only if some `spec/features/*/intent.md` carries
  `> Status: implemented` or `> Status: validated`, **or** its `> Status:` line still
  lists the five-value enum. A spine whose intents are all already
  `draft`/`approved`/`live` **and** whose template line reads the three-value enum is
  migrated; skip it.
- **Action:**
  1. **Rewrite the retired values**, one file at a time, mapping by what the value
     actually meant:
     - `Status: implemented` -> **`approved`** (it was built but not released; the
       build is the issue's business, and the scope approval is what the spec holds).
     - `Status: validated` -> **`approved`** - *unless* the feature is genuinely
       released to users, in which case **`live`**. Do **not** assume accepted ==
       released; `validated` conflated the two, which is why it is going away. When
       the release state is not evident from the repo (no deploy, no release notes in
       `/spec/app/`, no `live` sibling), take `approved` and **say so in the sync PR**
       so a human can promote it - never guess `live`.
  2. **Rewrite the enum hint** on the `> Status:` line of every `intent.md` and of
     `spec/features/*/intent.md` templates carried locally: the five-value list
     becomes `draft | approved | live`, with the parenthetical from
     `${CLAUDE_PLUGIN_ROOT}/templates/spec/feature-intent.md` (product state only -
     delivery progress lives on the tracker issue).
  3. **Touch no issue.** This migration is spec-side only: `steer:state` markers are
     already the lifecycle store and are correct as they stand. A feature whose intent
     now reads `approved` while its issue reads `done` is the **intended** pairing, not
     drift to repair.
  4. **Leave the PO-acceptance checkboxes alone**, including *PO validated the working
     demo* - that record moves to the checkbox and is unaffected by the `Status:`
     rewrite.
- **Polyrepo:** `spec/features/**` is the **workspace's**, so a member applies none of
  this locally - resolve the workspace and migrate there, or note it in the PR when
  `workspace.path` does not resolve.

### v4.0.0 - `spec/HISTORY.md` -> `spec/history/`, one immutable file per entry

- **What & why:** the action history was a single append-only, newest-first file, so
  **every** PR inserted its entry at the same anchor (the top of `## Entries`) and every
  pair of concurrent changes conflicted there. The conflict is positional, not
  content-based - two entries dated the same day are no more likely to collide than two
  dated a week apart - so date/time granularity cannot fix it. Nor can git's `union`
  merge driver, the obvious cheap fix: union is **line**-based, and when two entries
  share a trailing line (`- **Areas:** apps/web` is the common case, since `Areas` is the
  template's last field) it splices the two blocks together and **silently drops a
  field**, producing a clean merge with no conflict markers that no reviewer ever
  sees - data loss in the artifact whose entire purpose is review evidence. The history
  is therefore a **directory**: one entry per file at
  `spec/history/YYYY-MM-DD-HHMM-<slug>.md`, so two concurrent PRs write different paths
  and cannot conflict at all. Additive reconciliation cannot carry this - it splices
  missing sections into existing files and never creates a directory, relocates an
  artifact, or rewrites the CI regex and PR-template checkbox that name the old path.
- **The old file is FROZEN, not moved and not split.** `spec/HISTORY.md` stays exactly
  where it is as the pre-migration archive. Do **not** mechanically split its entries
  into per-file records: those entries are immutable evidence, and a bulk rewrite would
  re-date them, risk mangling them, and destroy the very audit property the log exists
  for. New entries go in the directory; anything older is read from the archive.
- **Precondition:** the repo still has the single-file shape, **or** a live instruction
  surface still routes writes to the old path. Once applied, re-running is a no-op:

  ```sh
  { test -f spec/HISTORY.md && ! test -d spec/history && echo pending; }
  grep -lE '/?spec/HISTORY\.md' \
    .github/workflows/ci.yml .github/pull_request_template.md README.md \
    spec/tracker.md 2>/dev/null
  grep -lE '`HISTORY\.md`|\[HISTORY entry' CLAUDE.md spec/PRODUCT.md 2>/dev/null
  find spec/sources -mindepth 2 -maxdepth 2 -type f -name source.md \
    -exec grep -lE '`HISTORY\.md`|\[HISTORY entry' {} + 2>/dev/null
  ```

  All empty => already migrated (or a repo that never migrated a spine) => no-op.
  The greps are scoped to those **live** files on purpose: after the migration the only
  legitimate mentions of `spec/HISTORY.md` left in the repo are the archive pointer in
  `spec/history/README.md` and the frozen banner in the archive itself, so a
  repo-wide grep would never converge.

  **Two patterns, because the stale token is not the same string in every file.** Four of
  the seven surfaces name the full path `spec/HISTORY.md`; the other three do not, and a
  single pattern silently skipped them - `CLAUDE.md` and `spec/PRODUCT.md` carry a bare
  `` `HISTORY.md` `` and `spec/sources/*/source.md` carries `[HISTORY entry, ...]`. That
  mattered because the shape check goes quiet as soon as step 1 creates the directory, so
  a partially-applied step 3 would converge to "already migrated" with the stale prose
  still in place - and a **polyrepo member** has no local `spec/HISTORY.md` at all, which
  leaves the grep as the only detector. Both patterns are case-sensitive and both clear
  after step 3 rewrites them (`spec/history/`, and a lower-case `[history entry`).
  **`ci.yml` stays on the first grep's original pattern** - the unescaped-token invariant
  below depends on it.

  **The first grep matches an *unescaped* token only, and that is what makes this entry
  idempotent.** The post-migration `ci.yml` deliberately keeps the old path in its
  `spec-drift` filter as the regex literal `^spec/HISTORY\.md$` (so a repo mid-migration
  is not flagged) - the backslash means the precondition's `HISTORY\.md` does not match
  it. The corollary is a **standing constraint on the bundled `ci.yml`**: the legacy path
  may appear there only inside that regex, never as a bare token in a YAML comment or
  operator message, or step 3 would copy a self-matching file into every migrated repo
  and the entry would report `pending` forever - re-minting a duplicate step-4 history
  entry on every `/steer:sync`. `check_standards.py` enforces this invariant on the
  bundled template so it cannot regress.
- **Action:** read-then-propose, show the diff first.
  1. **Create the directory** and materialize `spec/history/README.md` from
     `${CLAUDE_PLUGIN_ROOT}/templates/spec/history-readme.md` (the format doc: naming,
     immutability, why it is a directory, and the archive pointer). Resolve
     `[Product Name]` from the repo's existing `spec/vision.md` or `CLAUDE.md` rather
     than leaving the placeholder.
  2. **Freeze the archive** - the one edit to `spec/HISTORY.md`, bounded to its **header
     prose above `## Entries`**: add a line stating the file is the frozen pre-migration
     archive and that new entries go in `spec/history/`. **Touch no entry**, do not
     re-order, re-date, or delete anything below `## Entries`, and do not add an entry
     here. If the repo has no `spec/HISTORY.md` at all (a spine materialized without
     one), skip this step - there is nothing to freeze.
  3. **Rewrite the path in the live instruction surfaces** - an in-file token rewrite,
     only in these files, which additive reconciliation cannot reach (both `ci.yml` and
     the PR template are `Verbatim: no` under the `drift-gate` capability, so nothing
     re-copies them):

     | File | What changes |
     |---|---|
     | `.github/workflows/ci.yml` | the `spec-drift` job's path filter - add `^spec/history/[0-9][^/]*\.md$` to the `grep -E` alternation (date-prefixed **entries** only, so editing the directory's `README.md` format doc does not clear the gate), **keeping** `^spec/HISTORY\.md$` so a repo mid-migration is not flagged - plus the two operator messages naming the old path, **and the comment block above the filter**, which is worded to carry no bare `spec/HISTORY.md` token (see the precondition note above). Take the whole block verbatim from `${CLAUDE_PLUGIN_ROOT}/templates/github/workflows/ci.yml` - do not re-word it. |
     | `.github/pull_request_template.md` | the living-docs checkbox: `/spec/HISTORY.md` has an entry -> a `/spec/history/` entry exists - **only if this PR is a notable event**; an ordinary change needs none. Take the wording verbatim from `${CLAUDE_PLUGIN_ROOT}/templates/github/pull_request_template.md` so the installed checkbox does not re-teach the retired per-change obligation. |
     | `README.md` | the "Action history" link target: `./spec/HISTORY.md` -> `./spec/history/`. |
     | `CLAUDE.md` | the `/spec/**` pointer listing `HISTORY.md` -> `spec/history/`. |
     | `spec/tracker.md` | the traceability bullet - "every `/spec/HISTORY.md` entry lists the tracker ref" -> "every `/spec/history/` entry". |
     | `spec/sources/*/source.md` | the absorbed-versions table's `[HISTORY entry, ...]` cell -> `[history entry, ...]`. One file per tracked source - `/steer:spec intake` instantiates the source-manifest template as `spec/sources/<source-id>/source.md`, never as a root `spec/source-manifest.md`. |
     | `spec/PRODUCT.md` | (polyrepo members only) the ownership row listing `HISTORY.md` among the workspace-owned artifacts -> `spec/history/`. |

     **Leave `.github/copilot-instructions.md` and `.agents/skills/*` alone** - they are
     `Verbatim: yes` under the `agent-surface-current` capability and are re-copied
     from the plugin on the same sync, so rewriting them here would be undone and is
     unnecessary.
  4. **Log the migration as the directory's first entry.** A spine migration is a
     repo-level event, which is exactly what earns an entry, so write
     `spec/history/<date>-<time>-action-history-becomes-a-directory.md`
     from `${CLAUDE_PLUGIN_ROOT}/templates/spec/history-entry.md`, with
     `Requested by: adoption/audit finding` and `Areas: spec-only`. (An ordinary merged
     change would write none - the entry is earned by the event, not by the PR.) This
     both satisfies the living-docs rule for the migration PR and proves the new path
     works.
  5. **Polyrepo:** the action history belongs to the **workspace**, not a member
     (`/steer:reference polyrepo`). Apply steps 1, 2 and 4 in the workspace repo only; in
     a member apply step 3's `CLAUDE.md` / `spec/PRODUCT.md` / PR-template / `ci.yml`
     rewrites and create **no** local `spec/history/`.

  **False-positive guard:** never rewrite the path inside append-only or provenance prose -
  the archive's own entries, `spec/AUDIT-REPORT.md`, `spec/DRIFT-REPORT.md`, ADRs under
  `spec/decisions/`, or a feature `intent.md` provenance line - where a mention of
  `spec/HISTORY.md` is a legitimate record of where something was written at the time. If
  the repo already has a `spec/history/` directory containing entries **and** an
  unfrozen `HISTORY.md` still being appended to, do not merge them: report both and let
  the dev say which is current. Idempotent - once the directory exists and the live
  surfaces name it, both precondition checks are empty.

### v3.24.0 - `PRODUCTIONIZATION.md`'s open-question seed becomes a `### Q-NNN` block

- **What & why:** the `## Open questions` seed in `spec/PRODUCTIONIZATION.md` was a single
  bracketed **bullet**. Both the SessionStart open-questions hook and `/steer:spec questions`
  parse `### Q-NNN` blocks only, so a question written as a plain bullet - which is
  exactly what that seed modelled - is counted by **neither**: it never ages into the
  14-day blocking escalation and never appears in a sweep. The seed is now prose plus a
  `### Q-001` field block carrying `created:`/`status:`/`impact:`/`owner:`/
  `required_before:`/`tracker:`, marked `<!-- steer:placeholder -->` so the hook ignores
  it until filled in. Reconciliation **provably cannot** carry this: the diff helper
  extracts anchors with `grep -hE '^(#{2,3} |- \[)'` and then drops every
  `steer:placeholder` line, so the new `### Q-001` anchor is stripped from the bundled
  side, the new prose is not an anchor at all, and the old bullet is already present on
  the consumer's side - the comparison output is empty and the step is a no-op.
- **Precondition:** the repo has a materialized `spec/PRODUCTIONIZATION.md` still
  carrying the bullet seed. Once applied, re-running is a no-op:

  ```sh
  grep -n 'Dev-facing hardening ambiguities surfaced during adoption\.\]' spec/PRODUCTIONIZATION.md 2>/dev/null
  ```

- **Action - an in-file token rewrite**, one pair, read-then-propose as a diff:
  1. Replace the bracketed bullet line (it begins `- [Dev-facing hardening ambiguities
     surfaced during adoption.]`) with the current template's `## Open questions` body,
     taken verbatim from `${CLAUDE_PLUGIN_ROOT}/templates/spec/productionization.md` -
     the two prose paragraphs, the `### Q-001` placeholder block, and its `_Resolution:_`
     line.
  2. **Leave every real question alone.** If the repo already wrote its own questions
     under this heading in *any* shape, splice the format guidance in and convert only
     the seed; never restructure a filled-in question, and never delete one.
  3. A repo whose `## Open questions` section is already `### Q-NNN`-shaped needs no edit.
  **False-positive guard:** apply only to the repo's own `spec/PRODUCTIONIZATION.md`,
  never to a `/spec/HISTORY.md` entry quoting the old seed, and never to a feature's
  `intent.md` (whose `## Open questions` is governed by the spec framework, not this
  entry).

### v3.24.0 - a member resolves the spine on the workspace *manifest*, not a directory

- **What & why:** `spec/PRODUCT.md`'s spine-resolution ladder said step 1 was
  "`workspace.path` set **and the directory exists**". A relative `path` resolves
  against the repo's **primary checkout**, so from a linked worktree
  (`.claude/worktrees/<name>`) the recommended `..` lands on a real but **empty**
  directory - the test passed, the spine read as present, and every skill resolving
  it from that member saw an empty tree and reported the product's specs as absent.
  The ladder now requires `spec/workspace.yml` **at** that path, resolves against the
  primary checkout, and treats a resolved path with no manifest as *no local
  checkout* (so step 2's gateway route fires instead). `spec/PRODUCT.md` is
  materialized in **every** polyrepo member. Additive reconciliation cannot carry it:
  `template-reconcile.sh` anchors on `##`/`###` headings and `- [` items, so a
  rewritten numbered item under an unchanged `## Resolving the spine` heading offers
  no anchor at all.
- **Precondition:** the member's `spec/PRODUCT.md` still carries the directory-only
  test. Once applied, re-running is a no-op:

  ```sh
  grep -n 'the directory exists' spec/PRODUCT.md 2>/dev/null
  ```

- **Action - an in-file token rewrite**, one pair, read-then-propose as a diff:
  1. Replace step 1's line - `` `workspace.path` set and the directory exists -> read
     the spine from there.`` - with the current template's step 1, taken verbatim from
     `${CLAUDE_PLUGIN_ROOT}/templates/spec/product.md`'s `## Resolving the spine`
     section (the manifest requirement, the primary-checkout resolution, and the
     no-manifest-means-no-local-checkout clause).
  2. **Leave steps 2 and 3 alone** - the gateway fallback and the stop-on-neither rule
     are unchanged, and step 3's split-brain warning is what step 1 now actually
     upholds.
  **False-positive guard:** rewrite only in a **member**'s own `spec/PRODUCT.md`
  (`workspace:` frontmatter present); a workspace host has no `PRODUCT.md`, and never
  touch a `/spec/HISTORY.md` entry quoting the old ladder as history.

### v3.24.0 - promoted questions keep their `### Q-NNN` block

- **What & why:** `spec/tracker.md`'s traceability rule told the reader that promoting
  an open question to a tracker item means **replacing the question with the ref**.
  The mechanism is now the opposite: the `### Q-NNN` block **stays**, and the ref goes
  in its `tracker:` field - the issue carries the same id via
  `<!-- steer:question-id=Q-NNN -->`, and that pair *is* the bidirectional link.
  `/steer:spec validate` **fails** a promoted question with no `tracker:` ref back, so
  a repo still following the old instruction deletes the block, loses the back-ref, and
  then hard-fails its own spec validation. `spec/tracker.md` is materialized at
  bootstrap and is the file `/steer:tracker-sync` reads first every run, so the stale
  sentence governs real behaviour. Additive reconciliation lists `tracker.md` but is
  additive-only, so it can never replace the sentence.
- **Precondition:** the repo's `spec/tracker.md` still carries the old instruction.
  Once applied, re-running is a no-op:

  ```sh
  grep -n 'replace the question with the ref' spec/tracker.md 2>/dev/null
  ```

- **Action - an in-file token rewrite**, one pair, read-then-propose as a diff:
  1. Replace `then replace the question with the ref.` with the current template's
     wording - "then put the ref in that question's `tracker:` field", followed by the
     **Keep the `### Q-NNN` block** sentence and its `/steer:spec validate`
     consequence. Take the replacement text verbatim from
     `${CLAUDE_PLUGIN_ROOT}/templates/spec/tracker.md`'s `## Conventions (summary)`
     section so the two stay identical.
  2. **Leave the rest of the bullet alone** - the 14-day blocking-question escalation
     and the Owners-map routing are unchanged.
  3. If the repo already has questions that were promoted *and deleted* under the old
     rule, say so and stop short of inventing them: the blocks are gone and only a
     human knows which issues they became. Report the promoted issues carrying a
     `steer:question-id` comment with no matching block, and let the dev restore them.
  **False-positive guard:** rewrite only in the repo's own `spec/tracker.md`, never in
  a member's copy from inside a workspace checkout, and never in `/spec/HISTORY.md`
  prose that quotes the old rule as history.

### v3.24.0 - `COMPOSE_PROJECT_NAME` gains a repo prefix in linked worktrees

- **What & why:** `scripts/worktree-env.sh` derived `COMPOSE_PROJECT_NAME` from the
  checkout's **bare basename**. A worktree's basename is the *worktree's* name
  (`feat-x`), which is not unique across repos - so in a polyrepo running the same
  branch in two members, `<memberA>/.claude/worktrees/feat-x` and
  `<memberB>/.claude/worktrees/feat-x` drew the **same** Compose project, and
  therefore the same containers, volumes and networks. `mise run docker:clean`
  (`down --volumes --remove-orphans`) in one member's worktree tore down the
  **other** member's stack - the precise failure this file exists to prevent, and
  distinct port offsets do not help because the collision is in the namespace, not
  the ports. A **linked** worktree's identity is now `<repo>-<worktree>`; a primary
  checkout keeps its bare basename and is **not** renamed. Additive reconciliation
  cannot carry this: it splices in what is missing and never rewrites an existing
  assignment, and `worktree-port-isolation` is `Verbatim: no` with a *create*-only
  repair (`CAPABILITIES.md`), so an already-scaffolded repo keeps the colliding name
  until this entry is applied.
- **Precondition:** `scripts/worktree-env.sh` exists and still lacks the owning-repo
  prefix logic. Once applied, re-running is a no-op:

  ```sh
  test -f scripts/worktree-env.sh && ! grep -q '_wt_owner' scripts/worktree-env.sh
  ```

- **Action - a whole-section re-take**, not a whole-file one: the file's host-port
  baseline below this section is explicitly the product's to adapt, so replacing the
  file would discard real customization.
  1. **Tear down any running linked-worktree stack FIRST.** Under the new name
     compose no longer sees the old containers or volumes and they are orphaned. In
     each linked worktree with a running stack, run `mise run docker:clean` (or
     `docker compose -p <old-name> down -v`) **before** applying this entry. A
     primary checkout needs nothing - its name does not change.
  2. Replace the whole **worktree-identity plumbing** region, read-then-propose as a
     diff. Bound it by two lines that are byte-identical in the old file and the new
     one, so the region is locatable in the file you are transforming:
     - **starts at** the line `_wt_root=$(git rev-parse --show-toplevel 2>/dev/null)
       || _wt_root=$PWD`, together with the explanatory comment block immediately
       above it;
     - **ends at** the line `export COMPOSE_PROJECT_NAME="$_wt_name"`.

     The region **must** span that whole span, not just the Compose-name part: the
     new naming logic branches on `_wt_linked`, and **`_wt_linked` does not exist in
     the old file at all** - it was introduced by this same change, replacing an
     inline `--git-dir`/`--git-common-dir` test that lived in the port-offset
     `elif`. Swapping only the naming block would leave `_wt_linked` unset, so
     `[ "$_wt_linked" = 1 ]` is false, the repo silently keeps the bare basename -
     the exact behaviour this entry exists to remove - and the precondition below
     then reports the migration as already applied. The region as bounded above
     carries all three pieces together: the `_wt_root`/`_wt_gitdir`/`_wt_common`
     lookups, the `_wt_linked` derivation, the port-offset block that branches on
     it, and the Compose-name derivation and export.
  3. **Leave everything below `export COMPOSE_PROJECT_NAME=` alone** - in particular
     the `BASELINE: default-stack host ports` block, which a product is invited to
     adapt to its own services, and which consumes `_wt_offset` that the replaced
     region still sets. If a consumer has edited the plumbing region itself (an
     added lookup, a changed offset formula), carry those edits forward into the new
     version rather than dropping them - and if the two cannot be reconciled
     mechanically, show both and ask.
  **False-positive guard:** apply only to the repo's own
  `scripts/worktree-env.sh` at the repo root, never a member's copy from inside a
  workspace checkout, and never a file a consumer has rewritten to derive the project
  name some other deliberate way - if `_wt_owner` is absent but the export is
  visibly hand-authored, report it and stop rather than replacing it.

### v3.24.0 - workspace profile: whole-product `mise` tasks namespaced under `ws:`

- **What & why:** in a **workspace** (polyrepo spine) repo the root `mise.toml` is an
  *ancestor config* of every member cloned inside it, so an unprefixed task name
  shadows any member that does not define that name itself. Unprefixed, `mise run
  dev` inside a member booted the **whole product**, and `mise run docker:clean` in a
  member that ships no `compose.yaml` dropped **every** member's volumes - the
  cleanup rule `45-delivery` -> Parallel worktrees tells every agent to run before removing a worktree.
  The workspace profile therefore renamed its whole-product tasks: `dev` -> `ws:dev`
  and `docker:up` / `docker:down` / `docker:clean` -> `ws:docker:*` (`convert:doc` is
  the one deliberate exception). The always-on rules moved with it - rule
  `15-commands` says a workspace repo's tasks are all `ws:`-prefixed - so an
  **already-scaffolded** workspace repo receives injected rules naming tasks its
  `mise.toml` does not define until this migration is applied. Additive
  reconciliation cannot carry it: it splices in what is missing and never renames or
  deletes, so it would leave both the old and the new task names in place.
  **Workspace-profile repos only** - a repo whose `## Profile` marker is `app` or
  `infra` has no `ws:*` tasks and must be left alone.
- **Precondition:** the repo's `## Profile` marker (in `CLAUDE.md`) is `workspace`
  **and** its root `mise.toml` still defines any of `[tasks.dev]`,
  `[tasks."docker:up"]`, `[tasks."docker:down"]`, `[tasks."docker:clean"]`. Once
  applied, only the `ws:`-prefixed forms remain and re-running is a no-op:

  ```sh
  grep -qE '^[[:space:]]*<!--[[:space:]]*steer:profile=workspace[[:space:]]*-->' CLAUDE.md 2>/dev/null &&
    grep -nE '^\[tasks\.(dev|"docker:(up|down|clean)")\]' mise.toml 2>/dev/null
  ```

- **Action:** read-then-propose an **in-file rename** in the workspace repo's root
  `mise.toml`, then re-take one script. Show the diff first; never clobber a
  dev-added task.
  1. Rename the four table headers, longest/most-specific first:
     `[tasks."docker:clean"]` -> `[tasks."ws:docker:clean"]`,
     `[tasks."docker:down"]` -> `[tasks."ws:docker:down"]`,
     `[tasks."docker:up"]` -> `[tasks."ws:docker:up"]`, `[tasks.dev]` ->
     `[tasks."ws:dev"]`. **Leave `convert:doc` unprefixed.**
  2. Repoint every **task-addressing** reference to a renamed task - there are three,
     and the two commented ones matter as much as the live one. (A fourth mention
     lives inside `ws:docker:up`'s `run[0]` guard *message*; step 4 owns that one.)
     - `ws:dev`'s live `depends = ["docker:up"]` -> `depends = ["ws:docker:up"]`. Not
       cosmetic: a bare `docker:up` in `depends` resolves in the **caller's** task
       set, so invoked from inside a member it binds to *that member's* task and boots
       only that member.
     - the commented copy-paste template just above it,
       `#   depends = ["docker:up", "//frontend:dev", "//backend:dev"]` ->
       `#   depends = ["ws:docker:up", ...]`. This is the line the dev extends when
       enabling monorepo mode, so leaving it stale hands them the very
       caller-scope shadowing this migration exists to remove.
     - the `[env]` comment `` `mise run dev` `` -> `` `mise run ws:dev` ``.
  2b. Rewrite the same task names in the **other three materialized workspace files**,
     same pairs, same profile-gated scope. These are not cosmetic: the README's
     quickstart is the command a human is told to run, and after the rename it names a
     task the repo no longer defines.
     - `README.md` (the workspace profile replaces the core one): **every**
       `mise run dev` -> `mise run ws:dev` - the shipped template has **three**
       (the quickstart, the "before the first" note, and the atomic-cross-repo-commits
       note), not just the quickstart - plus any whole-product `docker:*` mention.
     - the workspace `mise.toml`'s `ws:dev` **`description`**: the old text claimed it
       boots "every member's dev server", which the task no longer does - replace it
       with the current template's ("Boot the product's backing services; add
       per-member `depends` (monorepo mode) for the dev servers"). Skip a description
       the consumer has edited.
     - `compose.yaml` (also profile-replaced): the header comment naming the tasks to
       delete alongside the file - `ws:docker:*` / `ws:dev`.
     - `.worktreeinclude`: the cleanup instruction naming `docker:clean` gains the
       `ws:docker:clean` form for a workspace host.
     Skip any of the three a consumer has clearly rewritten in their own words -
     report it and let them decide, rather than forcing the template's phrasing back.
  3. Re-take `scripts/ws.sh` **before** step 4, which repoints a task at its
     `preflight` subcommand: a repo at 3.23.0 has a `ws.sh` with **no `preflight`**
     (it arrived later in this same cycle), so taking the script first means no
     intermediate state ever points at a subcommand that does not exist. It also
     carries a stale reference of its own - a header comment naming `mise run dev` -
     and the new script's failure messages name the `ws:`-prefixed forms. Do it
     **read-then-propose, as a diff, not a verbatim overwrite** - `ws.sh` is not a
     `verbatim` capability file (only the version-pin scripts are - see
     [`CAPABILITIES.md`](CAPABILITIES.md)), so a consumer may have added their own
     `ws:` subcommand; carry those edits forward instead of clobbering them.
  4. Replace **only the first element** of `ws:docker:up`'s `run` array. A repo
     scaffolded at 3.23.0 or earlier has a two-element `run` whose `run[0]` is an
     inline `docker compose config >/dev/null 2>&1 || { printf '...' >&2; exit 1; }`
     guard - and that guard's own message names the **unprefixed** `docker:*` / `dev`
     tasks, so leaving it in place keeps the stale vocabulary this rename exists to
     remove. Replace that one element with `sh scripts/ws.sh preflight` - the same
     check with a better message, and present because step 3 took it.
     **Leave `run[1]` - `docker compose up -d --wait` - exactly as it is:** it is the
     only line that actually starts the stack, so replacing the whole array instead of
     its first element leaves the task unable to boot anything. Leave every *other*
     task's `run` alone, and never touch a filled-in value (a dev-added task, an edited
     description, a resolved `config_roots` list).
  5. **Replace the whole commented monorepo section, and move it above
     `[settings]`.** Scope this by *section*, not by the block alone: a repo scaffolded
     before this change carries the commented `# [settings]` / `# monorepo_root` /
     `# [monorepo]` block **below** the real `[settings]`, **and** ~15 lines of
     explanatory prose immediately above it (the comment that opens
     `# --- Monorepo task addressing ...`). Both are template prose and both are wrong
     now, so **delete the entire run - prose and block - and re-insert the current
     template's version above `[settings]`**, carrying over only any `config_roots`
     member entries the dev filled in.

     Two things must not survive the move, and moving the block alone leaves both:

     - **The commented `# [settings]` header.** The file says "uncomment in place", so
       a dev who uncomments the moved-but-unreshaped block declares `[settings]`
       **twice** - the config then fails to parse at all (`Cannot declare ('settings',)
       twice`) and mise cannot load it. (Not a silent unknown-field warning: it is a
       hard, loud parse error. Either way monorepo mode never turns on, which is the
       defect this step exists to remove.)
     - **The `[monorepo].lockfile` guidance.** The old prose says to "Set it
       EXPLICITLY ... `false`" and the old block ships `# lockfile = false`. The current
       template deliberately leaves the key **unset** - the pinned mise release
       rejects it outright (`unknown field: monorepo.?.lockfile`) and warns on every
       invocation. Keeping either the prose or the line re-introduces the advice.

     A repo that already has the section above `[settings]` needs no edit. A repo that
     has **already enabled** monorepo mode necessarily hand-repaired the nesting to get
     there - leave its live `[monorepo]` table alone and only reconcile the prose.
  Follow with additive [Template reconciliation](SPEC-FRAMEWORK.md) for the rest of
  the file. **False-positive guard:** rename only these four exact table headers and
  only in a `workspace`-profile repo's **root** `mise.toml` - never a member's own
  `mise.toml` (a member's `dev` / `docker:*` tasks are correct unprefixed), and never
  a `dev:setup` / `docker:*` task in an `app`/`infra` repo.

### v3.24.0 - nested `/infra` dir: S3 + DynamoDB state lock -> native `use_lockfile`

- **What & why:** `infra/README.md`'s `## Conventions` told the reader the state backend
  is **S3 + DynamoDB locking**, and that "the bucket **and lock table** are bootstrapped
  once per environment"; its `root.hcl` sketch named the `remote_state` block as
  "(S3 + DynamoDB)". Always-on rule `12-stack-infra` mandates S3 with the **native
  `use_lockfile` lock** - S3 conditional writes replace the lock table. Both lines are
  **procedural**, not descriptive: a human follows the first to bootstrap an environment
  and the second to write `root.hcl`, so a repo still carrying them provisions and pays
  for a DynamoDB table the standard no longer wants, and authors a `remote_state` block
  that contradicts a rule injected into every session. `infra/README.md` is materialized
  into **every monorepo with a nested `/infra` dir** - `MANIFEST.md` marks that row
  conditional on the directory, and such a repo stays profile `app`, so this is *not* the
  `infra` profile. A root-level infra repo (profile `infra`) carries the same conventions
  in its **own README** instead (rule `12-stack-infra`: "Detail in `/infra/README.md`
  (monorepo) or the repo README"); this entry does not rewrite that file, so check it by
  hand if the repo is one. Additive reconciliation can never replace an existing line.
- **Precondition:** the repo's `infra/README.md` still carries one of the two *stale*
  tokens. Grep for those, **not** for `DynamoDB` on its own - the replacement text ends
  "No DynamoDB lock table is needed", so a bare `DynamoDB` grep fires forever and the
  entry would never converge. Once applied, re-running is a no-op:

  ```sh
  grep -nE 'S3 \+ DynamoDB|bucket and lock table' infra/README.md 2>/dev/null
  ```

- **Action - an in-file token rewrite**, two lines, read-then-propose as a diff. Take
  both replacements verbatim from
  `${CLAUDE_PLUGIN_ROOT}/templates/scaffold/infra/README.md` so the two stay identical:
  1. In `## Conventions`, replace the **State backend** bullet with the current
     template's - S3 with the native `use_lockfile` lock, the **bucket** (no longer "and
     lock table") bootstrapped once per environment, and the closing sentence "No
     DynamoDB lock table is needed - S3 conditional writes replace it."
  2. In the `root.hcl` paragraph, replace `(S3 + DynamoDB)` with
     `` (S3 + `use_lockfile = true`) ``.
  **False-positive guard:** rewrite only the repo's own `infra/README.md`, and **only the
  prose**. Do *not* touch a live `root.hcl`, `*.tf`, or `*.hcl` file - moving a real state
  backend off a DynamoDB lock table is an infrastructure change with its own plan, review,
  and blast radius, not a docs rewrite. If the repo's `root.hcl` still configures
  `dynamodb_table`, say so, land the prose fix, and hand the backend migration to the dev
  as separate work.

### v3.23.0 - `spec/design/architecture.md` -> `spec/design/architecture-diagram.md`

- **What & why:** the living global architecture diagram shared a basename with
  the root `ARCHITECTURE.md` it is linked from, differing only by case and path.
  Two files called "architecture" at two altitudes read as a duplicate or a
  half-finished move, and the name also collided with the Tier 2 LikeC4 **model
  folder** `spec/design/architecture/` sitting right beside it. The diagram is
  now `spec/design/architecture-diagram.md`, so the three artifacts are legible
  by name: model folder `architecture/` -> rendered diagram
  `architecture-diagram.md` -> narrative `ARCHITECTURE.md`. The **split itself is
  unchanged** - the root file stays narrative + tables and still only links to
  the diagram; only the diagram's filename moves. The LikeC4 model folder keeps
  its name, and the `diagrams:render` task's paths are unaffected.
- **Precondition:** the repo still carries the old filename - this fires:

  ```sh
  test -f spec/design/architecture.md && echo pending
  ```

  Already renamed, or a repo that never materialized the file => no-op. If
  **both** names exist, do **not** merge or delete: surface the conflict and let
  the dev pick which is current.
- **Action:** `git mv spec/design/architecture.md
  spec/design/architecture-diagram.md` (never copy+delete - history follows the
  file). The file's own contents are unchanged.

  Then an **in-file token rewrite** across the repo's tracked text files for the
  exact pairs below - and only these; never a broader match, and never inside
  `CHANGELOG.md` or `spec/HISTORY.md`, whose entries are historical record:

  | Old | New |
  |---|---|
  | `spec/design/architecture.md` | `spec/design/architecture-diagram.md` |
  | `` `architecture.md` `` | `` `architecture-diagram.md` `` |

  Leave every `spec/design/architecture/` (no `.md`) path untouched - that is the
  LikeC4 model folder, which is **not** renamed. Show the diff before applying.
  Typical hit sites: root `ARCHITECTURE.md`, `README.md`, `CLAUDE.md`,
  `spec/design/README.md`, and the commented `diagrams:render` block in
  `mise.toml`.

  Idempotent: once the old filename is gone the precondition is empty, so
  re-running is a no-op.

### v3.23.0 - markitdown MCP server retired for the `convert:doc` task

- **What & why:** the `markitdown` MCP server has been removed from the plugin's
  `.mcp.json`. It existed for exactly one skill (`/steer:spec intake`), but a plugin
  MCP server starts automatically whenever the plugin is enabled - so every
  session paid a `uvx markitdown-mcp` subprocess, including the overwhelming
  majority that never convert a document. The same `markitdown` tool now runs
  on demand through the scaffold's `mise run convert:doc <file>` task, which
  `/steer:spec intake` already treated as its deterministic committable path - so
  capability is unchanged and only the always-on cost goes away. The plugin's
  own copy refreshes on `/plugin update`, but two *materialized* per-repo files
  can still name the dead server: `.vscode/mcp.json` (the Copilot mirror, which
  the scaffold installs) and, on a repo that predates v2.11.0, a repo-local
  `.mcp.json`. Additive reconciliation cannot remove a key, so this is a
  migration.
- **Precondition:** a materialized MCP config still names markitdown - this grep
  fires:

  ```sh
  grep -lE '"markitdown"|markitdown-mcp' .mcp.json .vscode/mcp.json 2>/dev/null
  ```

  No output => already migrated (or never had it) => no-op.
- **Action:** read-then-propose, show the diff first. In each file that matched,
  remove **only** the `markitdown` server entry, preserving every other server
  and value - never clobber a dev-added entry.
  - In `.vscode/mcp.json`, drop the `markitdown` key from `servers`. The rest of
    the file stays as-is. Note this file is **yours** once installed - it is
    seeded from the plugin's `.mcp.json` but sits outside `/steer:sync`'s
    `agent-surface-current` capability, so nothing reconciles or re-copies it
    afterwards; a one-shot ledger entry like this one is the only thing that
    amends it.
  - In a repo-local `.mcp.json`, drop the `markitdown` key. If removing it
    leaves the file with **no** servers, `git rm` it - the plugin provides what
    remains (see the v2.11.0 entry, which removes the duplicated `github` key on
    the same file).

  A stale entry is harmless while it lasts - it just starts a server nothing
  calls - so this migration is a cleanup, never a blocker. Idempotent: once the
  key is gone the precondition is empty, so re-running is a no-op.

### v3.16.0 - scaffold `.claude/settings.json`: push + PR-create move from `ask` to `allow`

- **What & why:** the two-state delivery model (rule `45-delivery`) made
  pushing a branch and opening the PR **autonomous** delivery steps - the human
  gate is the PR **merge** (server-enforced by branch protection in pr-flow) and,
  in an ungraduated solo-trunk repo, the trunk-push hook's graduation gate. The
  scaffold template therefore moved `Bash(git push)`, `Bash(git push origin:*)`,
  `Bash(git push -u origin:*)`, `Bash(git push --set-upstream origin:*)`, and
  `Bash(gh pr create:*)` from `permissions.ask` to `permissions.allow` (and added
  `Bash(gh pr edit:*)` to `allow`); `Bash(gh pr merge:*)` deliberately stays in
  `ask` and the force-push denies stay in `deny`. The `/steer:sync` settings
  merge is additive (it unions `allow` but never removes an `ask` entry), and
  `ask` outranks `allow` - so an already-bootstrapped repo keeps prompting on
  every push forever without a migration. Removing entries from `ask` inside an
  existing file is non-additive: only a migration may do it.
- **Precondition:** the repo's `.claude/settings.json` still asks for pushes or
  PR creation - this grep fires:

  ```sh
  test -f .claude/settings.json && \
    python3 -c "import json,sys; p=json.load(open('.claude/settings.json')).get('permissions',{}).get('ask',[]); sys.exit(0 if any(x.startswith(('Bash(git push','Bash(gh pr create')) for x in p) else 1)" && echo pending
  ```

  No file, or none of those entries under `ask` => no-op.
- **Action:** read-then-propose, show the diff first. Move every
  `Bash(git push...)` and `Bash(gh pr create...)` entry from `permissions.ask` to
  `permissions.allow` (skip any that `allow` already carries), add
  `Bash(gh pr edit:*)` to `allow` if absent, and leave `Bash(gh pr merge:*)`,
  `Bash(git rm:*)`, the MCP issue-write entries, and the whole `deny` list
  untouched. Preserve every other key and value. If the repo has deliberately
  tightened its posture (e.g. an ADR records keeping the push gate), surface the
  conflict instead of applying - the consumer may tighten, never quietly loosen.

  Idempotent: once no push/PR-create entry remains under `ask`, the
  precondition is empty, so re-running is a no-op.

### v3.13.0 - scaffold `enabledPlugins`: drop the duplicate context7 entry

- **What & why:** the scaffold's `.claude/settings.json` used to enable
  `context7@claude-plugins-official` per repo. steer ships its own context7 MCP
  server with the plugin (`plugins/steer/.mcp.json`), so a repo bootstrapped from
  the old scaffold loads **two** context7 servers with duplicate toolsets. 3.13.0
  removed the entry from the scaffold template, but the `/steer:sync` settings
  merge is additive and never flips or removes an existing value - so an
  already-bootstrapped repo keeps the duplicate forever without a migration.
  This is a deletion inside an existing file: only a migration may do it.
- **Precondition:** the repo's `.claude/settings.json` still carries the
  marketplace copy - this grep fires:

  ```sh
  test -f .claude/settings.json && \
    grep -q '"context7@claude-plugins-official"' .claude/settings.json && echo pending
  ```

  No file, or no such key => no-op.
- **Action:** read-then-propose, show the diff first. Remove the
  `"context7@claude-plugins-official"` key from `enabledPlugins`, preserving
  every other entry and value. The plugin-shipped context7 server keeps
  providing the same capability, so behavior is unchanged whether the key was
  `true` (duplicate removed) or `false` (absent == disabled; the plugin copy is
  governed by enabling steer itself).

  Idempotent: once the key is gone the precondition is empty, so re-running is
  a no-op.

### v3.8.0 - `reference`-mode invocations: in-file token rewrite

- **What & why:** several reference topics were only ever *modes* of the `reference`
  skill (`conventions`, `traceability`, `design-sources`, `context-hygiene`), reached
  as `/steer:reference <mode>` - there has never been a top-level skill named
  `conventions` / `design-sources` / etc. A repo bootstrapped or adopted by an older
  skill that authored the bare `steer:<mode>` form (as a slash invocation) in its live
  prose therefore carries invocations that **do not resolve** (Claude Code namespaces
  every skill and has no such skill to match). These are neither new files (capability
  repair) nor new sections (additive reconciliation) - they are **rewrites of strings
  that already exist**, which only a migration may do. This is the one-shot,
  version-keyed carry-forward; `/steer:sync`'s invocation-hygiene step
  (`scripts/scan-invocations.sh`) is the standing backstop that also catches later
  drift and the `user-invocable: false` gateway class. (The pre-rebrand `/e22-*`
  tokens are covered by the v2.0.0 entry below - do **not** duplicate them here.)
- **Precondition:** a bare `reference`-mode slash invocation is still present in the
  live prose - this grep fires (it starts with `/steer:(` so it cannot match the
  correct `/steer:reference <mode>` form, whose mode never directly follows the colon):

  ```sh
  grep -rIE '/steer:(conventions|traceability|design-sources|context-hygiene)\b' \
    CLAUDE.md README.md .github/pull_request_template.md 2>/dev/null
  ```

  Empty output => already migrated (or authored correctly) => no-op.
- **Action:** read-then-propose an **in-file token substitution** over the live
  instruction surfaces only (`CLAUDE.md`, `README.md`,
  `.github/pull_request_template.md`) - never append-only/provenance prose
  (`spec/HISTORY.md`, `spec/AUDIT-REPORT.md`, `spec/DRIFT-REPORT.md`, ADRs, feature `intent.md` provenance), where a
  historical mention is a legitimate record. Show the diff, then replace **only** these
  exact pairs. Old-token cells are shown **without** the leading `/` so this ledger file
  itself passes the phantom-skill lint guard; in a managed repo they carry the leading
  `/`, and the pair applies to that slash-prefixed form.

  | # | Old token | New | Lands in |
  |---|---|---|---|
  | 1 | `steer:conventions` (slash-prefixed) | `/steer:reference conventions` | CLAUDE.md, README.md, PR template |
  | 2 | `steer:traceability` (slash-prefixed) | `/steer:reference traceability` | same |
  | 3 | `steer:design-sources` (slash-prefixed) | `/steer:reference design-sources` | same |
  | 4 | `steer:context-hygiene` (slash-prefixed) | `/steer:reference context-hygiene` | same |

  **False-positive guard:** the mode name must directly follow `/steer:` - never rewrite
  an already-correct `/steer:reference <mode>` (there the mode follows `reference `, not
  the colon), and never a prose word like "conventions" that is not slash-prefixed.
  Idempotent: once applied the precondition is empty, so re-running is a no-op.

### v3.1.0 - repo profile marker back-fill

- **What & why:** repos now carry a **profile** marker (`<!-- steer:profile=app -->`,
  or `infra`/`service`/`library`/`cli`) on the `CLAUDE.md` `## Profile` section,
  read by `/steer:sync` and `scripts/scan-capabilities.sh` to decide which scaffold
  overlay applies. A repo bootstrapped before profiles has no marker. Readers
  default a missing marker to `app` (every pre-profiles repo was an app monorepo),
  so this is not a *capability gap* (nothing is broken) - but stamping the marker
  makes the profile explicit and lets a later profile change be a deliberate edit.
  It is an **in-file write into an existing materialized file** (CLAUDE.md), not a
  new file, so it belongs here rather than on the capability axis.
- **Precondition:** `CLAUDE.md` exists and carries no profile marker - this grep
  fires:

  ```sh
  test -f CLAUDE.md && ! grep -qiE '<!--[[:space:]]*steer:profile=' CLAUDE.md && echo pending
  ```

  No `CLAUDE.md`, or a marker already present => no-op.
- **Action:** read-then-propose. Add a `## Profile` section carrying
  `<!-- steer:profile=app -->` (the safe default - only change it to another
  profile if the repo is *clearly* infra/library/cli/service and the dev confirms),
  modeled on `templates/scaffold/CLAUDE.template.md`. Place it near the `## Delivery mode`
  section. Idempotent: once the marker is present the precondition is empty, so
  re-running is a no-op.

### v2.11.0 - MCP servers move from the scaffold into the plugin

- **What & why:** the `github` + `markitdown` MCP servers used to be scaffolded as
  a per-repo `.mcp.json` (from `templates/scaffold/mcp.json`). They now ship with
  the **plugin itself** (`plugins/steer/.mcp.json`), so every repo that enables
  steer picks them up centrally and they refresh on `/plugin update` - no frozen
  per-repo copy to drift. A repo bootstrapped before this change still carries the
  old repo-local `.mcp.json`; its `github`/`markitdown` entries now **duplicate**
  the plugin-shipped ones (same server keys from two sources), so the repo-local
  copy is redundant and, being frozen, would silently diverge from the maintained
  plugin copy. Additive reconciliation can't remove it (a deletion), and it isn't
  a capability gap - so it's a migration.
- **Precondition:** a repo-local `.mcp.json` exists whose servers duplicate the
  plugin's - this grep fires:

  ```sh
  test -f .mcp.json && grep -qE 'api\.githubcopilot\.com|markitdown-mcp' .mcp.json && echo pending
  ```

  No file, or a `.mcp.json` that defines only product-specific servers => no-op.
- **Action:** read-then-propose, show the diff first.
  - If `.mcp.json` defines **only** the `github` and `markitdown` servers (an
    unmodified old-scaffold copy), `git rm .mcp.json` - the plugin now provides
    both.
  - If it **also** defines product-specific servers, **keep the file** and remove
    only the `github` and `markitdown` keys, preserving every other server and
    value - never clobber a dev-added entry. The remaining repo-local servers
    merge additively with the plugin's.

  Idempotent: once the duplicated keys are gone the precondition is empty, so
  re-running is a no-op.

### v2.0.0 - `e22-standards` -> `steer` rebrand: in-file token rewrite

- **What & why:** 2.0.0 renamed the plugin `e22-standards` -> `steer` and dropped
  the redundant skill prefix. A repo bootstrapped before 2.0.0 still carries old
  tokens **inside** its materialized spine + scaffold - old slash invocations in
  `.github/pull_request_template.md`, `mise.toml`, `CLAUDE.md`, `README.md`; the
  dead marker `e22-standards@e22-plugins` in `.claude/settings.json`; the same
  marker in `.github/workflows/claude.yml`'s `plugins:` list; and `e22:` metadata
  markers in the spec spine. These are neither new files (capability repair) nor
  new sections (additive reconciliation) - they are **rewrites of strings that
  already exist**, which only a migration may do. The marketplace id `e22-plugins`
  and repo `element22llc/e22-plugins` are intentionally **unchanged** and must
  never be rewritten.
- **Precondition:** any materialized file still contains a stale token - this grep
  fires (run from repo root; the trailing filter protects the unchanged
  marketplace id):

  ```sh
  grep -rIE 'e22-standards|/e22-[a-z]|e22:(modes|state|source|kind|placeholder)' \
    --include='*.md' --include='*.yml' --include='*.yaml' --include='*.toml' \
    --include='*.json' . 2>/dev/null \
    | grep -vE '^(\./)?\.agents/skills/|element22llc/e22-plugins|steer@e22-plugins|"e22-plugins"'
  ```

  Empty output => already migrated (or a fresh post-2.0.0 repo) => no-op.
  `.agents/skills/` is generated and re-copied whole, so it is never rewritten. The
  `e22-standards` substring is *always* stale (the rebrand removed the name
  entirely), so it unambiguously flags the dead `e22-standards@e22-plugins` marker
  too - the marketplace exclusions match only the legitimate `steer@e22-plugins`,
  `element22llc/e22-plugins`, and `"e22-plugins"` forms, never that dead marker.
- **Action:** read-then-propose an **in-file token substitution** over the
  materialized spine + scaffold files only (never the verbatim `scripts/*`
  version-pin files - those are capability repair's verbatim re-copy). Show the
  diff, then replace **only** these exact pairs, longest/most-specific first.
  Old-token cells that begin a slash invocation are shown **without** the leading
  `/` so this ledger file itself passes the stale-`/e22-*` lint guard; in a managed
  repo they carry the leading `/`, and the pair applies to that slash-prefixed form.

  | # | Old token | New | Lands in |
  |---|---|---|---|
  | 1 | `e22-standards:e22-` (slash-prefixed) | `/steer:` | PR template, CLAUDE.md, README.md, mise.toml |
  | 2 | `e22-standards:` (slash-prefixed) | `/steer:` | any remaining qualified ref |
  | 3 | `<!-- e22-standards:` | `<!-- steer:` | HTML markers |
  | 4 | `"e22-standards@e22-plugins"` | `"steer@e22-plugins"` | `.claude/settings.json` `enabledPlugins` key |
  | 5 | `e22-standards@e22-plugins` | `steer@e22-plugins` | `claude.yml` `plugins:` (unquoted) |
  | 6 | `e22-<skill>` (slash-prefixed, a real skill name follows; **never** `plugins`) | `/steer:<skill>` | bare invocations, e.g. `init` -> `/steer:init` |
  | 7 | `e22:{modes,state,source,kind,placeholder}` | `steer:{...}` | spine metadata + `<!-- ... -->` markers |

  **False-positive guard:** never rewrite the marketplace id - `e22-plugins`,
  `@e22-plugins`, or `element22llc/e22-plugins` - even when slash-prefixed. Pairs
  1-5 and 7 are safe (they carry the `e22-standards` substring, a quoted/`@`-scoped
  marker, or the `e22:` colon namespace the bare id lacks). Pair 6 is the only
  dangerous one: apply it **only** when the token after `e22-` is a known skill
  name and **never** when it is `plugins`. Pair 4 both removes the dead key and
  produces the live key in one edit, value preserved. Follow with additive
  [Template reconciliation](SPEC-FRAMEWORK.md) for any template-tracked file.
  Idempotent: once applied the precondition is empty, so re-running is a no-op.

### v1.38.0 - GitHub Issue Forms replace Markdown templates; `tracker.md` gains frontmatter

- **What & why:** the bundled GitHub issue templates moved from Markdown
  (`bug-report.md`, `feature-request.md`) to PO-friendly YAML Issue Forms
  (`feature.yml`, `bug.yml`, `product-question.yml`, `improvement.yml`).
  Additive reconciliation adds the `.yml` forms but cannot delete the superseded
  `.md` files, and `spec/tracker.md` now carries a machine-readable frontmatter
  block the prose-only version lacks.
- **Precondition:** `.github/ISSUE_TEMPLATE/bug-report.md` or
  `feature-request.md` exists, or `spec/tracker.md` has no YAML frontmatter.
- **Action:** `git rm .github/ISSUE_TEMPLATE/bug-report.md
  .github/ISSUE_TEMPLATE/feature-request.md` (only those superseded by the new
  forms - keep any product-authored templates). Then run additive
  [Template reconciliation](SPEC-FRAMEWORK.md) against `templates/spec/tracker.md`
  to splice in the frontmatter **without overwriting edited values** (system,
  repository, ref format). Converting existing free-form `## Open questions` to
  the structured `Q-NNN` format is **opportunistic** - let `/steer:spec questions` do it
  when it next touches a question, not as a bulk rewrite.

### v1.25.0 - standalone `SPEC-QUESTIONS.md` retired; open questions move into the spine

- **What & why:** open questions used to accumulate in a standalone
  `spec/SPEC-QUESTIONS.md`. v1.25.0 retired it so questions live next to their
  context - per feature in `spec/features/*/intent.md` -> `## Open questions`,
  product-level in `spec/vision.md` -> `## Open questions` (and, when present,
  `spec/PRODUCTIONIZATION.md`). A fork from an older template revision still
  carries the file; additive reconciliation cannot delete it, so only a
  migration may. The SessionStart hook (`check-open-questions.sh`) surfaces the
  retired file every session, and **`/steer:spec questions` (default mode) applies
  this entry as a hard gate before its sweep** - so the heal usually happens on
  first touch rather than waiting for a sync. `/steer:spec questions bundle` is
  read-only and never applies it: it includes the file's `## Open` items in its
  gather untouched, with a notice to run the default `/steer:spec questions` first.
- **Precondition:** the retired file exists - this check fires:

  ```sh
  test -f spec/SPEC-QUESTIONS.md && echo pending
  ```

  No file => no-op.
- **Action:** migrate **and delete**, read-then-propose - a **move, not an
  answer**: never invent or resolve anything while migrating, and the deletion
  does **not** wait on the questions being answered. Do not skip it because the
  spine's `## Open questions` sections look empty - empty/placeholder sections
  are exactly the pre-state this migration fills.
  - Route each `## Open` item to its context: a question tied to a specific
    feature -> that feature's `spec/features/*/intent.md` -> `## Open questions`;
    anything product-level -> `spec/vision.md` -> `## Open questions`. Preserve
    each item's Context / Options / Owner notes; create the `## Open questions`
    section in the destination if it's absent.
  - For each `## Resolved` item: if the decision is already reflected in the
    owning `intent.md` / `contract.md`, drop it; otherwise fold the decision
    there first so it isn't lost.
  - Propose the migration (which items land where) **and the deletion
    together**; on a yes apply it and delete the file
    (`git rm spec/SPEC-QUESTIONS.md`). **Never keep the file alive as a working
    store** - do not "update it in place," move resolved items into its
    `## Resolved` section, leave deferred items under its `## Open`, or defer
    the retirement to "a later step." Its continued existence after the
    migration runs is a failure, not a deferral; only the migrated copies in
    the spine survive.

  Idempotent: once the file is gone the precondition is empty, so re-running
  is a no-op.

### v1.22.0 - `PRODUCTION-READINESS.md` -> `PRODUCTIONIZATION.md`

- **What & why:** the adoption/productionization brief was renamed from
  `/spec/PRODUCTION-READINESS.md` to `/spec/PRODUCTIONIZATION.md` to match the
  triage vocabulary (Keep/Refactor/Rewrite/Reject) the file now drives.
- **Precondition:** `spec/PRODUCTION-READINESS.md` exists.
- **Action:** `git mv spec/PRODUCTION-READINESS.md spec/PRODUCTIONIZATION.md`.
  Then run the additive [Template reconciliation](SPEC-FRAMEWORK.md) against the
  current `templates/spec/productionization.md` so any sections added since are
  spliced in. The old name on disk is itself a resume signal - migrate it
  **before** any fresh-vs-resume decision, so it can't be mistaken for a fresh
  adoption.

<!-- Template for a new entry - copy above the most recent one:

### [Unreleased] - <one-line what>

(Heading stays `[Unreleased]`; the release PR renames it to `### vX.Y.Z`.)

- **What & why:** <the structural change and the reason a repo must follow it>
- **Precondition:** <a check that is true only while the migration is still
  pending - e.g. "spec/OLD.md exists", "spec/features/*/spec.md exists">
- **Action:** <the concrete transform - `git mv ...`, move/merge, delete, an
  **in-file token rewrite** (an explicit list of old->new string pairs replaced in
  place across named files, with a false-positive guard), or a **whole-file or
  whole-section re-take** (the current template replaces the named file or bounded
  region; state the region's boundaries and what to carry forward) - applied
  read-then-propose, never clobbering filled-in content; follow with additive
  reconciliation if a renamed file is also template-tracked>

-->
