# `/steer:work promote` - open the production release PR

Read this file only when `promote` is the subcommand. It is **not
issue-scoped**: the thing being delivered is
everything already merged to the default branch, which is why the skill's
Preconditions step 0b exempts it from the tracker read and the issue
find-or-create.

**What this owns and where it stops.** It cuts the release branch, changelog
included, and opens the Release PR - **one PR per release**. **Merging it is
the production gate and stays human** (rule `45-delivery` -> Deployment &
environments) - never `gh pr merge` here, never deploy, never push to `prod`.

**Who runs it.** A dev or the PO: it opens a PR and changes no code. With a PO,
speak plainly and drive git and `gh` yourself; the merge still goes to its
approvers. A repo that installed the opt-in `.github/workflows/promote.yml`
can also cut from the Actions tab with no session; it runs the same script,
so say so when someone asks for a release without you. Where it is installed,
this mode has it cut too (Step 3), so whoever asked can approve the release.

**The shape.** The Release PR comes from a `release/vX.Y.Z` snapshot of the
default branch, never from `main` itself, so prod receives exactly what QA
tested while `main` keeps taking merges. The changelog cut is a commit on that
branch, not a PR into `main`: it reaches `main` with everything else when prod
is merged back (`.github/workflows/merge-back.yml`), as a hotfix's cut does.
While the Release PR is open, the held environment (`policy/delivery.yml`
`release_hold`, default `non-prod`) runs the release branch instead of `main`,
and QA fixes land on the release branch.

**A script does the checking and the cutting; you do the judging.** Every
precondition, the version and the cut are `promote.sh`'s. Never redo one of
its checks by hand and never run the cut's commands yourself: act on the
`state=` it prints.

## Step 1 - plan

```sh
sh "${CLAUDE_PLUGIN_ROOT}/scripts/promote.sh" plan
```

On a host with no plugin scripts, run the repo's own byte-identical copy with
the same arguments, here and below: `sh scripts/promote.sh plan`. Neither
exists -> stop: `/steer:setup sync` installs it.

It fetches, changes nothing else, and prints `key=value` lines. `base` is the
default-branch commit everything below is pinned to. Relay each `warning=`
line. Where one names a blocking question, ask whether this release ships what
it is about; if it does, treat it as `question-open`. `gate_assumed=yes` -> say
`policy/delivery.yml` declares no `production_gate` and `prod-branch-pr` was
assumed. Then act on `state`:

