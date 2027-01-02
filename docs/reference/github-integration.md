# GitHub Actions integration

steer ships a few kinds of GitHub Actions integration. Two are installed by
default - `claude.yml` (keeps CI Claude consistent with local sessions) and
Dependabot (keeps dependencies patched, and manages the resulting PRs). Two
more are opt-in: a `gh aw` recipe for unattended automation, and
`copilot-setup-steps.yml`, which preinstalls the toolchain for GitHub's cloud
coding agent (see [Copilot support](../concepts/copilot-support.md)).

## `claude.yml` - the `@claude` mention workflow (default)

`/steer:setup init` and `/steer:setup adopt` install `.github/workflows/claude.yml` (source:
`plugins/steer/templates/github/workflows/claude.yml`). It runs
[`anthropics/claude-code-action@v1`](https://github.com/anthropics/claude-code-action)
when someone mentions `@claude` on an issue or PR.

### Why it loads the steer plugin

steer's whole premise is "org standards in **every** session" - injected by a
SessionStart hook the moment the plugin loads. Without extra wiring, the in-CI
agent would run as a stock, standards-less Claude: no stack defaults, no
Definition of Done, no spec/drift discipline. The shipped workflow closes that
gap by loading the plugin in CI through the action's purpose-built inputs:

```yaml
plugin_marketplaces: |
  https://github.com/element22llc/e22-plugins.git
plugins: |
  steer@e22-plugins
```

Once the plugin installs, its SessionStart hook injects `rules/*` exactly as it
does locally - the in-CI agent and the local agent are governed by the same
rules, with no duplicated system prompt.

!!! warning "settings.json does not work in CI"
    Do **not** try to load steer in CI via a `.claude/settings.json`
    `enabledPlugins` / `extraKnownMarketplaces` block (the mechanism used for
    *local* sessions). Those are gated behind an interactive trust dialog that
    headless/print mode skips, so they load nothing and fail **silently**
    (anthropics/claude-code [#13096](https://github.com/anthropics/claude-code/issues/13096)).
    The action's `plugins` / `plugin_marketplaces` inputs are the only CI path.

### Credentials

| Credential | Kind | Required | Purpose |
|---|---|---|---|
| `ANTHROPIC_API_KEY` | secret | always | Anthropic API auth for the action. A 401 in the log means it is missing, wrong, or mis-scoped. |

No marketplace credential is required: `element22llc/e22-plugins` is a **public**
repo, so the `plugin_marketplaces` fetch clones it anonymously over HTTPS -
`ANTHROPIC_API_KEY` is the only secret `claude.yml` needs. (While the marketplace
was private, a shared read-only **GitHub App** - `STEER_APP_ID` /
`STEER_APP_PRIVATE_KEY` - minted a short-lived clone token. That App and those
org variables/secrets are no longer needed and the workflow no longer references
them; org owners can retire them at their convenience.)

Verify by mentioning `@claude` and confirming the reply reflects steer standards
(e.g. it cites the Definition of Done) - that proves the plugin loaded, not just
that the action ran. The workflow log's `system/init` event also lists loaded
plugins. See the scaffold `README.md` -> "GitHub Actions secrets" for the
product-repo-facing version of this.

## Dependabot - dependency updates + scoped auto-merge (default)

`/steer:setup init` and `/steer:setup adopt` install one file and one CI job
(sources under `plugins/steer/templates/github/`):

- **`.github/dependabot.yml`** - the `github-actions` ecosystem is enabled live
  (every scaffolded repo ships workflows); the `npm` / `pip` / `docker` /
  `terraform` blocks are commented out for init/adopt to **uncomment per detected
  stack** (`terraform` is the one an `infra` repo needs) (mirroring how
  `ci.yml` gates stack steps). Each ecosystem opens one grouped PR for version
  updates and one for security updates (`applies-to: security-updates`;
  without it a group covers version updates only, so every security alert
  would open its own PR). `docker` scans `/` and `/apps/*`, where the scaffold
  puts each app's `Dockerfile`. **Major** version bumps are `ignore`d -
  they're deferred to a deliberate `policy/versions.yml` decision - and a
  security major arrives as its own PR.
- **The `dependabot-auto-merge` job in `.github/workflows/ci.yml`** - runs after
  `ci` (`needs: ci`) in the same run and merges a Dependabot **patch/minor** PR
  directly, pinned to the head `ci` just tested (`--match-head-commit`). It never
  approves and never arms native auto-merge, and it acts only on a PR into the
  default branch. **Major** bumps are never auto-merged; they get a "left for a
  human" comment.

!!! warning "A `ci.yml` other workflows call must get its scopes from them"
    The job declares `contents: write` and `pull-requests: write`. If `ci.yml`
    also has `on: workflow_call`, every workflow that calls it must grant both
    scopes. GitHub checks them at startup, before the job's `if`, so a narrower
    caller fails on every run while PR-triggered CI stays green. The sync
    capability scan reports such a caller, and sync proposes adding the grant
    to the calling job.

### The review-gate exception

steer normally requires a human-approved PR before anything lands on `main`. The
auto-merge job is a **deliberate, documented exception**: dependency bumps don't
touch application logic, so the human *review* is waived. It is **not** a waiver
of the tests - the job only runs once `ci` passed on that exact commit, and a job
gates the merge only if it is in the auto-merge job's `needs`. A bump that breaks
tests, lint, or the version-pin scan never lands. **CI, not a human, is what
guarantees the bump is safe.** The exception is declared in
`policy/branch-protection.yml` and the scaffold `README.md` branch-protection
section.

Because it never approves, the exception fires only where branch protection
requires no review: the `solo` profile, or a repo with no protection at all (a
private repo on GitHub Free). Under the `team` profile the job leaves a notice and
the bump waits for a human approval like any PR.

!!! note "Scoped to Dependabot's own commits"
    The job runs only when the PR's **author** (`pull_request.user.login`) and
    the pusher of this head (`github.actor`) are both `dependabot[bot]`; either
    alone can be moved by a writer. Before merging it lists the PR's commits and
    refuses unless every one is authored by `dependabot[bot]`, committed by
    `web-flow` and signature-verified, so a commit anyone else pushes onto the
    branch takes the PR out of the exception.

`/steer:setup protect` enables Dependabot **alerts** and **security updates** (so
security PRs get opened) alongside secret scanning. The exception needs no other
repo setting.

!!! note "Secret scanning is paid on a private repo"
    On a private or internal repo, secret scanning and push protection need
    GitHub Secret Protection, billed per active committer, and the API enables
    it without a cost prompt. protect reports them there as `licensed - not
    enabled` rather than drift, and enables them only when the dev asks after
    the cost is named. The scaffold's `ci:security` stage runs gitleaks over
    every commit, so each repo has a secret gate on any plan. protect reports a live **"Allow GitHub Actions to create and approve
pull requests"** as drift - the retired approve-based design asked for it, and it
lets any workflow approve any PR - and turns it off on confirmation. A
`GITHUB_TOKEN` merge triggers no `push` workflows, so a bot-merged bump does not
deploy non-prod on its own. `/steer:setup sync` keeps the job wired (the
`dependency-automation` capability) and migrates a repo off the old standalone
`dependabot-auto-merge.yml`.

## Production promotion gate

Branch protection covers more than the default branch. `policy/branch-protection.yml`
also describes a long-lived **`prod`** branch and the `release/**` snapshot
branches, and `/steer:setup protect` applies protection to every entry in its
`protected_branches` list, not just `main`.

This is how the [deployment standard](../concepts/deployment.md) enforces its
production gate without GitHub Enterprise. Promotion to production is a **Release
PR from a `release/vX.Y.Z` snapshot into `prod`** (an incident fix comes from
`hotfix/*` instead); the approvals on that PR *are* the production approval - they
stand in for the deployment-environment approvals that only GitHub Enterprise
provides. Merging it auto-deploys production, and nothing is ever pushed to
`prod` directly.

`/steer:setup protect` applies all of it as repository rulesets, one per
branch, each owned by its name:

- **`steer: default branch`** on the default branch - required PR, required
  `ci` check, no force push, no deletion. A ruleset blocks only what it lists,
  so force pushes and deletion are rules here, where classic protection blocked
  them implicitly.
- **`steer: <name>`** on any other branch the policy declares, with the same
  shape.
- **`steer: prod approvals`** on `prod` - every `prod` field, no force push, no
  deletion: 2 approvals with one from the PO team
  **and** one from the dev team ("required reviewers"), last-push approval,
  stale-review dismissal, merge commits only, no bypass actors. The team slugs
  are per repo; protect asks for them when the policy leaves them empty. Both
  teams need Write access. A user-owned repo has no teams, so it keeps the
  2-approval count without the per-team rule.
- **`steer: release branches`** on `release/**` - a QA fix lands only through a
  PR with one approval and a green `ci`. The `ci` requirement is not enforced
  when the branch is created (`do_not_enforce_on_create`), so `promote` can
  create it at its changelog cut; `ci` then runs on the Release PR. The
  trade-off: GitHub applies neither rule to the push that creates a branch, so
  a writer can create a `release/**` branch at any commit, reviewed or not. A
  workflow that runs on a push to `release/**` runs that commit's own copy, and
  under the release hold the held environment deploys it once its Release PR
  opens. The gate into `prod` is unchanged. A repo whose ruleset
  predates the flag re-runs `/steer:setup protect` once - until then `promote`
  stops at the refused push and says so.

`verify` reads those rulesets and each branch's effective rules, so a ruleset of
the repo's own or its organization that already meets the policy is reported
compliant rather than doubled. Anyone with read access can run it; whether
admins can bypass is asserted only from an admin's read, and a bypass list the
read omits is reported `unreadable`. A classic branch-protection rule still on a branch is
reported `legacy`: `apply` writes the ruleset, reads it back active and
compliant, and only then offers to delete the classic rule, on a confirmation of
its own. Until then both layers are enforced together, and a classic setting
stricter than the policy keeps binding. A refused ruleset write leaves the
classic rule as it was.

It also turns on the repo settings `delete_branch_on_merge`, so a merged release,
hotfix or merge-back branch is deleted and the release snapshot lives only as
long as its Release PR, `allow_merge_commit`, which the merge-back PR needs,
and `allow_auto_merge`, which lets an approval merge a Trivial PR `/steer:work`
armed.
Linear history is off on the default branch for the same reason: features still
squash, and the merge-back is the one merge commit `main` takes.

`/steer:setup sync` keeps the policy file and the protection in step as the
plugin evolves.

`ci` is a *required* check on `prod` and on the release branches as well as
`main`, and a PR into a batch or another work branch needs its result before
review. So the shipped `ci.yml` has no `branches:` filter on `pull_request`: it
runs on every base branch, and its `types` include `edited`, so retargeting a PR
re-runs `ci`. A repo whose `ci.yml` still names branches there sees a PR into any
other one wait forever on a check that never reports; `/steer:setup sync`
proposes removing the filter and never adds one. On a PR into `prod`, `ci` also runs `ci:promotion`: the head must be `release/*` or
`hotfix/*`, and a release must contain `prod`, so it never drops a hotfix or QA
fix `prod` already ships.

The `push:` triggers of `ci.yml` and `release.yml` name the repo's default
branch. GitHub takes no expression there, so `/steer:setup` writes the real name
where it is not `main`, and `/steer:setup sync` corrects a repo that still has
`main`: until then a push to its default branch runs no CI and publishes no
release.

After a release or hotfix PR merges, the scaffold's `merge-back.yml` pushes
`merge-back/<pr>-to-main` at prod's tip and comments a link; a dev opens the PR
and merges it with **Create a merge commit**. It does not
open it itself, because letting `GITHUB_TOKEN` open PRs needs "Allow GitHub
Actions to create and approve pull requests", the setting protect reports as
drift. A GitHub App token is the opt-in for opening it automatically. See
[Deployment & environments](../concepts/deployment.md#promotion) for the full
promotion model.

### `promote.yml` - the release cut as a button (opt-in)

`/steer:work promote` needs a session. A team that wants to cut a release
without one installs the scaffold's `promote.yml`: a `workflow_dispatch` run
(**Actions -> Promote to prod -> Run workflow**, from the default branch) that runs the
same `scripts/promote.sh`, with no agent.

| Step | Token | What it does |
|---|---|---|
| Plan | `GITHUB_TOKEN`, read-only | `promote.sh plan`: one state, the version and why, and what a human does next, all written to the job summary |
| Cut | a GitHub App token, minted only when the plan says a release is ready | `promote.sh cut`: pushes `release/vX.Y.Z` and opens the Release PR into `prod` |

It never merges or deploys. A run that stops on a state (a release already in
QA, prod not merged back, a red default branch, a blocking question nobody
answered, a changelog fragment changie cannot read, ...) is red; "nothing to
promote" is green. The inputs are `bump` (`auto` reads the changelog fragments
and breaking-change commits), `no_version` and `base` (a default-branch commit
to release; empty releases its tip).

- **It needs a GitHub App**, installed on the repo with Contents and Pull
  requests write: the client ID in the `RELEASE_APP_CLIENT_ID` variable, the
  private key in the `RELEASE_APP_PRIVATE_KEY` secret. `GITHUB_TOKEN` cannot
  stand in: a branch it pushes starts no workflow run, so the Release PR would
  wait on a `ci` that never reports, and opening the PR would need the setting
  above. The first step fails with that message when the variable is unset.
- **The Release PR's author is the App**, so the person who ran the workflow
  may be one of its two approvers, where whoever pushes and opens the PR
  cannot. That is why, once it is installed, `/steer:work promote` dispatches
  it (`promote.sh dispatch`, pinned to the commit the session showed) instead
  of cutting in the session, and reports the PR the App opened. With the
  workflow absent it cuts in the session; with the App not set up yet it
  stops, and cuts in the session only on the requester's explicit yes. The
  PO-team plus dev-team requirement is unchanged, and the run comments who
  started it, with every warning of the plan.
- **Anyone with write access can run it**, as anyone with write access can run
  `/steer:work promote`; the production gate is still the approvals on the
  Release PR.
- **Not installed by `/steer:setup init` or `adopt`.** Ask for it; it installs
  with `scripts/promote.sh` and is locked in `actions.lock` like every
  workflow.

## Agentic workflows (`gh aw`) - optional, opt-in

[GitHub Agentic Workflows](https://github.com/githubnext/gh-aw) (`gh aw`) is a
GitHub Next tool for authoring CI automation as natural-language Markdown that
**compiles** to a standard Actions `.lock.yml`. It can run **unattended** - on
repository events or a schedule, with no `@claude` mention - which `claude.yml`
cannot do, since it only reacts to `@claude`. (steer's own autonomous path is
`/steer:work drive`, run in a Claude Code session rather than in Actions.)

steer ships **one example** workflow,
`plugins/steer/templates/github/agentic/triage.md` (unattended issue triage that
runs when an issue is opened/reopened and classifies it against the steer label
taxonomy and Issue Types). It is **not** installed by `/steer:setup init` or
`/steer:setup adopt` and is deliberately absent from `MANIFEST.md`'s install map
(the manifest names the directory only to say it does not ship) - you opt in
deliberately.

That label taxonomy is bootstrapped by the local `/steer:work issues` lifecycle, which
runs `gh label create --force` inline for repo-level label setup - the one
sanctioned exception to routing all tracker I/O through the issue-scoped
`/steer:tracker-sync` gateway, which has no op for repo-level label creation.

### Why it is not in the default scaffold

- gh-aw is a self-described **research demonstrator** - *"not a product, not even
  a technical preview."* Committing it into every product repo would couple
  steer's deterministic, pinned, human-gated posture to a preview tool.
- It overlaps with steer's own issue lifecycle. `/steer:work issues triage` (via
  `/steer:tracker-sync`) already triages interactively. Run **one** of the two,
  not both, or you double-triage every issue.
- It introduces a second agent engine and a manual compile step (`.lock.yml`)
  that the team owns and must keep current (`gh aw update`).

### The recipe

1. Install the CLI: `gh extension install github/gh-aw`.
2. Copy `plugins/steer/templates/github/agentic/triage.md` into your repo's
   `.github/workflows/` and adapt it.
3. Compile: `gh aw compile triage.md` -> produces `triage.lock.yml`.
4. **Review the generated lock file before trusting it** - confirm the only
   write-backs are the declared `safe-outputs` (the example is advisory-only: it
   relabels, sets the Issue Type, and comments, but never closes issues or
   resolves product/technical questions - those stay human-gated) and confirm
   every action it references is **SHA-pinned** (gh-aw pins by default; keep it).
5. Set `ANTHROPIC_API_KEY` (the example uses the Claude engine, consistent with
   local sessions) and commit both files.

See the [authorization model](../concepts/authorization-model.md) for why the
human gate on merge/close/deploy is preserved here.