| `state` | What to do |
|---|---|
| `unreadable` | A read the release depends on failed (`detail`). **Stop** and report it; never treat it as "nothing open". |
| `gate-not-pr` | **Stop.** `gate=github-environment`: the gate is a deployment-environment reviewer, not a PR - say which environment protects prod if the repo declares one, and that approving a deployment is the human's own action. `gate=manual`: read out the pending fragments so the human knows what they are about to ship, and name the deploy command only if the repo documents one. Under either, no cut marks what shipped: once the human says it is out, ask which `approved` features users now see and set those to `live` in a spec PR. `gate=none`: this repo declares no production; if that is wrong the fix is one line in `policy/delivery.yml`, not a flag here. |
| `no-prod-branch` | **Stop.** The branch-based gate was declared but never adopted: a dev creates it (`git branch prod main && git push -u origin prod`) and runs `/steer:setup protect`. Do not create it yourself - an unprotected `prod` is a gate that looks real and is not. |
| `prod-unprotected` | Say prod does not ask for the review its policy declares, so the Release PR could merge with none, and recommend `/steer:setup protect`. Continue only if a dev says so - a PO running `promote` asks one; record who did - by running `plan` again with `--allow-unprotected`, and the cut with it too. |
| `release-in-qa` | That release (`pr`, `branch`) is in QA: no new cut. Refresh its body - write `promote.sh body origin/<branch>` to a file, then `gh pr edit <pr> --body-file <file>` - report it and **stop**. `contains_prod=no` -> a hotfix reached prod since: name the open `merge-back/*` PR into the release branch for a dev to merge. `main` still lists the fragments this release consumed until its merge-back lands. |
| `several-releases-open` | **Stop** and list them (`detail`): one release at a time, and which one stays is a human's call. |
| `default-pr-open` | A PR from the default branch into `prod` is open (`pr`). **Stop** and ask to close it before a snapshot replaces it; close it (`gh pr close`) only on a yes. |
| `not-merged-back` | Prod holds commits `main` lacks (`detail`): a release cut now would ship without a hotfix or a QA fix. **Stop.** `pr` -> name that merge-back PR for a dev to merge with **Create a merge commit**. No `pr` -> push one at prod's tip (`git push origin origin/prod:refs/heads/merge-back/<short-sha>-to-main`) and open its PR into the default branch. |
| `abandoned-release` | A `release/*` branch that never reached `prod` is on origin with no open PR: its PR was closed (`pr`), its name is not one `promote` gives (`branch` alone), or there are several (`detail`). **Stop** and report it: it may hold QA fixes that exist nowhere else, so what becomes of it is a dev's call - reopen its PR, or delete the branch so the next run cuts a fresh release. **Never force-push or delete it** yourself, never cut beside it. One whose PR was squashed into `prod` is listed too - say so, a dev deletes it. |
| `old-cut-pr-open` | A `chore/release-*` changelog-cut PR from the old two-PR flow is open (`pr`). **Stop** and ask a dev: merge it, and the next plan reports `version-already-cut`; or close it, and the next plan cuts on the release branch. Never both. |
| `default-red` | `ci` failed on `base`. A red default branch is not promotable: report it and **stop**. |
| `question-open` | A blocking question is unanswered on a feature this release ships, or on the product itself and held for production (`detail` names file, id, status and owner; `deferred` is not an answer). **Stop**: show each one and offer `/steer:spec questions`, naming the ids - its sweep skips a `deferred` one nobody named. Its owner answers it, or says it no longer blocks (`impact: non-blocking`), in a PR into the default branch; then run `plan` again. No flag skips it. |
| `nothing-to-promote` | Prod already has everything. Say so. |
| `fragment-unreadable` | `changie` cannot read a pending fragment (`detail` names each file and why), so no bump can cut it. **Stop.** Offer to fix the named files through a PR into the default branch, then run `plan` again once it merges - never `--bump`, never a fix on a release branch. |
| `bump-undetermined` | `changie` could not pick a bump (`detail`) - the repo's `.changie.yaml` kinds carry no `auto:` level. Read the pending fragments, choose `major`, `minor` or `patch`, say why, and run `plan` again with `--bump <level>`. |
| `release-unopened` | A release branch is pushed and never had a PR (`branch`): an earlier cut stopped after its push. Step 3 opens the PR from it, whatever merged into the default branch since; nothing is cut again, so a `--bump` changes nothing. |
| `version-already-cut` | `version` was cut on the default branch the old way or by hand (`cut_commit`). Step 2, then Step 3 snapshots that commit without cutting again - say which commit. |
| `no-version` | Commits to ship and no pending fragment. Say so plainly rather than inventing an entry: either the merged work changes nothing a user sees (Step 3 with `--no-version`, a `release/<short-sha>` branch, no tag) or fragments were missed (the fix is to add them through a PR, not here). |
| `ready` | Step 2. |

## Step 2 - show what would ship

For `ready`, `version-already-cut` and `no-version`, show together, read-only
and at `base` - what ships is what was shown:

- **The entries:** the prose of the pending fragments (`git show
  <base>:.changes/unreleased/<file>`), not their filenames - that is what a
  reader will get.
- **The diff:** `git log --oneline origin/prod..<base>` and `git diff --stat
  origin/prod..<base>`.
- **The version:** `version`, its `bump` and the `bump_reason` the plan gave.
- **What goes live:** the features in `live`, by title - `approved`, and their
  tracker issue closed as completed. The cut sets their `Status:` to `live`. What
  it gets wrong, a human names and a PR into the release branch corrects after the
  cut: a feature that ships hidden goes back to `approved` (later releases leave
  it, and the PR that shows it to users sets `live`); one left out although users
  now get it - another tracker, or an issue still open - becomes `live`. Then run
  `promote` again, which refreshes the Release PR's body.

**The bump is the plan's.** The highest pending kind sets it (`Breaking`
major, `Added`/`Changed` minor, the rest patch); a `!` or `BREAKING CHANGE:`
commit since prod raises it to major; below `1.0.0` a breaking change stays a
minor. Override it with `--bump <level>` only for a reason you state: a
fragment whose prose describes a break its kind missed (`major`, or `minor`
below `1.0.0`), or a dev who asks for `1.0.0` (`major`). Settle it now: closing
the PR of a release cut at the wrong version leaves its `release/vX.Y.Z` branch,
which the next run reports as abandoned until a dev deletes it.

## Step 3 - cut the release branch and open the Release PR

**`workflow=yes` -> dispatch, unless Step 1 called for `--allow-unprotected`.**
GitHub never lets a PR's author approve it, and the `prod` ruleset bars its last
pusher too, so whoever runs `cut` cannot approve their own release.
`promote.yml` cuts under its GitHub App instead, and the person who asked can
then be one of the approvers:

```sh
sh "${CLAUDE_PLUGIN_ROOT}/scripts/promote.sh" dispatch --base <base>
```

Pass the same `--bump` and `--no-version` as the cut would take. It starts the
run on the default branch, pinned to `base`, and waits for it, so give the
command your longest timeout. Cut off before it ends, the run goes on: once it
ends, run `plan` again - `release-in-qa` names the PR it opened.

| It ends with | Then |
|---|---|
| `state=opened` | Report `pr_url` and `run_url`, relay the warnings in the workflow's comment on that PR (`gh pr view <pr> --comments`), then hand off (Step 4). |
| `state=workflow-failed`, `failed_step=Require the GitHub App` | The workflow is installed and its App is not set up (`RELEASE_APP_CLIENT_ID`, `RELEASE_APP_PRIVATE_KEY`). **Stop** and say so: setting it up is the fix. Cut here instead only on the asker's explicit yes, after saying they then cannot approve the release - on a one-dev team, nobody can. |
| `state=workflow-failed`, any other step | Report `run_url` and `failed_step`, and **stop**: its job summary says what the plan saw. Run `plan` again before anything else. |
| `state=dispatched` | This `gh` prints no run link. Name the Actions tab, run `plan` again once the run ends, and act on its state. |
| `state=dispatch-failed` | Report `detail` and **stop**. |
| `state=nothing-to-promote` | Say so. |

A release branch a session already pushed (`release-unopened`) keeps that
pusher out of the approvers either way.

`workflow=no`, or `--allow-unprotected`: cut here (the plan's `next=` names
the right command either way), and say in the handoff that whoever asked for it
cannot approve it. Under `profile: solo` nobody has to: skip that line.

```sh
sh "${CLAUDE_PLUGIN_ROOT}/scripts/promote.sh" cut --base <base>
```

Pass the plan's `base`, plus `--bump <level>`, `--no-version` or
`--allow-unprotected` where Step 1 or 2 called for one. It re-runs the plan at
that commit and stops on any state Step 1 stops on. Otherwise it cuts
(`changie batch`, `changie merge`, the `live` statuses) in a temporary worktree,
so your checkout and branch never move; pushes the cut as the first commit of
`release/vX.Y.Z` by refspec, so a refused push leaves nothing behind; and opens
the Release PR into `prod` with a body it writes - the entries, why this version,
the features it marks live, the commits, the QA rules, and that merging deploys
production. Do not rewrite that body.

| It ends with | Then |
|---|---|
| `state=opened` | Report `pr_url` and hand off (Step 4). |
| `state=push-refused-ci` | The repo's `steer: release branches` ruleset predates this flow and asks for a green `ci` on a commit no run has seen. **Stop**: a dev re-runs `/steer:setup protect`. Never force, never edit a ruleset here. |
| `state=push-refused` | Report `detail` and **stop**. |
| `state=release-unopened`, exit 2 | The branch is pushed and the PR did not open (`detail`). Run the same `cut` again: it opens the PR from that branch. |

**Nothing lands on the default branch here.** Until the merge-back, `main`
keeps the consumed fragments and the previous `CHANGELOG.md`; the merge-back
removes the first and brings the second. Fragments merged to `main` after
`base` are untouched by it and wait for the next release. The cut commit runs
no commit hook - it is generated in a checkout the toolchain does not trust -
and `ci` on the Release PR is what checks it.

Do not watch CI to green here and call the work done: on a Release PR the
meaningful signal is the approval, not the run.

## Step 4 - while the release is open (QA)

Say this once, in the handoff, so the team knows the rules of the window:

- **The held environment runs the release branch, and the PO tests it there**
  for as long as QA needs. Product deploy jobs ask
  `scripts/release-target.sh` which branch to deploy (`infra/README.md` ->
  Release flow). Merges into `main` keep landing; they deploy once the Release
  PR closes. `release_hold: none` turns this off.
- **A QA defect is fixed on the release branch**: a `qa-fix/<n>` branch from
  `release/v<version>`, a PR into it, one dev approval, `ci` green. It needs **no
  changelog fragment** - the release entries already describe the work it
  repairs (`ci:changelog` passes PRs into `release/*`). The merge redeploys the
  held environment and dismisses the Release PR's approvals (stale-review
  dismissal on `prod`), so QA re-tests and the approvers look again.
- **A hotfix during QA** reaches the release branch too: `merge-back.yml`
  pushes a merge-back branch into it beside the one into `main`. **A dev merges
  that one before anyone approves the Release PR**, whose green `ci` predates the
  hotfix: the merge is a push, so `ci:promotion` runs against the new `prod`.
  Re-running the old checks proves nothing - GitHub repeats them on the merge
  commit they first ran on, so they stay green with the hotfix missing.
- **Who approves the Release PR**: a member of the PO team **and** a member of
  the dev team (the `prod` ruleset, `/steer:setup protect`); never its author.
  Under `profile: solo` (`policy/branch-protection.yml`) no approval exists to
  wait for: the one dev reads the PR, then merges it.

## Step 5 - after the merge

Merging deploys production and `release.yml` tags `vX.Y.Z`. Then
`.github/workflows/merge-back.yml` pushes `merge-back/<pr>-to-main` at prod's
tip and comments a link on the merged PR; a dev opens that PR and merges it with
**Create a merge commit**, never squash - a squashed merge-back leaves prod out
of `main`, and the next Release PR fails `ci:promotion`. That PR is also what
brings the cut to `main` - `CHANGELOG.md`, `.changes/vX.Y.Z.md`, the consumed
fragments gone, the released features `live` - so until it merges, `promote`
refuses the next release (`not-merged-back`). A conflict is resolved on the
merge-back branch by merging `main` into it, never on `prod`. No `merge-back.yml`
installed -> push the branch by hand (Step 1, `not-merged-back`). GitHub deletes
the merged release branch (`delete_branch_on_merge`, applied by `/steer:setup
protect`); with that setting off, name the merged `release/*` branches for a
human to delete - `promote` never deletes a branch.

## Recommend the next action

Per `NEXT-ACTIONS.md`, derived from the state the run stopped on:

| State | Category | Action |
|---|---|---|
| `unreadable` | Blocking now | Fix what `detail` names (`gh auth status`, the network, `mise install`), then `/steer:work promote` again |
| `gate-not-pr` | Human decision required | The declared gate is the human's own step (no command) |
| `no-prod-branch`, `prod-unprotected` | Blocking now | `/steer:setup protect` |
| `default-pr-open`, `several-releases-open` | Human decision required | Close what is in the way so one snapshot can be the release (no command) |
| `not-merged-back` | Human decision required | A dev merges the open merge-back PR with **Create a merge commit** (no command) |
| `default-red` | Blocking now | Fix the build before promoting |
| `question-open` | Human decision required | The owner of each question in `detail` answers it or reclassifies it - `/steer:spec questions`, then `/steer:work promote` again |
| `push-refused-ci` | Blocking now | `/steer:setup protect` (a dev), then `/steer:work promote` again |
| `abandoned-release` | Human decision required | A dev decides what becomes of that branch and its QA fixes (no command) |
| `old-cut-pr-open` | Human decision required | A dev merges it or closes it (no command), then `/steer:work promote` again |
| `fragment-unreadable` | Blocking now | Fix the files `detail` names through a PR, then `/steer:work promote` again |
| `bump-undetermined` | Human decision required | Choose the bump, then `/steer:work promote` again |
| `opened`, `release-in-qa` | Human decision required | The PO tests on the held environment and signs off; a PO and a dev approve and merge - **that merge deploys production** (no command) |
| Release merged, merge-back pending | Human decision required | A dev opens the merge-back PR from the bot's link and merges it with **Create a merge commit** (no command) |
| `nothing-to-promote` | Complete | `No action is currently required.` |
