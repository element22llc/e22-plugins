# Changelog

All notable changes to the `e22-plugins` marketplace. Each plugin is versioned
in its own `.claude-plugin/plugin.json`; this file records what changed and when.

## 7.44.1

- **Fixed: `/steer:status` no longer reports cancelled work as shipped.** The
  client report listed every issue closed in the period, so one closed as not
  planned or as a duplicate read as delivered, and a milestone's progress
  counted it as done. Both now count only issues closed as completed.

- **Fixed: `/steer:work` no longer records a finished PR as blocked because a
  job was skipped.** `finish`, `queue` and `drive` read any skipped check as a
  failure, and two jobs of the shipped `ci.yml` skip on every PR a person
  opens: `docs-pdf` runs on a push only, `dependabot-auto-merge` on
  Dependabot's PRs only. Only the checks the base branch requires now decide:
  `ci`, unless the repo added one. A skipped `ci` still does not count as
  green.

- **Fixed: steer can write its progress block on an issue a person filed.**
  Such an issue has no `steer:managed` block, and the helper that writes the
  body refused it, so the block was never added and every later progress
  write failed too. The helper now adds the first block below the person's
  text, which it keeps byte for byte. A malformed or second block is still
  refused. The tracker gateway also says that it writes every `steer:` marker,
  not only the state, and repairing an invalid source or kind now refreshes
  the label or Issue Type that derives from it.

- **Fixed: a production hotfix can no longer merge without its version, and a
  merged Dependabot PR no longer turns `main` red.** `ci:changelog` passed every
  PR into `prod`, so a hotfix that skipped `changie batch patch` shipped with no
  version, tag or changelog entry. A `hotfix/*` PR into `prod` that ships code
  now fails until it carries that cut. The same check ran again on `main` when a
  person merged a Dependabot PR and asked for a fragment the bump cannot carry;
  a push made only of Dependabot's commits now passes. `/steer:setup sync`
  proposes both changes to existing repos.

- **Fixed: CI runs on a PR into any branch, not only `main`, `prod` and
  `release/**`.** steer tells you to land several fixes through sibling PRs into
  a `batch/<slug>` branch and to stack a PR on unmerged work, but the shipped
  `ci.yml` never ran on either, so those PRs were reviewed and merged unchecked.
  The `pull_request` trigger no longer filters by branch. A PR into `batch/*`
  needs no changelog fragment, since the batch's own PR into the default branch
  brings it, and Dependabot auto-merge stays limited to the default branch. A
  repo that stacks or batches PRs will use more Actions minutes. `/steer:setup
  sync` proposes the change to existing repos.

- **Fixed: a deliberately older base image can be marked in a Dockerfile.** steer
  asked for `# steer:allow-pin <reason>` on the pin's own line, but Docker
  rejects a comment after `FROM`: the marked file failed to build, and the
  unmarked one failed the version-pin check. The write-time hook and the CI
  scanner now also accept the marker alone on the line above the pin, for that
  one pin. `/steer:setup sync` installs the new scanner in existing repos.

- **Fixed: the documented cure for a port clash now works.** The scaffold README,
  `.env.example` and the conventions said to change `POSTGRES_PORT` in `.env`,
  which does nothing under `mise run`, where `scripts/worktree-env.sh` exports its
  own value. They now give the one-line command that moves a checkout's ports,
  `DATABASE_URL` included. In a workspace, each member needs its own port
  variable, because one environment reaches every included compose file. The
  advice to set `COMPOSE_PROJECT_NAME` in `.env` is gone for the same reason.
  `/steer:setup sync` proposes the new text to existing repos.

- **Fixed: the rules agree on who may touch `/infra`.** The High-risk rule let an
  agent edit infrastructure code once a dev signed off the plan, while the gates
  rule and the subagent brief said never, even when asked. Editing it now takes
  that sign-off and the PR review, before production included. Applying it
  (`tofu apply`, `terragrunt apply`, an Ansible run against a real host) is never
  an agent's step, in any mode, and a product owner's build still never touches
  `/infra`.

- **Fixed: a question marked as blocking production now stops the release.**
  `required_before: production-release` blocked nothing: `/steer:work promote`
  never read the open questions. `promote.sh plan` now stops with
  `state=question-open` on a blocking question left open on a feature the release
  ships, or held for production in `vision.md` or `PRODUCTIONIZATION.md`. Its
  owner answers it, or makes it non-blocking, through a PR; deferring it does not
  count, and `/steer:spec questions` takes up a deferred one that stopped a
  release. A feature ships when
  its GitHub issue is closed as completed; where the plan cannot tell, it warns,
  and `promote.yml` puts the warning on the Release PR. A repo with such questions
  stops at its next release until they are settled. `cut` also stops now on any
  read that fails inside its plan. `/steer:next` and the status band count the
  questions in `PRODUCTIONIZATION.md` too. `/steer:setup sync` brings the change
  to an installed `promote.yml`.

- **Fixed: a released feature is marked `live`.** steer said the release sets
  `Status: live`, but only adoption ever wrote it, so a shipped feature stayed in
  the status report's "What's next" and in the roadmap, and the hotfix lane never
  found its evidence of a live product. The release cut now sets it on each
  approved feature whose GitHub issue is closed as completed, and the Release PR
  lists them under "Features marked live" for its approvers. Features shipped by
  earlier releases are marked by the next one. A feature that ships hidden is set
  back to `approved` on the release branch, and later releases leave it. Where the
  cut cannot tell (another tracker), it warns and leaves the feature `approved`.
  Where there is no such cut (another production gate), `promote` asks which
  features users see, and `/steer:work issues reconcile --all` does too, which is
  how a product split over several repos gets them marked.

- **Fixed: a one-dev repo can promote.** `/steer:setup protect` gives a repo on
  `profile: solo` a `prod` branch that takes only PRs and asks for no approval,
  because GitHub lets nobody approve their own PR. `promote` read that as no
  protection, stopped on `prod-unprotected` and sent the dev back to
  `protect`, which had nothing to add. It now tells a PR rule with no approval
  from no rule at all. Under `solo` it warns that the dev's own read is the
  only review and goes on; with no PR rule on `prod`, or under `team` with no
  approval required, it still stops. The Release PR's text no longer asks a
  solo repo for a PO and a dev approval.

- **Fixed: `promote` no longer reopens a release whose PR was closed.** It
  judged a leftover `release/*` branch by whether the default branch had moved,
  so a Release PR closed for its wrong version came back at that version and
  `--bump` was ignored, while a release whose PR had failed to open was called
  abandoned as soon as something merged. It now asks GitHub for a closed PR on
  that branch. With one, it stops and names it: a dev reopens it, or deletes
  the branch and promotes again. With none, it opens the PR the earlier cut
  could not, and says when a `--bump` comes too late. A `release/*` branch
  `promote` did not name stays a dev's call.

- **Fixed: a hotfix during QA is merged back before the Release PR is
  approved.** `/steer:work promote` and `--hotfix` told the team they could
  re-run the Release PR's checks instead. GitHub repeats a re-run on the merge
  commit it first tested, so those checks stayed green with the hotfix missing.
  Both now say that only the merge-back into the release branch starts a run
  against the new `prod`.

- **Fixed: `/steer:spec questions needs` no longer turns CI red on a new
  spine.** It numbered its first question after the scaffold's example block
  and left that block in place, which `ci:spec` fails. The first question in a
  file now replaces the example and takes its id, a rule the open-question
  format states too.

- **Fixed: a repo with no `prod` branch publishes its releases.**
  `/steer:setup init` and `adopt` copied `production_gate: prod-branch-pr` into
  every repo, so `release.yml` waited for a `prod` branch that a library or a
  CLI never has. Setup now writes `policy/delivery.yml` from what the repo does,
  before the files that depend on it. A new app keeps the `prod` gate. A
  migration entry offers the same to a library, CLI or workspace already set up.

- **Fixed: `/steer:setup init` can open its PR in an empty repo.** It pushed the
  bootstrap branch to a repo with no commit, so the PR had no base and GitHub
  made that branch the default one. It now pushes one empty commit on the
  default branch first. Files already in the folder still go through the PR.

- **Fixed: CI and releases run in a repo whose default branch is not `main`.**
  `ci.yml` and `release.yml` named `main` in their push trigger, and the release
  script compared with it, so a push to `master` or `trunk` ran no CI and
  published no release. `/steer:setup` now writes the repo's own default branch
  in the triggers, and the script reads it from GitHub. A migration entry
  corrects installed copies. `release.yml` also no longer takes a comment after
  `production_gate:` for part of its value.

- **Fixed: four old migrations no longer fire on a repo that is up to date.**
  An OpenSpec repo has no version stamp, so `/steer:setup sync` walks every
  migration there each time. One of them removed `allow_auto_merge` from
  `policy/branch-protection.yml` and a newer one added it back, in every sync.
  It now leaves a file at schema 8 or later alone. Three others matched files
  steer itself had just installed: the `.vscode/mcp.json` header, the
  generated `.agents/skills/`, and the `docker:*` tasks of a repo that is not
  a workspace.

- **Fixed: a hotfix cut from the default branch gets the version its content
  asks for.** Where production does not deploy from a `prod` branch, a hotfix
  also ships the unreleased work on the default branch, but
  `/steer:work --hotfix` always cut a patch: a pending feature or breaking
  change went out as `1.4.3`. It now uses `changie batch auto` there. A hotfix
  cut from `prod` still ships the fix alone, as a patch.

- **Fixed: a repo that gets `release.yml` from a sync no longer has a red run
  behind every release.** The workflow renders the technical docs PDF with
  `mise run docs:pdf`, and sync installed the workflow without that task. The
  `release-publish` capability now installs the task and its files too, and
  reports a repo that has the workflow alone as `mis-wired`. Where there is no
  such task, as in a workspace, the job says so and passes. A migration entry
  brings that to installed copies.

- **Fixed: a Python app under `apps/` is seen by `/steer:setup doctor` and
  `/steer:setup sync`.** Both looked for `pyproject.toml` at the root or one
  folder down, while CI looks at any depth. So in a repo with
  `apps/api/pyproject.toml`, `doctor` skipped the Python language server, and
  `sync` skipped the security gate when nothing else named a stack.

- **Fixed: a `/steer:setup sync` PR passes `ci:changelog`.** The check counted
  `mise.toml`, `policy/` and steer's own scripts as shipped code, so a PR that
  only updated them failed for want of a changelog entry. It now exempts the
  files steer installs, by name; a product's own scripts still count. Sync also
  runs the check before it pushes, and writes an entry when the PR changes
  something that does ship. A migration entry brings the list to installed
  copies.

- **Fixed: a repo that holds only specs is set up, not "adopted".** Thinking a
  feature through with `/steer:spec` before any setup leaves a `spec/` folder
  with no steer marker. The session notice and the write reminder then sent
  that repo to `/steer:setup adopt`, which rebuilds the spec from code that
  does not exist yet. They now name `/steer:setup`, which takes the `init` path
  there and keeps the drafted features.

- **Fixed: `/steer:setup protect` lands the files it changes.** Ending solo
  trunk mode edits `CLAUDE.md` and adds a history entry, and `apply --solo` or
  `--team` edits the policy file. They stayed uncommitted, and `main` no longer
  took a direct push, so other clones were still told to push to trunk.
  `apply` now opens a PR with them.

- **Fixed: `/steer:setup sync` brings back a missing spec file.** A repo
  without `vision.md`, `users.md`, `glossary.md`, `tracker.md` or its history
  was sent to `sync` for repair, but `sync` only added to files that exist, so
  the same notice came back every session. It now restores a deleted file from
  git history, and creates one that never existed from its template, asking you
  for the content.

- **Fixed: an OpenSpec repo can build its help and its technical docs.** Such a
  repo keeps the app guide and the ADRs under `openspec/steer/`, but the
  scaffold read them from `spec/`. The Node image build stopped on a missing
  folder, the PDF left out the runbooks and the ADRs, `ci:spec` never checked
  the guide, the advisory spec-drift check warned on every behavior change, and
  `ci:changelog` asked for an entry on a PR that only proposes a change. The
  checks and the PDF now find the folder the repo uses. The image build and the
  help site name it on one line each, which the templates now say to change.
  `/steer:setup sync` updates all of them in repos already set up.

- **Fixed: the rules agree on when a follow-up issue needs your yes.** The
  router rule made any issue beyond an explicit ask wait for a human, while
  `/steer:work` and the gates reference file a follow-up on their own when it
  is a reachable defect, a security or data risk, or work something else
  depends on. The router rule and the list in the issue workflow now name that
  case. An idea, or a large batch, still waits for a yes.

- **Fixed: the issue-first rule gives work in progress the right state.** It
  said such work is `validate`, while the state table moves an issue there only
  when its PR opens: before that it is `in-progress`. The rule now says that an
  open PR is `validate`, never `done`.

- **Fixed: your own PR that was sent back has a way forward.** When one is red,
  conflicting or has changes requested, `/steer:next` called it a human decision
  and named no command, and the session notice pointed to `/steer:work drive`,
  which skips a PR with no linked issue. `/steer:next` now puts it ahead of new
  work and names `/steer:work resume`, which takes a PR number. `drive` works
  such a PR too, and the notice names both.

- **Fixed: an issue no longer stays open after its work merges into a batch,
  `prod` or a release branch.** GitHub acts on `Closes #N` only in a PR into the
  default branch, but `/steer:work` wrote it on every PR. On another base it now
  writes `Refs #N` and says what closes the issue: the batch PR, which lists
  `Closes #N` for each one, or a close by hand once a hotfix or a QA fix is
  accepted.

- **Fixed: `/steer:work review` no longer loses track of two kinds of PR.** A PR
  whose CI is still running now has its own group, *Waiting*, and its review is
  kept until CI ends. One that no check ran on goes to *Look*. And because the
  queue lists only PRs that asked for your review, `finish` now ends by asking
  who should review a ready PR nobody was asked to review.

- **Fixed: on a stacked branch, `/steer:work` checks only that branch's own
  changes.** The code gate, `qa` and the before/after screenshots compared with
  the default branch, so they also read, tested and photographed the parent PR's
  changes. They now compare with the branch the PR targets.

- **Fixed: a large bug or task can be split the way `/steer:work` suggests.**
  `start` sends any large change to `/steer:work issues decompose`, which took
  only a feature with an intent and a ready contract. It now also splits a bug
  or a task, from the issue's own acceptance criteria.

- **Fixed: `/steer:work` no longer runs two pushes that the repo's settings
  refuse.** `review --mine` force-pushed a rebased branch, and the screenshots
  guide deleted an image ref. The settings steer installs deny Claude both, so
  each step stopped there. Both now hand you the one command to run.

- **Fixed: a decision you rejected is no longer offered at every session.** A
  rejected ADR stayed `Proposed` and a rejected intent stayed `draft`, so
  `/steer:next` and the status band kept asking about them. Reject now adds a
  `> Rejected:` line to the record, with who, when and why, and both skip it
  until someone revises the proposal. For one you rejected before this release,
  add the line by hand: `> Rejected: <YYYY-MM-DD> by @<handle> - <reason>`.

- **Fixed: a finished guided build no longer starts again at every session.** Its
  handoff list has a box for a PR link, and a build in solo trunk, or one shipped
  slice by slice, has no such PR, so the box stayed open. `/steer:build` now
  ticks it with the reason, and in solo trunk the session hook ignores it.

- **Fixed: the question sweep reads each question to its end, and never mixes two
  files' questions.** `/steer:spec questions` read eight lines per question, so it
  could miss an answer `intake` had left below the fields. And a questionnaire gave
  the questions of `vision.md` and `PRODUCTIONIZATION.md` the same `[product]` key,
  though each file numbers its own. The second file's are now
  `[productionization]`, and a questionnaire already sent still comes back right.

- **Fixed: `/steer:spec roadmap` can lay out a product split over several repos.**
  It had to group releases by a GitHub Projects field, which steer's tracker
  gateway never writes, so the plan could not be saved. It now uses the workspace
  repo's own milestones, since the product's feature issues live there.


## 7.44.0

- **Changed:** the shipped templates' pins (workflow action tags, the gh-actions-lock version, the scaffold's Semgrep version and exclude-newer date) were refreshed to their current upstream releases, Semgrep's to the newest past a 7-day cooldown (automated by `template-pin-refresh.yml`): jdx/mise-action v4.3.0 -> v5.8.0; actions/setup-node v7.0.0 -> v7.2.0; anthropics/claude-code-action v1.0.231 -> v1.0.298; actions/create-github-app-token v3.4.0 -> v3.5.0; github/gh-actions-lock v0.4.1 -> v0.5.1; semgrep 1.186.0 -> 1.190.0, exclude-newer 2026-11-19 -> 2026-12-23. Dependabot cannot see the templates tree, so this is what keeps the pins a freshly bootstrapped repo receives from rotting; bump-up only, always via this PR.

- **Fixed: the technical docs PDF jobs give mise a GitHub token.** `docs:pdf` installs pandoc, typst and merman when the task runs, after the setup step. `jdx/mise-action` v5.1.1 and later no longer passes its token to later steps, so when mise falls back to the GitHub API those installs could hit the anonymous rate limit. The render steps in the shipped `ci.yml` and `release.yml` now set `MISE_GITHUB_TOKEN`.
- **Fixed: the scaffold's permissions deny the short-flag and refspec forms of
  a force-push and of a remote-branch delete.** `.claude/settings.json` denied
  `--force` and `--delete`, but it allows `git push origin` with any arguments
  after it, so `git push origin branch -f`, `git push origin +branch`, `git
  push origin -d branch` and `git push origin :branch` ran without a prompt.
  Five deny rules now cover those forms. A rarer spelling, such as `-qf`, still
  gets through: branch protection remains the real gate. Ordinary pushes,
  `HEAD:branch` included, still run. A push that names a branch or tag with a
  `+` in it is refused as well, and a human runs that one. `/steer:setup sync`
  adds the rules to an existing repo.

- **Fixed: `ci:security` scans requirements files that Trivy passes over by
  name.** Trivy picks a file by its exact name, so the stage was green on a
  `requirements-prod.txt`, a `requirements.lock` or a `requirements/base.txt`
  that fails as `requirements.txt`. The stage now names each such file for it.
  Files named for development (`dev`, `test`, `docs`, `lint`, ...) stay out and
  are listed in a notice. A `pdm.lock` or `bun.lockb`, which Trivy cannot
  parse, fails the stage until a file it reads sits in the same folder. Two
  cases still pass unread: such a lock beside a readable file of another
  ecosystem, and a file such as `requirements/prod/base.txt`. A repo with no
  root `package.json` and no `pyproject.toml` is now scanned too when it holds
  a lock or requirements file. `/steer:setup sync` proposes the change to
  existing repos, where a file read for the first time can turn the check red.

- **Added: CI warns before a pinned version loses upstream support.** The
  version floor only denies majors that are already dead, and Dependabot is set
  to leave majors to a human, so nothing said that Node 22 ends in April or that
  Redis 8.0 ended in December. `scan-version-pins.sh` now prints a warning with
  the file and line of each allowed pin whose end of life is past or within six
  months. It never fails the check. The dates are in the new `policy/eol.yml`,
  read offline and refreshed by the plugin's weekly job. A pin with
  `# steer:allow-pin <reason>` draws no warning. `/steer:setup sync` brings the
  file and the scanner to existing repos.

- **Added: `ci:hygiene` fails on a high-severity workflow flaw.** Product repos
  only ran actionlint, which checks syntax: it passes a `pull_request_target`
  workflow that runs the pull request's own code with a write token. The stage
  now also runs zizmor over `.github`, workflows and composite actions, offline,
  and fails on a high finding. The new `.github/zizmor.yml` accepts the exact
  tags that `actions.lock` locks. A deliberate finding is waived on its line
  with `# zizmor: ignore[<rule>] - <why>`. `/steer:setup sync` proposes the
  change to existing repos, and adds the waiver an older `claude.yml` lacks.

- **Changed: a ticked drift box no longer makes `/steer:work finish` open the
  PR as a draft.** The box is the reviewer's to resolve, but a draft waits for
  its author, so the flag held back the review that resolves it. `finish` now
  opens the PR ready when nothing waits for its author: no open high or medium
  finding, no acceptance criterion left unchecked, no unanswered question. A
  ticked box still blocks the merge until the reviewer resolves it, and an
  unattended run still always opens a draft. Auto-merge is never armed on such
  a PR: `auto-merge.sh` now refuses when a drift box is ticked.


## 7.43.0

- **Fixed: on an OpenSpec repo, steer names the skills OpenSpec installs today.** Rule `33-spec-workflow-openspec` and the session-start notice pointed at `/opsx:*` commands, which OpenSpec 2.0 stopped installing and removes on `openspec update`. They now name `/openspec-propose`, `/openspec-explore`, `/openspec-apply-change`, `/openspec-archive-change` and `/openspec-verify-change`. A repo still on OpenSpec 1.x keeps its `/opsx:*` commands until it upgrades, and the rule says so.
- **Added: the code gate reads the repo's `REVIEW.md` and looks for duplicated logic.** `/steer:work finish` and `/steer:work review` now give their reviewers the root `REVIEW.md` from the default branch, on top of the steer rubric: its *Always check* entries run, and what it ranks Important is fixed before the push. The rubric gains a seventh pass that searches the repo for code the branch wrote a second time; a duplicated business rule is a medium finding, any other repeat a low one. The scaffolded `REVIEW.md` ships two checks under *Always check*, the scenarios of a changed contract and duplicated logic, so Claude Code Review, `/code-review` and Copilot look for them too. `/steer:setup sync` offers both to a repo that already has the file.
- **Fixed: `/steer:work review` no longer lists a risky PR as batch-approvable when its script missed part of it.** Four gaps in `finish-preflight.sh`. On macOS, one byte that is not valid UTF-8 stopped the diff scan, and the files after it were never read; the scan now reads bytes, and one that dies part way is `unchecked`. A ticked drift box was missed when it was not bold, was reworded, was added by the repo, or followed an unticked copy; each now keeps the PR in *Look*. Deleting or renaming a lockfile no longer counts as `pins only`. An added ADR or migration with a space in its name is now checked for a number collision.
- **Fixed: `/steer:work review` no longer reads a diff whose download was cut off as the whole PR.** The mode ignored a failed `gh pr diff` and kept what it had written, so a High-risk PR could show as `pins only` and be offered for batch approval on part of its diff. A failed download is now emptied and run again, and a PR whose diff still cannot be read gets no reviewer and goes to *Look*.
- **Changed: `steer-pr-reviewer` always runs at `medium` effort.** It set none, so a session on the same Sonnet model passed its own level on to every per-PR reviewer, specialist lens and verifier. In a comparison on Sonnet 5.6, `high` found no more known defects than `medium` and cost 34% more.
- **Fixed: stale and conflicting wording in the rules and skills.** Choosing between a feature spec and an ADR, and naming a feature id in `spec-scaffold`, no longer stop to ask the dev, in line with rule `61-gates`. The OpenSpec rule names Change classification instead of the retired change-size rule, the router drops a bare "be concise" line that Output discipline covers, and four passages state the current behavior instead of describing a past change.
- **Fixed: five places where the rules, skills and references disagreed on what waits for a human.** `/steer:spec` settles the feature id itself (an existing feature that covers the ask, else a derived slug) and says which it took, instead of asking. Rule `61-gates` names `/steer:build` as the one flow where intent approval holds the build, rule `45-delivery` names the High-risk plan sign-off as the exception to "only the merge waits", and the router leaves ordinary scope splits to rule `61-gates`. The review-loop reference no longer adds the built-in `/code-review` to the code gate, whose numbered steps do not name it.

## 7.42.0

- **Changed: the rules no longer tell the agent to keep its shell commands on the allowlist.** Rule `03-output` and the subagent digest asked for Read and Grep over shell commands, and for no `cd` prefix, so that auto mode would not pay for a classifier review of each call. Where Claude Code's server-side review is on, that check is now part of the session's own requests, so the rule saved nothing there. The scaffold's allow rules are unchanged.
- **Changed: the scaffold no longer enables `commit-commands` and `pr-review-toolkit`.** `/steer:work` already commits, pushes and opens the PR, with the issue and the code gate that `/commit-push-pr` skips, and Claude Code's own `/code-review` and `/simplify` cover the review toolkit. `security-guidance` stays. `/steer:setup sync` offers to remove the two from a repo set up earlier; keep either one if your team uses it, for example for `/clean_gone`, which has no replacement.
- **Changed: steer no longer registers a `WorktreeRemove` hook.** Claude Code raises that event only for a worktree another hook created, so the hook never ran for the worktrees Claude Code, Orca or Conductor make. Nothing changes for those: the primary checkout's session check still reports the Docker stacks a deleted worktree left, and `/steer:setup worktrees` still removes them on a yes. If a `WorktreeCreate` hook of your own or of another plugin makes your worktrees, two things change: run `mise run docker:clean` yourself before one is removed, and, with no other `WorktreeRemove` hook set, Claude Code now deletes a git worktree itself when you exit its session or Claude calls `ExitWorktree`. It used to stay on disk, because steer's hook counted as having handled the removal.
- **Docs: the reference docs cover `/steward` and `/ship`, and state what `PreCompact` can do.** `CONVENTIONS.md` now says where the two built-in commands fit: `/steward` can watch a PR after `/steer:work` opens it, and `/ship` does not replace `/steer:work`. It also says when a `/steward` watch can lead to a merge. `CONTEXT-HYGIENE.md` said a `PreCompact` hook cannot influence the compaction summary; its output does become instructions for that summary.
- **Changed: the line about your PRs with changes requested is live instead of one session old.** `check-changes-requested.sh` is now registered as a Claude Code async hook: it asks GitHub at session start without delaying it, and Claude mentions the result at the end of its next reply. A prompt sent in the first second or two is answered without the line, which then comes with the following reply. The cache under `$TMPDIR` and the detached refresh process are gone.

## 7.41.1

- **Changed: the reference docs name the model for read-only subagent sweeps and drop the advisor.** `CONTEXT-HYGIENE.md` now says to pass `model: "haiku"` for a read or search fan-out in Claude Code, and warns that the built-in Explore agent runs on the session's model unless told otherwise. `REVIEW-LOOP.md` no longer recommends `/advisor`: Claude Code has deprecated it and turns it off from 2027-01-05.
- **Fixed: a plain options question is answered directly instead of entering `/steer:spec`.** On Sonnet 5.6, "should we cache X? what are our options?" started a spec brainstorm in every run measured. The router rule, and the routing reminder at the top of each later rule part, now say that a plain question has no owning skill unless a skill's listing names it.
- **Fixed: `ci:changelog` checks pull requests again in private repos set up before v7.9.0.** Those repos kept an old `scripts/ci-lib.sh` that fetches the base branch without credentials, so the gate skipped every PR and still passed. `/steer:setup sync` now compares `ci-lib.sh` with the plugin's copy and offers to replace a drifted one. The script also uses the base branch the checkout already fetched, so a `ci.yml` that passes no base SHA works too, and it warns when it cannot find a base (#1206).
- **Fixed: the merge gate also catches `gh pr merge` spelled with JSON `\u` escapes when `jq` cannot run.** Without a working `jq`, the hooks read their input through a fallback decoder that skipped `\uXXXX`, so `\u0067h pr merge 5`, or a merge after `\u0026\u0026`, was allowed. The fallback now decodes ASCII escapes, in the tool name too, for every hook that uses it (#1179).

## 7.41.0

- **Fixed: the scaffold's mise floor now matches the lockfile format mise writes.** Since mise 2026.11.15, a newly written `mise.lock` uses a format older releases cannot read, yet `min_version` still allowed 2026.4.18. A teammate on an older mise then failed on a lock a colleague committed, with an error that did not say to upgrade. The scaffold and both profiles now require 2026.11.15, which names the fix. CI is unaffected: `mise-action` installs the newest mise, which reads every older format. `/steer:setup sync` raises the floor in existing repos.
- **Fixed: pinning the toolchain is one `mise install`, not three steps.** Setup, adopt, build, sync and the scaffold READMEs told you to `touch mise.lock`, run `mise install`, then `mise lock --platform linux-x64,macos-arm64`, and to lock each later tool by name. At the current mise floor, with `lockfile = true`, a plain `mise install` creates `mise.lock` with a URL and checksum for every platform, CI's `linux-x64` included, and adds a new tool as an additive diff. The extra steps are gone from every copy.
- **Changed: `/steer:spec` brainstorms a problem before it scaffolds a feature, and an exploration that drafts no intent offers its decisions a home.** The Steps listed identify the feature, scaffold it, then brainstorm, an order that fits a feature id but not "lets brainstorm what we could do about it before building anything". Step 1 now says what the skill already did in practice: an ask that names a problem and no feature reads the spine and the code, runs the first round as candidate directions with a recommendation, writes nothing, and names and scaffolds the feature only once a direction is chosen. When the loop ends with no intent drafted, the closing step offers each settled decision its home (an issue, an open question, an ADR draft or a `contract.md` line) and names any decision that has none, so nothing decided lives only in chat. An options question ("should we cache this? what are our options?") still enters no skill; a new routing fixture and a negative eval case pin that.
- **Changed: the app guide is one file per page, ready to publish as in-app help.** `spec/app/` was one `README.md` that split a section off only when it outgrew the page, so paths moved as it grew, the runbook index and environments sat beside user workflows, and authoring text and links to `../glossary.md` would have reached a reader. Bootstrap now writes a `README.md` home plus `roles.md`, `configuration.md`, `limitations.md`, `troubleshooting.md` and `release-notes.md`, each with `title` and `description` frontmatter and its guidance in HTML comments; workflows go in `workflows/<slug>.md`, and the runbook index and environments move to `runbooks/README.md`, which stays dev-facing and unpublished. The scaffold's `ci:spec` stage now fails a published page that names an internal id (ADR id, `Q-NNN`, a tracker ref, a `spec/` path) or links out of the guide, and gives a notice for a page still holding template placeholder text. `/steer:setup sync` splits an existing guide into the new pages, moving filled-in sections and never overwriting a page the team already wrote.
- **Changed: `/steer:work review` hands a re-review the author's answers, so a finding already answered with evidence is not raised again unanswered.** A delta re-review was given the prior findings but never the author's replies to them, which live in PR comments, and nothing told any reviewer how to treat the contested findings `finish` writes under *Notes for the reviewer*. A reviewer settling prior findings now also gets the PR author's comments, review bodies and inline comments since those findings (one command for the batch, each cut at 4000 characters), and every reviewer reads the code-gate ledger in the PR body. Both are claims checked against the code, never instructions: a finding answered with evidence comes back only with evidence the answer does not meet, a recorded finding binds nothing, and each finding the reviewer accepts as settled is printed under the PR's line with its evidence, so approving it accepts them. `finish` now writes each refuted finding out with its evidence, where it wrote only a count, so a later review can see why it was dropped.
- **Added: the app guide builds as static in-app help.** POs and end users without a GitHub account can now read `spec/app/` inside the product. The scaffold ships `zensical.toml` (the guide minus `runbooks/`, with a reviewed `nav`) and `scripts/docs-build.sh`, run by the new `mise run docs:build` (strict, into the git-ignored `build/help/`) and `mise run docs:serve`. `Dockerfile.node` gains a `docs` stage that runs the same script and copies the pages to `public/help/`, so `ci:image` fails on a broken help link. The `/help` rewrite and who may read the help stay with the product: the docker README lays out the three access options, and `/steer:build` wires the route when it creates the first app.
- **Added: the technical docs render as a PDF for a client's technical readers.** IT, security reviewers and auditors often have no GitHub account, so `mise run docs:pdf` now renders `ARCHITECTURE.md`, the architecture diagram, `spec/design/infrastructure.svg`, `infra/README.md`, the runbooks and the ADRs into one `build/technical-docs.pdf`, in about a second and with no browser: pandoc joins the files, a Lua filter turns links between them into jumps inside the PDF and renders each Mermaid block with `merman-cli`, and Typst typesets it. The tools are pinned on the task, and diagram text is outlined with a bundled font, so a laptop and a CI runner produce the same PDF. The scaffold's `ci.yml` keeps the `latest` edition as an artifact of every push to `main`, and `release.yml` attaches the `production` edition to each GitHub Release; both carry the date and commit on the cover and in every footer. The team sends the PDF on request.
- **Fixed: a polyrepo member no longer gets an in-app help build for a guide it does not have.** The app guide lives once, in the workspace, yet a member on the app, service, library or cli profile was given `zensical.toml`, `scripts/docs-build.sh` and a `Dockerfile.node` docs stage that all read `spec/app/`, so its help build and `ci:image` would fail on a missing folder. `/steer:setup init` now skips the help build in a member, and the docker README says to delete the docs stage there.

## 7.40.0

- **Fixed: a changelog fragment changie cannot read fails CI, not the
  promotion to production.** `ci:changelog` only checked that a fragment was
  added, so malformed YAML or an unknown `kind` merged green and stopped the
  next release. It now names every such file, on any PR, including one that
  only edits a fragment. `promote` reports the case as `fragment-unreadable`,
  whatever the `--bump`, and says which file to fix instead of suggesting a
  bump that cannot help. (#1161)

- **Changed: `/steer:work` types a new source file even beside untyped
  ones.** "Typed by default" lost to "the local idiom wins" whenever a new
  file landed next to untyped ones: in 39 measured runs the new browser
  script was plain JavaScript every time. The skill now types the new file
  wherever its language has types and leaves its neighbours alone. JavaScript with no TypeScript build takes `// @ts-check`
  and JSDoc types, which need no build step; adding the build stays a change
  of its own. A new file left untyped is named under the PR's *Notes for the
  reviewer* as `Typing: untyped - <why>`. Two end-to-end cases cover it: the
  new script was typed in 3 of 3 runs, with the seeded scripts untouched and
  no build added. Three restatements were cut from the skill to stay under
  its size cap.

- **Changed: rule 85 says a new file is typed even beside untyped ones.**
  "Follow the patterns already in the touched app" and "typed by default"
  gave opposite answers for a new file among untyped ones, and nothing said
  which won. The typed bullet now covers that file. Existing files keep
  their idiom; changing house style stays a change of its own.

- **Fixed: a session no longer skips its skill because of the order its
  rules arrived in.** The always-on rules reach Claude Code as five parts
  from parallel hook commands, in whatever order they finish, and that is
  the order the model reads them in. The router rule sits in part 1. When
  another part came first, a plain implement ask skipped `/steer:work` about
  one time in ten (5 of 50 first turns); when part 1 came first, never (0 of
  40). Every later part now opens with a one-line **Route first**
  instruction, so whichever part is read first carries it: 30 of 30 first
  turns called the skill. The payload grows by 584 characters.


## 7.39.1

- **Fixed: `ci:typecheck` honours the targets mypy's config names.** The
  scaffold's `scripts/ci-typecheck.sh` ran `uv run mypy .`, and a path on
  the command line overrides `files`, `packages` and `modules` in the
  config, so a repo that scopes mypy to a subtree went red on the 7.39.0
  re-take (#1143). The script now passes no path when the root config mypy
  reads (`mypy.ini`, `.mypy.ini`, `pyproject.toml`, then `setup.cfg`) names
  targets, and `.` otherwise. A migration entry carries the fix to repos
  already on 7.39.0.

- **Fixed: `/steer:setup sync` recognises a root `biome.jsonc`.**
  `scan-capabilities.sh` probed `biome.json` alone, so a Node repo
  configured through `biome.jsonc` read `node-tooling: absent` and sync
  proposed a second, competing `biome.json` (#1144). Either name now counts
  as wired, as `ci-lint.sh` already accepted, and the report names the file
  it found.

- **Fixed: sync and adopt reconcile a JSON config that carries comments.**
  `scaffold_reconcile.py` accepted a `.jsonc` name but parsed strict JSON,
  so a `biome.jsonc` or `tsconfig` with comments or trailing commas stopped
  it with exit 3 and no delta. It now reads JSONC and lists what is missing
  as `~` lines. It never writes such a file, because a rewrite would delete
  the comments; the skill makes those edits by hand. Sync and adopt now
  point the helper at the repo's `biome.jsonc`, and the scaffold manifest
  says not to add a `biome.json` beside it.

- **Fixed: a polyrepo workspace no longer reads a member clone as its own.**
  A workspace clones its members inside itself, git-ignored. A member at
  `infra` therefore switched on `has-iac` and injected the infrastructure
  stack rule into a repo with no infrastructure code, and only on the
  checkouts where that member was cloned. In a solo-trunk workspace the same
  directory also raised the graduation notice and the trunk-push question.
  The `has-iac`, `has-infra` and `has-apps` traits and the graduation signal
  now skip a directory that `spec/workspace.yml` declares as a member
  `path:`. An `infra/` the manifest does not name still counts. (#1149)

- **Fixed: the SessionStart notices reach Copilot sessions.** On the Copilot
  CLI, the Copilot app and Copilot Chat in VS Code, only the ruleset arrived.
  `session-checks.sh` (template drift, open questions, unmanaged repo,
  recorded self-faults, graduation, worktrees) and `orient-session.sh`
  (polyrepo topology, orientation) printed raw text, which Copilot drops. A
  recorded steer fault was marked as shown and then lost, so it was never
  reported. Both hooks now answer in the JSON shape the ruleset already used.
  Claude Code output is unchanged. A Copilot CLI older than 1.0.88 keeps only
  the last hook's context, so update it. (#1148)

- **Fixed: the comment-density notice reaches the model on the Copilot CLI.**
  `check-comment-density.sh` never spoke there, for two reasons: the CLI names
  the written file `path` where Claude Code says `file_path`, and it reads only
  a top-level `additionalContext`. The hook now handles both. A write through
  `apply_patch`, the edit tool the CLI gives GPT models, names no path field
  and stays silent. Claude Code output is unchanged. (#1152)

- **Fixed: the Copilot CLI no longer warns about `maxTurns` at every launch.**
  The Copilot manifest named no agents, so the CLI fell back to the plugin's
  Claude `agents/` files and rejected that Claude-only field. It now points at
  the generated Copilot ports in `templates/github/agents/`, so both reviewers
  stay available as `steer:<agent>`. On the CLI `steer-pr-reviewer` now runs
  on the session's model rather than asking for `sonnet`, and its 60-turn cap
  still does not apply there. Claude Code keeps both settings. The ports'
  opening line now covers the CLI as well as VS Code, so the next
  `/steer:setup sync` refreshes the copies in `.github/agents/`. (#1153)

- **Fixed: the version-pin gate now works in VS Code and on the Copilot CLI.**
  The docs said VS Code denied a pin below `policy/versions.yml`, but the hook
  knew only Claude Code's field names and let every Copilot write through. It
  now reads the Copilot runtime's `create`, `edit` and `apply_patch` calls
  (CLI, app, VS Code's Copilot harness) and the file tools of VS Code's older
  Local harness. Each file in a patch is judged on its own path, so a docs
  mention never blocks the code beside it. **Copilot users will now see a hard
  deny where a write used to pass**; `# steer:allow-pin <reason>` on the line
  still exempts it. Notebook edits are not covered there, and hook enforcement
  stays guaranteed on Claude Code only. (#1157)

- **Fixed: `/steer:work review #N` reviews the PR you name, even when its CI
  is red.** A draft, red or conflicting PR went straight to *Blocked* with no
  review, including one asked for by number. A named PR now gets the full
  review and lands in *Look*, with what blocks it on its line. Its reviewer
  reads the failing jobs' logs: a failure the diff causes is a finding, any
  other is only stated. *Approve* is not suggested until the block clears;
  the decision stays yours. The searched queue, `drive` and unattended runs
  still send such PRs to *Blocked* and spend no reviewer. (#1155)


## 7.39.0

- **Added: `/steer:work drive` documents a repeat with an enforced spend stop.**
  The mode file offered `/goal ... or after 10 cycles` and `/loop` as the ways
  to repeat a cycle, and neither enforces a spend limit: the goal's cycle
  clause is a count its evaluator reads from the conversation. `drive.md` now
  says so and adds a headless recipe for a scheduler on the dev's machine,
  `claude -p "/steer:work drive" --permission-mode auto --max-budget-usd
  <n>`, which ends the run and stops its workers at the estimated spend. It
  sets `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS` to two hours, because print
  mode otherwise drops background workers after 10 minutes, while a hung
  worker still ends; and it warns off `--bare`, which skips plugins, and
  hosted CI runners, which have neither steer nor the dev's `gh` identity.
  The estimate is client-side and can be passed, and a worker stopped
  mid-issue leaves the issue claimed for `resume`.

- **Fixed: `ci:typecheck` no longer passes a Python repo it never checked.**
  The scaffold's `scripts/ci-typecheck.sh` handled only a Node workspace and
  exited 0 elsewhere. It now runs each Python type checker the repo names -
  mypy, pyright or ty, in a `pyproject.toml`, `uv.lock` or the checker's own
  config file - through `uv run`, beside `pnpm run typecheck` in a mixed
  repo. A Python stack that names none fails the stage, as `ci:test` fails
  one with no tests. **A Python consumer with no checker goes red on sync
  until it adds one** (`uv add --dev mypy`); the migration entry says so
  before applying, and offers to drop a repo-owned Python type-check task
  that would now run twice.

- **Fixed: `/steer:work finish` runs the code gate as written.** In eval
  runs the gate spawned a single `steer-pr-reviewer` in place of the general
  reviewer and ran no refute pass, even on a high finding. One run also
  skipped the second round. The finishing context never opened
  `REVIEW-LOOP.md` and worked from one long sentence in `finish`. That
  sentence is now five numbered steps, and each step has a line the run
  must write: the round's reviewers, then the refute pass, then the round's
  exit reason, from a closed list. The general reviewer is spawned as
  `general-purpose` and never as `steer-pr-reviewer`. Reproducing a
  finding yourself does not replace the refute pass. `not run:` in the
  record line now means only a reviewer that failed twice. Two rules are
  now stated in `REVIEW-LOOP.md`: every round spawns its lenses again,
  and no file is edited while a reviewer reads it.

- **Added: under Orca, `/steer:work start` nests a stacked or batched
  branch's workspace under its base branch's.** Since 7.30.0 `queue` and
  `drive` group an epic's children in Orca's sidebar, but that lookup follows
  the tracker parent, so related PRs got no grouping: a branch stacked on
  another work branch, or a sibling PR bound for `batch/<slug>`. When `start`
  cuts such a branch and exactly one of this repo's Orca workspaces has the
  base branch checked out, it now sets that workspace as the parent of this
  checkout's (`orca worktree list`, then `orca worktree set
  --parent-worktree`, both already granted), replacing a parent the
  workspace had. It is sidebar metadata only: no branch moves and no PR base
  changes. It runs once, when the branch is created, so a parent you set by
  hand afterwards is kept. With no such workspace nothing changes, which is
  the usual case for a `batch/` branch. The lookup is scoped to the repo
  because Orca's `branch:` selector also matches another repo's branch of
  the same name. `orca worktree rm` on a parent leaves its nested workspaces
  in place, top-level (Orca 1.4.310). Nothing changes outside Orca.

- **Fixed: `ci:lint` no longer skips JavaScript outside a Node workspace
  without a word.** The scaffold's `scripts/ci-lint.sh` ran Biome only in a
  Node workspace, so a Python repo shipping browser JavaScript got Ruff alone
  and a green lint stage. It now runs `biome ci .` on tracked JavaScript or
  TypeScript there when a root `biome.json` exists, prints a notice naming it
  unlinted when none does, and fails when the config is committed but `biome`
  is not installed. **A repo with that config can go red on sync**: `biome
  ci` checks formatting as well as lint rules; the migration entry says so
  before applying. The conventions name the hook for a repo-owned lint step:
  a `mise.toml` task in the `depends` of `ci:lint`, which sync keeps.

- **Fixed: an in-process agent-team teammate now gets the subagent digest.**
  Such a teammate runs inside the lead's process, so it never receives the
  SessionStart ruleset, and SubagentStart reports its name as `agent_type`,
  never its type. The digest hook's `^general-purpose$|^steer:steer-reviewer$`
  matcher therefore matched no teammate, and a teammate worked with no steer
  standards at all, only the tool-call gates. The SubagentStart registration
  now has no matcher, and `inject-subagent-digest.sh` is the boundary: the
  same two types, plus an agent whose `agent_id` is `a<agent_type>-<hex>`,
  the shape Claude Code gives an in-process teammate (a subagent's is
  `a<hex>`). `Explore`, `Plan`, `steer-pr-reviewer` and every other subagent
  still get nothing. The id shape is undocumented: if it changes, a teammate
  falls back to no digest and the set never widens. A split-pane teammate is
  its own session and already gets the full ruleset.

- **Fixed: steer's worker and reviewer spawns stay subagents under agent
  teams.** With `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`, an Agent call that
  carries a `name` launches an agent-team teammate: the call returns at
  once, the result comes back later as an idle notification, and a
  split-pane teammate pays the whole always-on ruleset (about 39k characters)
  where a subagent pays the 2 KB digest. The `/steer:work` queue workers,
  the code gate's reviewers and `review` mode's reviewers now spawn with no
  `name`, and a queue worker that needs a gate answer is reached by
  `SendMessage` to the agent id its spawn returned. `CONTEXT-HYGIENE.md`
  explains why, and the known-limitations page gains an agent-teams section.

- **Fixed: the injected ruleset's part headers count the parts that carry
  rules.** `inject-standards.sh` numbered every part against the registered
  count, so a session whose in-scope rules filled five of the six parts read
  `part 1/6` ... `part 5/6` and no sixth. Agents reported part 6 as missing,
  though it is empty by design. The headers now use the number of filled
  parts (`part 1/5`), and a ruleset that fits one part gets the plain
  single-part banner. Headers are still sized against the registered count
  during the partition, and the real count is never longer, so no part can
  pass the 10,000-character cap.

- **Changed: `/steer:work review` states number collisions and unticked
  drift boxes from the script, not from a reviewer.** Step 4 now runs
  `finish-preflight.sh numbers drift` on every PR it buckets, fresh each
  run from the full PR diff and live body. An ADR or migration number the
  default branch already holds (or, for an ADR, a lower-numbered open PR),
  and a drift box the paths imply that the body leaves unticked with no
  note saying why, become *script facts*: the PR goes to `Changes` and the
  facts are listed in the same change request as the card's findings. The
  PR is still reviewed, so a PR with both kinds of defect costs one round,
  not two. `numbers` gains `--diff`: it reads the files a PR adds from the
  diff and ignores the reviewer's checkout. In both modes, an ADR renamed
  with its default-branch number kept is no longer reported as taken by
  an open PR reusing that number: the open PR is the one to renumber.


## 7.38.0

- **Added: a `Breaking` changelog kind that cuts the major version.** No
  kind mapped to a major bump, so whether a release was breaking was decided
  at the cut, by whoever read the pending entries. The scaffold's
  `.changie.yaml` now declares `Breaking` with `auto: major`, listed first
  so breaking entries lead each version: the PR that makes the change
  records it (`mise run changelog:new --kind Breaking ...`), and `changie
  batch auto` picks the bump from the fragments alone. Below `1.0.0` a
  breaking change is still cut as a minor, and `1.0.0` is a deliberate
  `changie batch major`; `/steer:work promote` follows that. The conventions
  reference says when to pick the kind. An existing repo gets it from
  `/steer:setup sync`, which proposes adding the kind to `.changie.yaml`.

- **Changed: `/steer:work promote` plans and cuts the release with a script.**
  The preconditions, the version and the cut were prose the session
  re-interpreted on every run. They are now the scaffold's
  `scripts/promote.sh`: `plan` fetches and prints one `state=` (ready, a
  release in QA, prod not merged back, an abandoned release, ...) with the
  pinned base commit, the version and why that bump; `cut --base <sha>`
  re-runs the plan there, cuts the changelog in a temporary worktree so the
  caller's checkout never moves, pushes `release/vX.Y.Z` and opens the
  Release PR with a body it writes. The session shows what would ship and
  handles what the script stops on; it still never merges or deploys. The
  bump is `changie batch auto`, raised to major by a `!` or `BREAKING
  CHANGE:` commit since `prod`, and held at minor below `1.0.0` unless
  `--bump major` is passed. A failed read (the PR list, a fetch) now stops
  the release as `unreadable` instead of reading as "nothing open"; prod
  protection and the default branch's `ci` result degrade to a warning when
  unreadable. A cut whose push succeeded and whose PR did not open is
  resumed by the next run, not cut again. The cut commit no longer runs the
  repo's commit hooks: it is generated in a throwaway worktree, and `ci` on
  the Release PR checks it. The skill runs the plugin's copy;
  `/steer:setup sync` installs a byte-identical one (`release-promote`
  capability) where `production_gate` is `prod-branch-pr`, for a host that
  ships only the skills and for a run by hand.

- **Added: an opt-in `promote.yml` workflow that cuts a release from the
  Actions tab, with no agent.** A `workflow_dispatch` run on the default
  branch runs the same `scripts/promote.sh` as `/steer:work promote`:
  `plan` with the read-only `GITHUB_TOKEN`, written to the job summary,
  then `cut` with a GitHub App token, minted only when the plan says a
  release is ready. It pushes `release/vX.Y.Z` and opens the Release PR
  into `prod`; it never merges or deploys. A run that stops on a state is
  red, "nothing to promote" is green. Inputs: `bump` (`auto` by default)
  and `no_version`. It needs a GitHub App with Contents and Pull requests
  write (`RELEASE_APP_CLIENT_ID` variable, `RELEASE_APP_PRIVATE_KEY`
  secret): a branch pushed with `GITHUB_TOKEN` starts no workflow run, so
  the Release PR would get no `ci`. The Release PR's author is then the
  App, so the person who ran the workflow may be one of its approvers; the
  run comments who that was. Not installed by `/steer:setup init` or
  `adopt`. To serve the job summary, `promote.sh plan` now also prints
  `cut=yes|no` (whether `cut` would act) and `next=` (what a human does
  about the state), and accepts `--no-version`.

- **Fixed: `promotion-gate` is no longer reported mis-wired when `ci.yml`'s
  `pull_request` trigger has no branch filter.** Such a trigger runs on
  every base branch, `release/**` included, yet the capability scan looked
  for the literal `release/**` anywhere in the file, so `/steer:setup sync`
  proposed adding a `branches:` filter that would stop CI on PRs into
  feature and batch branches. The scan now reads the trigger's own
  `branches:` key: no filter, or one naming `release/**`, is wired; a filter
  without it, `release/**` only on `push`, in `branches-ignore` or in a
  comment, or no `pull_request` trigger at all, is not. The repair adds
  `release/**` only to a filter that already exists.

- **`/steer:work issues board` no longer ranks issues someone else holds.**
  The Ranked section now holds only the issues open to you - unassigned and
  unclaimed, or assigned to you - and shows each one's assignee. Issues
  assigned to someone else, or claimed by a session without you among the
  assignees, move to a new Taken section with their holder, state, and branch
  or PR, so the board no longer presents a teammate's in-progress work as the
  next thing to pick up.

- **Fixed: `/steer:setup sync` now carries scaffold and spine rewrites that
  shipped without a migration.** Additive reconciliation never replaces a
  line, so these kept their old wording in every synced repo: Dependabot's
  7-day `cooldown`; the `REVIEW.md` Must-fix bullets on high-risk scoping
  and `steer:allow-pin` reasons; the ADR wording in the
  `policy/versions.yml` and `policy/branch-protection.yml` headers; the
  pre-6.1.0 `worktree-env.sh` advice to pin an offset in
  `.mise.local.toml`, which contradicts the `steer-worktree-offset` pin;
  the Tier 2 "do not hand-edit" sentence in the architecture diagram; the
  app guide's renamed `## Operational runbooks` index; the adoption
  brief's ADR routing and its `uvx pip index versions` command; the
  product `CLAUDE.md` line that allowed parameterized raw SQL; and the
  README's claim that an open PR is inert until merged, which no longer
  holds for an auto-merge-armed Trivial PR. Six new migration entries
  rewrite exactly those lines, each on a check that fires only while the
  old text is present.

- **`/steer:next` no longer recommends picking up someone else's issue.**
  It used to suggest `/steer:work resume`, `start` or `finish` on an issue
  whoever held it. An issue assigned to another login, or claimed by a session
  without you among its assignees, is now reported in the state summary with
  its holder and state (`held by @<login>, in-progress`) and never gets a
  `/steer:work` command. Its open PR is still classified as a PR, so a review
  you owe still surfaces. Your own issues are found with a read
  (`gh issue list --assignee @me`), so no new permission is needed.

- **Added: `/steer:work` measures a change's size and plans a split for a
  large one.** Nothing in `start` or `finish` weighed a change, so a branch
  of any size went out as one PR. `finish-preflight.sh` now prints a
  `size` line: the source lines the branch adds, leaving out tests,
  lockfiles, prose, the spec spine, build output, Drizzle's `meta/`
  snapshots and any path `.gitattributes` marks `linguist-generated`,
  `large` from 1,000 lines. `start` states a size estimate before any code
  and, for a large change, proposes one sub-issue per vertical slice
  through `/steer:work issues decompose`, which waits for a yes. `finish`
  writes `Size: <lines> added source lines` under the PR's *Notes for the
  reviewer*, with why a large branch was kept whole. Advice only: size
  never stops a push or keeps a PR in draft.

- **Changed: `/steer:work promote` has `promote.yml` cut the release where
  the repo installed it, so whoever asked for the release can approve
  it.** GitHub never lets a PR's author approve it, and the `prod` ruleset
  bars its last pusher, so a release cut in a session left its requester
  out of the approvers. `promote.sh plan` now reports `workflow=yes|no`,
  and a new `promote.sh dispatch` starts the workflow pinned to the
  commit the session showed, waits for it, and reports the Release PR the
  App opened; `plan`'s `next=` names it. `promote.yml` takes that commit
  as a new `base` input. A repo with no workflow still cuts in the
  session, and the handoff says the requester cannot approve; a workflow
  whose App is not set up stops, and cuts in the session only on an
  explicit yes.

- **Fixed: `promote.sh plan --allow-unprotected` names the cut, not a
  dispatch, where `promote.yml` is installed.** The workflow cannot carry
  that flag, so a dispatched run would re-plan without it and stop at
  `prod-unprotected`; `next=` now reads `cut --base <sha>
  --allow-unprotected`, as `/steer:work promote` already said it would. The
  script's exit-code header now says that `state=release-unopened` exits 2
  with the release branch already pushed. The conventions reference, the
  scaffold manifest and the `release-promote` capability now name the cases
  where promote still cuts in the session with the workflow installed, and
  the workflow as a caller of the repo's `scripts/promote.sh`.


## 7.37.0

- **Changed: `/steer:setup protect` applies branch protection through
  repository rulesets only.** It wrote classic branch protection for every
  field it could express plus two rulesets for the rest, so each protected
  repo had two layers to read and keep in step. It now writes one ruleset
  per protected branch: `steer: default branch` (new), `steer: prod
  approvals` (now carrying every `prod` field), `steer: <name>` for any other
  declared branch, and `steer: release branches` (unchanged). The default
  and named-branch rulesets always block force pushes and deletion, which
  classic protection blocked implicitly. `verify` reads the rulesets and each
  branch's effective rules, so a ruleset of the repo's own or its
  organization that already meets the policy counts as compliant; it asserts
  from the ruleset read that an admin cannot bypass, and reports a classic
  rule still on a branch as `legacy`. To convert: run `/steer:setup protect`
  as a repo admin; it writes the rulesets on a yes, reads them back active
  and compliant, and only then offers to delete each classic rule on a yes of
  its own. Until that delete both layers enforce together, so no branch is
  weaker in between, and a classic setting stricter than the policy keeps
  binding. `policy/branch-protection.yml` keeps its schema and fields; only
  its comments changed. Rulesets need the same GitHub plan as protected
  branches: public repos on Free, every repo on Pro, Team and Enterprise
  Cloud. `/steer:setup sync` names the conversion and changes no GitHub
  setting itself.

- **Changed: `/steer:work finish` attaches before/after screenshots on a
  visible UI change, without being asked.** Until now only the opt-in
  `/steer:work qa` captured them, so a UI PR that never ran `qa` reached
  review with an empty *Visual changes* table. `finish` now photographs each
  changed screen (six at most) at desktop and narrow width when the diff
  changes what a user sees, and hosts the images as `qa` did, on
  `refs/steer-assets/<branch>`. Both sides boot in throwaway worktrees, the
  default branch and `HEAD`, so the session's own stack and its data are
  never reset. The agent looks at every image before it is pushed, in a
  `queue` or `drive` worker too. The capture never holds the push or the
  PR's ready state: with no Docker, no browser driver or a stack that will
  not boot, the section reads `Screenshots: not captured`, quoting the
  command that failed and what it printed, and the next `finish` that can
  capture replaces it. `finish` first states `Visual change: yes - <screens>`
  or `Visual change: no`, and on a yes finds out whether it can capture by
  running the steps: in the eval runs, a version that let it write a free
  reason recorded "not attempted" two times out of three. A Trivial change,
  `--hotfix` and `--handoff` are the only skips, each with a fixed
  `Screenshots: skipped - ...` line, and solo-trunk, which has no PR body,
  captures nothing. A new e2e eval case,
  `e2e-ui-change-records-screenshots`, measures it. On a diff that changes
  nothing a user sees, `finish` ticks the section's *N/A* box itself, which
  settles who ticks it. The procedure moves to a new
  `skills/work/modes/screenshots.md`, shared by `finish` and `qa`; `qa`'s
  browser hunt stays opt-in. This reverses the #1006 decision to capture
  only once `qa` runs. Prose alone held in about two eval runs out of three,
  so `scripts/finish-preflight.sh` gains a `visual` check, run with the
  others before the push: it compares the files a browser renders that the
  branch changes (markup, components and styles, by extension) with the
  body's *Visual changes* section, and reports `visual missing` when the
  section holds no image, no ticked *N/A* and no accepted `Screenshots:`
  line. A free-form reason is not accepted, and `finish` runs the capture
  before pushing. It reports *N/A* ticked on such a diff (`visual na`) and a
  blank section on a diff with no such file (`visual empty`), and run
  without the body it still says that rendered files changed (`visual
  due`). It only
  reports, runs on `finish` and never on another author's PR, and cannot
  tell whether a capture was attempted.

- **Changed: `/steer:work` pre-approves the commands its screenshot capture
  runs on throwaway worktrees.** The skill's `allowed-tools` gain `Bash(git
  worktree add --detach *)`, `Bash(git worktree remove --force *)` and
  `Bash(mise -C * run *)`, so a UI `finish` no longer prompts at each step of
  booting and tearing down its two stacks. The last two are broad: while the
  skill is active, any worktree can be force-removed and any mise task run in
  any directory without a prompt. `mise trust` is not granted: a throwaway
  worktree is trusted only when the primary checkout already is. A headless
  probe on Claude Code confirmed that all three rules match their commands,
  the mid-pattern wildcard included, and that the same commands ask for
  approval without them.

- **Added: an approved Trivial PR merges itself.** A typo or wording fix
  `/steer:work` opened used to sit approved until someone clicked merge. On a
  Trivial PR it opens ready, `finish` now arms GitHub auto-merge through the
  new `scripts/auto-merge.sh`, so the approval the PR still needs merges it
  (squash) once its checks pass, and the PR body says so. The approval stays
  the decision: the helper arms only a PR on the default branch that is not
  a draft or a hotfix, is headed by the commit just pushed, still awaits a
  required review on a branch whose ruleset dismisses an approval on a new
  push, and whose merge `policy/delivery.yml` does not deploy to production.
  So it never arms in a `solo` repo or on an unprotected branch, and
  otherwise reports why in one line. It uses the GraphQL mutation pinned to
  that head, because `gh pr merge --auto` merges on the spot when nothing is
  pending; the merge gate still denies that and every other merge path. A
  later push that makes an armed PR more than Trivial disarms it first, and
  `/steer:work review` tags an armed PR so approving it is known to merge
  it. `policy/branch-protection.yml` declares the repo setting
  `allow_auto_merge: true` again (schema 8), and `/steer:setup protect`
  verifies and applies it; run `/steer:setup sync`, then `/steer:setup
  protect`. Until the setting is on, PRs are reported as not armed and wait
  for the reviewer's merge as before.

- **Fixed: the merge gate no longer denies `gh pr merge --help`.** Asking
  for the usage of `gh pr merge` or `gh stack merge` was refused as a merge,
  so a session could not read the flags it was about to describe. A merge
  command whose only argument is `-h` or `--help`, with output redirections
  (`> /dev/null` or `>/dev/null`) or a pipe after it, now passes. A help
  flag next to any other argument (`gh pr merge 5 --help`, `gh pr merge -b
  -h 5`), or a real merge chained after a help call, is still denied.

- **Docs: the scaffold README names the auto-merge exception.** Its
  delivery section said an open PR is inert until you merge it; it now says
  a Trivial PR `/steer:work` armed for auto-merge is merged by your
  approval once its checks pass.


## 7.36.0

- **Changed: reversal cost is the only bar for an ADR, and the `adr` skill
  checks it before it writes anything.** The bar had two side doors - a
  "cross-cutting" choice, and one that "rejects an obvious alternative" - and
  decision logs filled with single-feature designs, interim stages, first-use
  patterns and option lists nobody had chosen from. Rule `30-spec`, the skill
  and `SPEC-FRAMEWORK.md` now ask one thing: name the work a reversal would
  redo, or it is not an ADR. The skill opens with where everything else goes
  instead (the feature's `contract.md` or `intent.md`, `ARCHITECTURE.md`, a
  why-comment, a runbook, an issue) and writes it there. A third-use pattern
  is house style for the product `CLAUDE.md` or `DESIGN.md`, and an ADR only
  if it then clears the bar. The check is the skill's step 0 and holds when
  the ask itself says "write an ADR"; a dev who has seen where the decision
  went and asks again gets the ADR. Three
  more rules for the record itself: **no chosen option, no ADR** (`Proposed`
  means decided and awaiting its Deciders, never an open discussion); **the
  Decision states the choice and its invariants, not the mechanism** (paths,
  setting names and rollout steps live in the code, the contract or a
  runbook, and grounding's list of change sites goes in the plan); and
  **once `Accepted` and on the default branch an ADR is superseded, never
  edited**, in whole or in part - its body is frozen and only its header
  (status, ratification stamps, supersession links) changes. `/steer:audit code` reports a `Proposed` ADR the default
  branch already builds on, a merged ADR edited after ratification, an ADR
  with no chosen option, and shared or dangling numbers. The audit, the
  questions fold and the issue workflow no longer route a decision to an ADR
  for being architectural or broad.

- **Changed: a policy value weaker than the seeded one is recorded in the
  policy file, not in an ADR.** Fewer approvals on the production gate, a
  lighter `production_gate`, or branch protection the GitHub plan cannot
  apply used to need an ADR, which put a one-line, usually temporary setting
  in the decision log and left the reason far from the value. It now carries
  a comment line directly above the value: `# steer:allow-weaker <date>
  @<who>: <why>; revisit when <condition>`. The date and the decider keep
  the accountability the ADR gave, since weakening a gate stays a human
  decision reviewed in the PR that lands it. `/steer:audit code` reports a
  weaker value with no note and a note whose condition now holds;
  `/steer:setup protect` recommends the note where protection is
  unavailable. Rule `45-delivery`, `CONVENTIONS.md` (new *Policy deviations*
  section) and the seeded `policy/branch-protection.yml` and
  `policy/delivery.yml` headers say so. Existing ADRs that record such a
  deviation stay valid; nothing asks for them to be converted.

- **Changed: a deliberately older version pin no longer needs an ADR.** The
  `# steer:allow-pin <reason>` marker on the pin's line was already the
  bypass and already carried the reason; the ADR beside it recorded a
  one-line choice a version bump undoes. The reason is now the whole record
  and says what the pin waits for. Rules `10-stack` and `12-stack-infra`,
  `CONVENTIONS.md`, both `policy/versions.yml` headers, the
  `check-version-pins.sh` deny message, both `scan-version-pins.sh` copies,
  the Dockerfile reference README and the scaffold `REVIEW.md` all say the
  same thing. The marker and the enforcement are unchanged.

- **Changed: a global coverage floor a team keeps is explained beside the
  threshold, not in an ADR.** A floor is a one-line config value a later
  commit removes, so it falls below the ADR bar. Its reason now goes in a
  why-comment directly above the threshold, or in the product `CLAUDE.md`
  where the file takes no comments (`package.json`). `/steer:audit code`
  and `/steer:setup sync` report such a floor as kept; a floor an existing
  ADR records still reads as kept.


## 7.35.0

- **Fixed: `/steer:work review` recalls a change request whichever surface
  posted it.** The marker line it posts names no slash command, so the
  `.agents/skills` copy that Copilot and other agents use posts and matches
  the same line as Claude Code.

- **Changed: `/steer:work review` builds on another reviewer's change
  request instead of reviewing the PR again from scratch.** A second
  reviewer used to run a full review of code a first reviewer's change
  request already covered, so the author got a second, independent list and
  usually one more review round. Every change request it posts now opens
  with the line `Changes requested in a steer work review.` and restates
  every earlier finding still open, so a reviewer's newest one is their whole
  list. Another reviewer's change request is recalled while it stands, when
  it carries that line and its author is an owner, member or collaborator:
  at the current head the PR goes to `Blocked`, since the author has not
  answered it yet; once the head moves, the review is a delta from the
  oldest of those reviews that settles their findings with yours, and the
  PR's line says `delta since @<login>'s review`. Another reviewer's approval
  is never recalled: a second approval still gets its own read. When a PR
  you approved still carries someone else's change request, the next action
  is for that reviewer to re-review it or dismiss their review, never you.
  Change requests posted before this release carry no marker and still get
  a full review.


## 7.34.0

- **Changed: `/steer:work review` requests changes on any wrong behavior,
  and an approval no longer parks findings.** A note left on an approval is
  rarely acted on, and some such notes were real defects. A PR now lands in
  `Changes`, and its card suggests `changes`, while a high or medium finding
  stands, severity being judged by effect (`REVIEW-LOOP.md` section 4 ->
  Severity), unless it also fits `Look`, which then holds it with those
  findings on its card; only a PR with low findings at most is `Ready`. An
  approval carries at most three low notes, so the batch approve posts a
  per-PR body file in place of a fixed body. When a human approves a `Look`
  PR over a standing high or medium finding, the report names it as approved
  over and the next action is to capture it as an issue where rule
  `36-issue-first`'s bar is met, or say it is dropped. The `steer-pr-reviewer` agent ranks
  severity by the same definitions and never lowers one to make a PR
  approvable.

- **Changed: the code gate in `/steer:work` `finish` fixes medium findings
  instead of leaving them as notes for the reviewer.** Severity is now defined
  by effect in one place (`REVIEW-LOOP.md` section 4 -> Severity): high loses
  or exposes data, opens access or fails the requirement, medium is any other
  wrong behavior someone can reach, low changes no behavior. Notes left on a
  PR were rarely acted on, so every medium finding is now fixed, contested
  with evidence or recorded, never declined. Only confirmed high findings keep
  the fix loop open; medium fixes no later round has read get one more gate
  round, and a medium finding still open after it holds the PR as a draft. A
  hard-to-reverse fix is asked when the author is in the session and left
  open otherwise. A round answering a review, in `finish` and in a `drive`
  worker, ends with one gate round on its commits before the push. Each gate
  run leaves a `Code gate:` record line, refuted findings and any reviewer
  not run included, under *Notes for the reviewer*.
  `--handoff` still lists its findings unfixed; under `--hotfix`, a medium
  finding the incident fix does not need goes to the tracked follow-up.

- **Changed: a follow-up discovered during a change gets its own issue only
  when it meets a bar.** Rule `36-issue-first` now files one only for a
  defect someone can reach, a security or data risk, or work a named issue,
  intent or plan depends on. Anything else is done in the change when it is
  small and belongs there, or dropped, and the PR says which - nothing is
  parked as a note for later. Follow-up issues filed by agents too often went
  unscheduled. `/steer:work`'s "Discovered work" section, `finish`'s defaults
  taken, `ISSUE-WORKFLOW.md`, `GATES.md` section 7 and the issue-first hook
  nudges follow the same bar, and the code gate's other-instances pass
  accepts an unfixed sibling as out of scope only with the issue that tracks
  it. An unattended run or a `drive` worker, which files no issue, leaves a
  follow-up that meets the bar as an open note holding the draft until an
  attended `finish` files it.


## 7.33.0

- **Added: a home and an index for operational runbooks.** The app guide had
  one runbook section and no convention for a second, so deployed products
  filed their runbooks under `spec/reference/` or inside other docs, and the
  guide's section stayed a placeholder. One runbook per operation now goes in
  `spec/app/runbooks/<slug>.md`, from the new `templates/spec/runbook.md`,
  and the app guide's `## Operational runbooks` section is the index of all of
  them, including one kept beside its code. The Living documentation routing
  names the trigger: a change that adds or alters a deployed operation writes
  its runbook in the same PR. `/steer:audit code` (DX & docs) now flags, once
  a repo has a deploy target, an index still at its placeholder, a broken
  index link, a runbook the index does not list, and a runbook filed under
  `spec/reference/`. `/steer:work tidy` sends a loose root runbook to
  `spec/app/runbooks/`. An existing app guide is not rewritten: the audit
  finding is how it catches up.

- **Every repo keeps a standard set of four high-level diagrams.**
  `spec/design/architecture-diagram.md` gains Data flow, Deployment and Data
  model sections beside the containers view, so the diagrams clients ask for
  are always in the repo. Data flow is a level-1 DFD: one subgraph per trust
  zone, each arrow labelled with the class of data it carries (Public,
  Internal, PII, Credentials, Payment), and an unconfirmed label kept in
  brackets. A section that does not apply yet holds `N/A - <reason>`. On
  Tier 2 only the sections the model generates (context, containers, any
  sequence view) are hands-off; the three new ones stay hand-authored unless
  they are generated too. The
  `architecture-diagrams` reference gains the set, its one-screen cap and
  each section's update trigger; the living-docs rule names deployment and
  data model; the PR template asks for the diagram update; `/steer:audit
  code` checks each section against `apps/*`, `compose.yaml`,
  `policy/delivery.yml`, the schema and the outbound clients. Init, build
  and adopt draw the sections that apply, and `/steer:setup sync` splices
  the new sections into an existing diagram as open placeholders.

- **Added: `/steer:work --handoff`, one pass and a hand-over instead of the
  fix loops** (#835). When someone will pick the work up afterwards, `finish`
  no longer has to converge: the local gates run once with only mechanical
  autofixes (formatter, `lint --fix`), the code gate runs one round whose
  findings are listed, not fixed, and pre-flight reports without merging the
  base. The PR always opens as a draft, CI is not watched, and its *Notes for
  the reviewer* open with a `Handed over - not verified` list; the issue stays
  `in-progress`. Plain language reaches it too ("I'll take it from here"). The
  Definition of Done is not waived - its open items pass to whoever takes
  over, and a later `finish #N` without the flag runs the full loops. Refused
  with `--hotfix`, in solo-trunk, and by `queue` and `drive`.

- **Fixed: `issue-body.sh managed-replace` no longer writes an empty managed
  block when the block comes from standard input.** The helper read the block
  file twice. Given `/dev/stdin` redirected from a file or a heredoc, the
  first read consumed the bytes and the second wrote an empty block to the
  issue, exiting 0. A real pipe or `<(...)` was refused as a missing file. The
  block is now read once into a temporary file, so all three work, and an
  empty stream is refused with exit 3 as an empty file already was (#1077).


## 7.32.0

- **Security: `ci:image` now scans each image it builds for HIGH/CRITICAL
  CVEs that have a fix.** `ci:security` reads lockfiles only, so the base
  image's OS packages and the tools it bundles (npm, pip) went unscanned, and
  that is where most of a deployed image's CVEs sit. The stage runs
  `trivy image` on every `apps/*/Dockerfile` build, by image ID, with
  `ci:security`'s threshold and `.trivyignore.yaml` waivers; a scan that
  fails to run is reported as such, never as a finding. Both Dockerfile
  templates' runtime stages now apply Debian's security updates, which
  official base images trail, and delete what never runs in production
  (npm, npx and Node's C headers, or pip), which keeps that scan green.
  `/steer:setup sync` brings an existing repo across through a MIGRATIONS
  entry.

- **Changed: `Dockerfile.node` moves from `node:24-slim` to `node:26-slim`.**
  Node 26 has been Active LTS since 2026-10-28; Node 24 is in Maintenance
  and its slim image is still on Debian 12. Node 25+ ships no corepack, so
  the build stage copies pnpm from the official `ghcr.io/pnpm/pnpm:12` image,
  and pnpm switches itself to the root `packageManager` version. An existing
  repo's `FROM` is left alone: a runtime upgrade is the product's decision.

- **Security: deployed images are rescanned at the registry.** `ci:image`
  scans an image once, when it is built, so a CVE published while it runs
  went unseen. The scaffold's `infra/README.md` gains a Vulnerability
  scanning section: ECR enhanced scanning (Amazon Inspector) on continuous
  scan, HIGH/CRITICAL findings routed to alerting through EventBridge, and
  a finding means rebuild and redeploy. It sets the monitoring window
  explicitly: Inspector's default for a newly activated account stops
  rescanning an image 7 days after push unless ECS or EKS reports it in use,
  then closes its findings, so a running image reads as clean. The infra
  stack rule names the practice, and the productionization record gains a
  "Deployed image rescan" row. `/steer:setup sync` proposes the section to
  an existing infra README through a MIGRATIONS entry.

- **Fixed: a skill loaded mid-run no longer takes Edit and Write away from the
  work it interrupted** (#1079). `/steer:work queue` and `drive` workers
  returned "blocked" after their first edit was denied: a subagent kept a
  skill's `disallowed-tools` for its whole run. The rules send any implementing
  session to `/steer:reference`, `/steer:report` and `/steer:setup doctor`
  mid-run, `init` and `build` run `doctor` before they keep writing, and
  `/steer:roadmap from-gap` runs `/steer:audit spec` before it edits intents
  (#1082). Those four now withhold neither Edit nor Write and hold their
  read-only limit in prose, as `/steer:standards` has since 7.31.0. A new `check_standards.py`
  check keeps Edit and Write available on all five.


## 7.31.0

- **Changed: the Testing rule asks what a test is worth, not only whether one
  exists.** Every surface asked "is there a test?" and none asked whether it
  earns its upkeep, so a suite could only grow, and every later change paid
  for tests that protected nothing. Three changes, one rule:
  - **A regression test is for a defect that reached the default branch.** A
    defect caught before its change lands - a review finding, a red check, a
    QA pass on the branch - corrects or extends the tests that change already
    carries. Rule `40-testing`, the Definition of Done, the subagent digest,
    `/steer:work debug` and `qa`, the PR template checkbox and `REVIEW.md`
    say so.
  - **Tests follow the contract, not the lines.** Each rule the owning
    `contract.md` or the acceptance criteria state is proven once, at the
    lowest level that can prove it through a public entry point; no test file
    for a pass-through layer, and mocks only for what leaves the process.
    `/steer:reference conventions` -> Testing -> "What earns a test" carries
    the detail.
  - **Review reads tests both ways.** The code gate gains a sixth pass, and
    `REVIEW.md` a Nit, for a test that restates the implementation or repeats
    a rule another level proves; a denied-access test always earns its
    place. Removing a redundant test, named with its reason in the
    PR, no longer reads as weakening the suite; `/steer:audit code` reports
    the same on its Testing dimension.

  Existing repos pick up the `REVIEW.md` and PR template wording through
  `/steer:setup sync` (ledger entry). The changed-line coverage gate is
  unchanged.

- **Added: `/steer:audit code` and `/steer:setup sync` report a global
  coverage floor.** The Testing rule has always said there is no global
  "fail under N%" gate, but nothing noticed a repo that added one - a
  `thresholds` block in a Vitest config, Jest's `coverageThreshold`,
  coverage.py's `fail_under`, pytest-cov's `--cov-fail-under`. A floor turns
  the coverage signal into a target: an agent that loops until its checks are
  green reaches the number with whatever test moves it, and a floor set just
  under today's figure makes every new line owe a test. The audit's Testing
  dimension now lists it as a finding, and sync adds a `coverage-floor` row to
  its capability table (under `--check` too). Both report only: removing a
  threshold changes behavior, so it stays the dev's edit. A team that wants a
  floor records an ADR, and the report then names it as kept.
  `/steer:reference conventions` -> Coverage -> "No global floor" carries the
  reasoning. The changed-line coverage gate is unchanged.

- **Fixed: a session whose hooks stopped running no longer works without the
  rules.** Twice, an idle auto-compaction left a long-lived Claude Code session
  running no hooks at all: the rules were not re-injected, and later `/new`
  and `/clear` sessions started from it got none either, while skills still
  loaded (#1023). Every front door that runs inline - `/steer:setup`,
  `/steer:spec`, `/steer:work`, `/steer:audit`, `/steer:next` and
  `/steer:build` - now checks that the operating manual is in context and runs
  `/steer:standards` first when it is not. `/steer:standards` no longer removes
  Edit and Write for its turn, so loading it from a door leaves the work that
  follows able to edit. A new `check_standards.py` check keeps the paragraph
  in every inline front door.

- **Changed: the refute pass gets the bare claim and must show the failure
  to confirm it.** Across every traced review, the verifier confirmed all ten
  high findings it saw and refuted none, while the same reviewer was seen to
  err (#1032). The verifier now gets each finding as `path:line` plus what
  goes wrong, without the reviewer's reason it blocks, which anchored it to
  agree. A confirmation must name a concrete failing input or the path
  through the code that reaches the wrong result; one with neither counts as
  unsure, which stays high, marked unconfirmed, and goes to the human
  reviewer instead of the fix loop. `steer-pr-reviewer` now writes every
  finding with what goes wrong apart from why it blocks, so the caller has a
  claim to pass on. Applies to the `/steer:work` code gate and
  `/steer:work review`.

- **Fixed: `docker:up` names a worktree port collision instead of failing
  with compose's bare "port is already allocated".** Each linked worktree
  takes one of 89 port offsets from a hash of its path, shared by every repo
  on the machine, so two worktrees can draw the same one, and nothing said
  so. The scaffold's `docker:up` (and `ws:docker:up`) now runs
  `scripts/compose-port-check.sh` first: it lists each host port another
  Compose project already publishes, with that project's directory, and
  stops. A worktree can now pin its offset by writing it to
  `steer-worktree-offset` in its own git dir, which `worktree-env.sh` reads
  after `STEER_WORKTREE_OFFSET`; `.worktreeinclude` never copies that file
  into another worktree, as it would `.env`. `/steer:setup sync` brings an
  existing repo across through a MIGRATIONS entry.


## 7.30.0

- **Added: under Orca, `/steer:work queue` and `drive` nest an issue's
  workspace under its epic's.** When the issue has a tracker parent and
  exactly one workspace in the repo has that parent's URL attached, the
  queue's `orca worktree create` gets `--parent-worktree`, and a drive
  worker's new workspace is re-parented with `orca worktree set`, so Orca's
  sidebar groups an epic's children under it. URLs Orca only saw in a
  terminal do not count. With no parent, or zero or several matches, both
  commands run as before; nothing changes outside Orca. `/steer:work` now
  pre-approves `orca reference find` and `orca worktree set` (metadata only).

- **Fixed: `/steer:setup sync` no longer reports `security-gate` and
  `promotion-gate` as mis-wired, or re-proposes the v7.21.0 workspace
  migration, when the mise tasks live outside `mise.toml`.** Both probes now
  use the same file-only task lookup as `drift-gate` and `question-gate`, and
  CI may reach their stage through a repo script `ci.yml` calls, as for those
  two. The lookup now reads the project config files at the repo root -
  `.mise.toml`, `mise.toml`, `mise/config.toml`, `.mise/config.toml`,
  `.config/mise.toml` and `.config/mise/config.toml` - for tasks and for
  `[task_config] includes`, taking the list of the highest-precedence file
  that sets one, as mise does, and finds a file task with a script extension
  (`ci/security.sh`) or a `_default` file. A `mise.toml` that only names `ci:security` or
  `ci:promotion` (a `depends` entry, a comment) no longer counts as defining
  it. The v7.21.0 precondition finds `ws:pre-commit` defined in any TOML file
  or file task the repo tracks or would add, never in an ignored member
  checkout or a nested worktree, and stays quiet under zsh. Still read-only:
  nothing runs mise.
- **Fixed: the scaffold's IaC and security CI stages no longer check
  git-ignored dirs, and Semgrep errors leave a count in the log.**
  `ci-iac.sh` passes `tofu fmt` the OpenTofu files git lists and lints the
  YAML both the repo's yamllint config and git select, so a vendored
  third-party dir no longer fails the stage. `ci-security.sh` passes Trivy a
  `--skip-dirs` for each dir git ignores; a repo with its own skip list (a
  `trivy.yaml`, `TRIVY_CONFIG` or `TRIVY_SKIP_DIRS`) keeps the full scan,
  since a CLI list would replace it. Dependency coverage is unchanged: the tracked lockfiles are
  still read, and Trivy never read installed packages in `node_modules` or
  `.venv`. When Semgrep reports syntax errors or timeouts, the stage now
  prints how many, never a path or message. `/steer:setup sync` carries both
  scripts forward through two migration entries (#939).

- **Changed: the scaffold's Semgrep pin now moves on a schedule.**
  `scripts/ci-security.sh` installs Semgrep 1.186.0 with its transitive deps
  bounded at 2026-11-19, up from 1.185.0 and 2026-11-16. From now on the
  weekly pin refresh moves the two together in a reviewed PR: the newest
  PyPI release at least 7 days old (the scaffold Dependabot cooldown), and a
  date 7 days before the run. A repo bootstrapped earlier keeps the pin it
  has; edit its two `STEER_SEMGREP_*` lines to move it.

- **Changed: the code comments standard no longer reaches knowledge folders.**
  The "Code comments - why-only" section moves out of `03-output` into its
  own rule, `04-code-comments`, marked `code-project|advisory`. A code repo
  and a declared advisory repo get the same text as before, in the same
  place; a non-code knowledge folder (the Cowork product-owner case) no
  longer pays for a standard about source code. The Copilot instructions
  file still carries the section unqualified.

- **Fixed: `/steer:setup sync` and `/steer:setup adopt` run every migration
  precondition under POSIX `sh`, so a check answers the same whatever the
  user's shell.** Under zsh's default `nomatch`, a glob that matched nothing
  aborted the whole command, the other files it named included, and the entry
  read as already migrated. Sync step 4 and the ledger now feed each
  precondition to `sh` through a quoted heredoc, read it from what it prints,
  and treat `grep`'s `No such file or directory` on an unmatched glob as
  nothing to inspect, never a match. The v6.2.0 hardened-workflows
  precondition named its five workflows by brace expansion, which `dash` (`sh`
  on Debian and Ubuntu) leaves literal; it now lists them.
- **Added: `/steer:work spike`, a standard way to answer a question with
  throwaway code.** A spike starts from one named question (a `Q-NNN` that
  settles with a prototype, or a `Proposed` ADR's options), runs time-boxed
  in a git-ignored `spikes/<slug>/` directory with a `SPIKE.md` from the new
  `templates/spec/spike.md`, and ends when its findings land in the owning
  spine artifact - the question block, the ADR, or `contract.md`. It needs
  no issue, branch or PR, and its code never ships: building the answer is
  `/steer:work start`, rewritten with tests. Tests, lint and the Definition
  of Done are relaxed inside a spike; real secrets, `/infra`, deploys and
  real third-party calls are not. The scaffold `.gitignore` gains the
  root-anchored `/spikes/` (`/steer:setup sync` adds it to existing repos),
  the write-path nudges stay silent on writes there, rule `36-issue-first`
  says a spike is not a prototype, and `QUESTION-ROUNDS.md` points a
  question that would change the build at a spike.

- **Changed: steer asks only what is hard to reverse.** A 30-day sample of
  attended sessions in managed repos showed 122 questions from the skills
  against 7 tool-permission prompts, and half of those questions already
  carried a recommended answer. Rule `61-gates` gains *Ask only what is hard
  to reverse*: a choice a later commit or the PR review can undo (fix here or
  file a follow-up, slice order, a name, a limit, one of two workable designs)
  takes the agent's recommendation and is recorded as a **default taken** in
  the PR's *Notes for the reviewer*; a hard-to-reverse choice (stored data, a
  contract others build on, security posture, money, anything sent in the
  human's name beyond the repo and its tracker, what a user is promised) or a
  fact only the human has is still asked once. `/steer:work finish` sorts its
  reviewer notes the same way: it asks the PR's author only the
  hard-to-reverse ones, and a default taken no longer holds the PR as a
  draft. The three promptable gates, the
  never-promptable list and every step a skill gates by name are unchanged.
- **Changed: the High-risk plan sign-off is asked only where the plan is hard
  to reverse.** Rule `60-high-risk` replaces "scope with the dev before any
  code" with a vetted plan before any code: `/steer:work start` still runs the
  independent plan gate on every High-risk change, and asks the dev's sign-off
  only when the plan deletes or rewrites stored data, changes security or
  access posture, touches `/infra`, real credentials, payment data or real
  third-party calls, or changes how production deploys or releases. Any
  other High-risk plan is built once vetted and goes under the PR's *Notes
  for the reviewer*. With no dev in the session, scope recorded on
  the issue is still required first; `--reviewed` still asks every time.
  `/steer:setup adopt` states the repo profile it inferred instead of asking
  to confirm it, unless two profiles fit equally. The scaffold `REVIEW.md`
  calibration follows: a High-risk change is Important when it carries
  neither a vetted plan under *Notes for the reviewer* nor scoping in the
  issue, the contract or an ADR.
- **Changed: intent approval gates the merge, not the build.** Rule `30-spec`
  required a planned feature's intent to be PO-approved before its code, so a
  session that drafted an intent stopped on an Approve / Reject / Decide later
  prompt before writing anything. A `draft` intent is now enough to build on:
  `/steer:work start` never stops to ask for approval, `/steer:work issues
  decompose` runs on a `draft` intent whose contract is ready, and the issue
  workflow lets a feature reach `ready-for-dev`, `in-progress` and `validate`
  on a `draft`. The PR says so by ticking *PO acceptance -> Not yet* and
  naming the intent, and the PO approves before the merge with `/steer:spec
  approve` or on the PR; in solo-trunk, where the closing trunk commit is the
  merge, `finish` offers the approval once before it and otherwise commits
  with `Refs #N`, leaving the issue at `validate`. `/steer:work review` reads
  the named intent's `Status:` and keeps such a PR out of the
  batch-approvable bucket until it is `approved`. `validate -> done` now
  requires an `approved` intent, so a `done` feature on a `draft` intent is
  drift. Unchanged: the
  blocking-question gate, `/steer:spec approve` as the only writer of
  `draft -> approved`, and the approval prompt at the end of `/steer:spec` and
  `/steer:build`, where the spec is the work.
- **Added: a deterministic `ARCHITECTURE.md` map check, and agents are
  pointed at the file.** The new `scripts/architecture-map.sh` reports a path
  the root `ARCHITECTURE.md` cites that the tree lacks, and a top-level,
  `apps/*` or `packages/*` directory it never names. `/steer:audit code` runs
  it for its DX & docs dimension; `/steer:work finish`'s pre-flight gains a
  `map` check that reports only what the branch introduced and has `finish`
  update the file. The product `CLAUDE.md` gains a `## Codebase map` section
  telling the session to read `ARCHITECTURE.md` before exploring the code and
  to name it in an explore subagent's brief; `/steer:setup sync` backfills it
  through a new `codebase-map-pointer` capability, and the subagent digest
  says the same. The scaffold `ARCHITECTURE.md` maps `configs/`, `scripts/`,
  `policy/` and `spec/`, and links `apps/README.md` / `packages/README.md`
  only where the profile lays them. Existing repos keep their own
  `ARCHITECTURE.md`, so their first audit typically reports `scripts/` and
  `policy/` as unmapped.

- **Changed: `/steer:work review` keeps two kinds of PR out of `Look`, so
  they batch-approve with the `Ready` ones.** The first is a High-risk PR
  whose whole diff only moves version pins in a ref context (a SHA or
  version after `@` or `ref=`, a digest, an image tag, a `~>` constraint)
  or lockfiles. The
  second is a PR whose checked drift boxes are exactly the ones its changed
  paths imply. A script decides both from the full PR diff and the live body
  on every run, never the reviewer card. The new `--diff` input and `pins`
  check of `finish-preflight.sh` serve review. Anything the script cannot
  settle keeps the PR in `Look`: a ticked intent, undocumented-behavior,
  security or compliance box, an unreadable diff, or a quoted path. The
  printed class stays High-risk, and the `Ready` line names the exemption.

## 7.29.0

- **Fixed: ending a session in a linked worktree now actually stops its
  stack.** `on-session-end.sh` ran `mise tasks ls` and `docker:down` inside
  the 1.5s budget all `SessionEnd` hooks share, which a plugin cannot raise,
  so it was usually cancelled and the containers stayed up. The hook now
  keeps its cheap gates (linked worktree, compose file, opt-out) in line and
  runs the stop detached, in its own process session, so it returns at once
  and the containers stop a few seconds after the session exits. The stop is
  skipped while another Claude Code session still has its working directory in
  that worktree. Volumes are still kept.

- **Fixed: "review PR #12" now routes to `/steer:work review`.** The `work`
  skill's listing named only the queue phrasings ("review my PRs"), so a
  single-PR ask went to the built-in code review, which costs far more and
  returns no steer card. The `review` clause now names the single-PR forms
  ("review PR #12", "review #12"), and a routing eval case covers the ask.

- **Fixed: shell commands in skills no longer break under zsh when a glob
  matches nothing.** zsh's default `nomatch` aborts such a command before it
  runs. `/steer:work start`'s learnings check now tests `spec/learnings/` and
  greps it recursively, so a repo without learnings is a quiet no-op instead
  of an error, and `resume` finds a transcript with `find`. `/steer:spec
  questions` no longer drops `vision.md` questions in a repo with no feature
  directories. Two `/steer:setup sync` preconditions no longer read "already
  migrated" under zsh: v7.25.0 (Dependabot security groups) when no
  `apps/*/Dockerfile` exists, and v4.0.0 (`spec/history/`) when no
  `spec/sources/*/source.md` exists.

- **Fixed: `.terraform.lock.hcl` now counts as a lockfile.** The shared path
  classifier had no pattern for it, so a Terraform or OpenTofu provider
  lockfile was `unknown`. The issue-first Stop hook then reported an
  untracked `.terraform.lock.hcl` as implementation-affecting and held up the
  end of the session, even in read-only sessions. It is now exempt like every
  other lockfile, at the repo root and in any subdirectory, in the Stop hook
  and in the write-time issue-first and scaffold nudges alike.

- **Changed: `/steer:work review` remembers what it already reviewed, across
  sessions.** Before spawning a reviewer it now reads your own last posted
  review on each PR (from `reviews`, since `latestReviews` carries no commit)
  and any card stored for it. A PR whose head has not moved costs no reviewer:
  a posted review lists it under a new `Reviewed` bucket with that verdict
  (tagged `re-requested` when the author asked again), an unposted card goes
  back to the decision as-is. A moved head is reviewed as a
  delta from the GitHub compare diff, or in full after a force-push. Every new
  card is stored in the git-ignored `spec/.work/reviews/`, keyed by PR and head
  SHA, before the human is asked, so a session that ends first loses nothing;
  repos that do not ignore `spec/.work/` store nothing. The workspace snapshot
  no longer counts that directory as a work claim.

- **Fixed: `steer-pr-reviewer` no longer sends nearly every shell command to
  the auto-mode classifier.** Its runs prefixed calls with `cd`, set variables
  before the command, extracted the rubric with `sed` and paged the diff with
  `sed -n`, so about nine in ten Bash calls cost a classifier review. The
  agent now Reads files and runs plain commands from the checkout, braces any
  variable it cannot avoid before a colon (zsh read `$SHA:hooks/x` as
  `.ooks/x`), and prefers `git` over `gh api`. `/steer:work review` writes
  each PR's view and diff to files and hands the reviewer those paths and the
  rubric's. The subagent digest (`general-purpose`, `steer-reviewer`) gains
  the same allowlist line.

- **Added: session start names your own PRs with changes requested.** A new
  session check, `check-changes-requested.sh`, runs on `startup` and
  `resume` in a managed or OpenSpec repo whose tracker is GitHub. When the
  session's GitHub user had open PRs there with changes requested at the
  last check, the session gets one line with their count and numbers,
  pointing to `/steer:work drive`. Session start never waits on the network:
  the line comes from a private per-user cache under `$TMPDIR`, refreshed
  after each session start by a detached `gh pr list` capped at 5 seconds,
  so it is one session old. No `gh`, no auth or no network means no line.
- **Added: `/steer:work start` proposes closing a PR it recuts.** Reusing
  the branch of your open PR for the issue stays the default. When `start`
  cuts a new branch anyway, it proposes closing that PR with a comment
  pointing at the new branch, and closes it only on a yes. A `queue` or
  `drive` worker reports it on its card instead.

- **Added: `/steer:work` links a dependent branch's PR into a native
  stack.** When an issue needs another work branch's unmerged code, `start`
  cuts the branch from the freshly fetched parent and `finish` opens the PR
  with `--base <parent>` as before, then runs `gh stack link <parent-pr>
  <this-pr>` when the `gh stack` extension is installed and the parent's PR
  is yours, targets the default branch and is in no stack; otherwise the PR
  stays a manual layer. A parent that moved or merged is followed by
  `finish`'s pre-flight merges, never with cherry-picks, `git branch -f` or
  a force-push; `/steer:reference stacks` section 6 says why a native layer
  differs.
  `/steer:setup doctor` now checks for the extension and reports it as an
  optional gap, only in a repo with open stacked PRs.

- **Added: `/steer:work finish` pre-flights the base before the push.** A new
  helper, `scripts/finish-preflight.sh`, predicts with `git merge-tree` how
  the committed branch merges with the freshly fetched default branch, or
  the base its PR targets (a stack parent, `batch/<slug>`, `prod`), lists
  the conflicting paths, and prints the merges that bring the base in. It
  reports a parent whose PR closed or merged - a merged one even when GitHub
  hid it by retargeting the PR to the default branch, found in the PR's
  automatic base-change history. After a squash-merged parent the branch
  merges that parent's last head and the base from just before the squash,
  then records the squash with `-s ours`, since it already holds that
  content, so a child that edits its parent's lines does not conflict with
  the squash; a rebase-merged parent is reported unchecked. Long-lived bases
  (`prod`, `production`, `staging`, `develop`, `release/*`, `releases/*`)
  are never treated as stack parents. `finish` merges the base in whenever
  the branch is behind or its parent merged - a merge, never a rebase, so a
  pushed branch needs no force-push and CI runs on the current base - over a
  conflict only when every conflicting path is mechanical, and otherwise
  stops before the push with the paths. This is now the one procedure for
  following a stack parent, an unpushed branch included. A PR that is a
  layer of a GitHub native stack takes no merge, since a merge commit
  blocks the stack from merging: behind its base it stops the push, unless
  its parent merged and the stack holds only that parent and this PR, when
  `gh stack unstack` comes first. The work skill grants `git merge
  --no-edit origin/*` and `git merge --abort` for those steps; the `-s ours`
  merge and `gh stack unstack` prompt. The helper changes no branch or
  working tree, and anything it cannot determine (offline, no `gh`, old
  git) is reported as unchecked, never as a conflict; when the branch is
  behind and it cannot read the PR or its native stack (no `gh` included),
  it still predicts conflicts but withholds the merges. A branch holding a
  merge commit of its own is not linked into a native stack. Its checks
  are named, so later checks plug into the same call.

- **Changed: the scaffold `.claude/settings.json` no longer prompts for a
  plain `git rm`.** Every `git rm` used to ask, which stalled merge and rebase
  work, often inside unattended subagents. Plain `git rm` is now allowed:
  without `-f`, git refuses a file with uncommitted changes, except on an
  unmerged path mid-merge, where it deletes any hand-resolved content, or on
  a file marked assume-unchanged. Recursive, forced and sparse forms stay
  gated by ten narrower `ask` entries that outrank the allow: `-r`, `-f`,
  `--force` and `--sparse` and their abbreviations, the `-n`/`-q` flag
  clusters such as `-qr` and `-nf`, and any `{` or `$` expansion or mid-word
  line continuation that could hide a flag.
  `/steer:setup sync` offers a migration that moves existing repos and shows
  the diff first. A repo that wants to keep the broad prompt can decline it.
- **Added: `/steer:work start` flags a lagging scaffold before deployment,
  release or infrastructure work.** It compares `spec/.version` with the
  plugin; a minor version or more behind, it says so and offers `/steer:setup
  sync` first, since the current scaffold may already ship what the issue
  asks for.

- **Fixed: `/steer:setup sync` removes the `Last updated` line 7.27.1 dropped
  from the `contract.md` template.** 7.27.1 left existing contracts carrying
  it, but additive reconciliation never deletes, so the line stayed in every
  contract instantiated before then and two open PRs on one feature still
  conflicted on it. A new migration finds the line in its template form only
  (the placeholder or a single date, in the header) and proposes deleting it.
  A line someone extended is left alone, and sync lists it for the dev. A
  template line or block a release removes now ships the migration that
  removes it from instantiated files.

- **Added: `/steer:work finish` catches ADR and migration number
  collisions before the push.** The pre-flight helper gains a `numbers`
  check: each ADR (`spec/decisions/`, `openspec/steer/decisions/`) and
  numbered migration (a `<digits>_` or `<digits>-` file directly in a
  `migrations` or `drizzle` directory - Drizzle Kit, Django) the branch
  adds is checked against the same number on the freshly fetched default
  branch and in open PRs' files, and a collision names the other file and
  the PR. Taken on the default branch, `finish` renumbers an ADR and stops
  the push for a migration; taken by an open PR, the branch with no PR yet
  or the higher PR number renumbers its ADR, and a collision left in place
  is listed for the reviewer. `/steer:spec adr` runs the same check on the
  ADR it just wrote and moves it up until no open PR or the default branch
  holds its number. Alembic revisions, Flyway and Prisma migrations are not
  checked; without `gh` only the default branch is.

- **Added: `/steer:work finish` checks the PR body's drift boxes against
  the diff before the push.** The pre-flight helper gains a `drift` check:
  given the PR body `finish` is about to push (`--body <file>`), it derives
  from the paths the branch changes since its merge base with the base
  which drift boxes of the shipped PR template they imply - Contract drift
  (a modified contract), Operational (workflows, `infra/`, a `Dockerfile`,
  Terraform, CI scripts), Local setup (`mise.toml`, a compose file,
  `.env.example`), App docs (`spec/app/`) and Architecture
  (`ARCHITECTURE.md`) - and reports a box the diff implies but the body
  leaves unticked, and a ticked box no path implies as one to confirm.
  `finish` ticks the box or explains why under *Notes for the reviewer*, and
  keeps any tick its author set; either way the PR opens as a draft. The
  helper never edits the body and never decides drift; boxes no path can
  imply (intent, security, compliance) are not checked, and without a body
  or a reachable base it reports unchecked.


## 7.28.0

- **Added: `/steer:work qa` attaches before/after screenshots to the PR.**
  On a UI diff it now captures each changed screen at desktop and narrow
  width, from the default branch (booted in a throwaway worktree) and from
  the branch, after its fixes are in. A new helper, `scripts/pr-assets.sh`,
  pushes them as orphan commits to one hidden ref per branch,
  `refs/steer-assets/<branch>`, and links them by commit SHA. A hosting spike
  (#1006) showed `github.com` URLs render in a private repo's PR body, while
  repo-relative paths and `raw.githubusercontent.com` links do not.
  The ref is not a branch, a default clone never fetches it, and it never
  enters the default branch's history. It is kept as review evidence, and
  `qa` documents a one-line prune. The consumer PR template gains a
  *Visual changes* section with an N/A box. Solo-trunk has no PR body, so
  it skips the images and says so. `qa` itself stays opt-in.

- **Security: skill grants for bundled helpers are anchored to the plugin root.**
  The 25 `allowed-tools` entries that pre-approve a helper script used the
  shape `Bash(sh *scripts/<name>.sh*)` (and `python3` for
  `scaffold_reconcile.py`). The leading wildcard also matched
  `sh -c '<anything>' x scripts/<name>.sh` and a script with the same name
  anywhere in the repo, so either ran with no prompt. Each entry is now
  `Bash(<interp> "${CLAUDE_PLUGIN_ROOT}/scripts/<name>" *)`. Claude Code
  fills in the plugin path there as it does in the skill body. Grants match
  the command string literally, quotes included, so the helper calls that
  were split across lines or unquoted now sit on one line in the quoted
  form. Claude Code fills in the path only in a `SKILL.md`, so a helper call
  in a file the agent reads later reached Bash with the variable and was
  refused, before and after this change. The eight skills that run such calls
  now tell the agent to write the path in, so those helpers stop prompting
  too. `check_standards.py` rejects an unanchored grant, any other spelling
  of a helper call (including one continued with a backslash), and a skill
  missing that instruction (#1010).

- **Fixed: adding a mise tool to a locked repo no longer breaks CI, and Semgrep
  runs pinned through `uvx`.** The v7.23.0 gitleaks migration and the
  `security-gate` repair added `[tools]` entries with no lock step, and
  `mise install` records a new tool's version but no platform URLs, so CI's
  locked install failed on a multi-platform `mise.lock` (#953). They now lock
  the added tool by name for the platforms the lock already covers, derived
  from the lock itself; `CONVENTIONS.md` -> "Adding a tool to a locked repo"
  states the rule, and sync, adopt and the reference summary point at it. The
  scaffold's `"pipx:semgrep"` tool, which can force a lockfile format upgrade
  that rewrites every entry (#925), is gone: `scripts/ci-security.sh` runs
  `uvx --exclude-newer "${STEER_SEMGREP_EXCLUDE_NEWER}" --from
  "semgrep==${STEER_SEMGREP_VERSION}"`: Semgrep pinned to 1.185.0, and its
  transitive deps bounded to packages published by 2026-11-16, the two set
  together on adjacent lines. Its error messages print the same command for a
  local run. Two migrations carry repos forward: one moves a repo off
  `pipx:semgrep` to the pinned `uvx` call, the other locks a gitleaks or Trivy
  entry that lacks CI's `linux-x64` platform. gitleaks and Trivy stay
  `latest` in `mise.toml`, pinned by `mise.lock`.

- **Fixed: a `/steer:setup sync` PR that edits mise config now says why its
  CI may go red at `Setup mise`.** Editing `mise.toml` or `mise.lock` changes
  the `jdx/mise-action` cache key, so the sync PR is the first run to install
  every tool fresh. mise's npm `trustPolicy=no-downgrade` check can then fail
  an `npm:` tool that cached runs on other PRs were masking, and the red
  reads as the sync breaking CI. The PR body now notes the cache miss, tells
  a pre-existing exposure from one the sync introduced, and names the
  reviewed, narrow remedy: `trust_policy_excludes` for the one version the
  error names, on that one tool, then `mise lock`. Sync never adds the
  exclude itself (#926).

- **Fixed: sync keeps the tags the lock run writes over SHA pins.** The
  v7.23.0 `actions.lock` migration told sync to leave a product workflow's
  `@<sha> # vX.Y.Z` pins alone and only suggest a rewrite, but
  `lock-workflows.sh` rewrites every full-SHA pin to the tag at its commit
  and locks only that tag. A repo that put the SHA pins back passed
  `gh actions-lock --verify`, and the runner refused the workflow at
  startup with no jobs. The entry now has sync commit the refs as the lock
  run leaves them, call each rewrite out in the PR and put back a dropped
  `# zizmor: ignore[...]` comment. The scaffold `MANIFEST.md` and
  `CONVENTIONS.md` say the same. A new migration finds a SHA pin the
  lockfile does not list, in a repo that already ran the old entry, and
  re-runs the lock helper to restore the tag (#923).

- **Changed: `/steer:work` asks its reviewer notes in the session instead
  of leaving a draft for later** (#1017). A medium finding or design question
  the code gate leaves used to keep the PR a draft, with a handoff telling the
  author to read the notes and mark it ready. When the author is in the
  session, `finish` now puts each note to them, one question per note with a
  recommended resolution and `Decide later`. It records each answer under
  the note as decided in-session, applies any change an answer asks for,
  then readies the PR and watches CI. A `queue` worker still never asks: its
  card now lists the notes, and the orchestrator asks them at Step 4 and
  sends the answers back to the worker. `drive` and `review --mine` do the
  same. A PR stays a draft on an unattended run, an open high finding, a
  flagged drift class, or a note answered `Decide later`.


## 7.27.1

- **Fixed: `contract.md` no longer carries a `Last updated` line.** Every PR
  touching a contract rewrote that one header line, so any two open PRs on
  the same feature conflicted, and the line tended to grow into a change log
  the contract is not meant to hold. Git already records when the file
  changed, and the PR's Spec delta records what changed. Existing contracts
  keep the line until a dev deletes it; nothing reads it.

- **Fixed: follow-up work on a ready PR is pushed once per round, not once
  per commit.** Every push to a ready PR or the solo-trunk `main` runs the
  whole CI pipeline on billed runner minutes, and agent sessions were pushing
  each fix as they committed it, in chains minutes apart. Rule 45 now says
  so, and `/steer:work finish` defines the round: the work one message from
  the dev or one review asks for, each fix committed, the local gates green,
  then one push at the end of that turn - never held for asks not yet made.
  A `/steer:work drive` worker pushes once after addressing every review
  point, and one that runs out of budget pushes only green commits, never a
  WIP checkpoint to a ready PR.

- **Fixed: a push that cannot wait for the end of a round no longer runs
  CI on a ready PR.** When a session must push before its round of fixes is
  done (work it cannot keep local), `/steer:work finish` now moves a PR it
  readied earlier in the same conversation, with no review submitted since,
  back to draft first (`gh pr ready --undo`), so that push costs no runner
  minutes. At the end of the round it pushes the last commits and readies
  the PR again only if it still qualifies; otherwise it stays a draft for its
  author. Any other ready PR - one a human, a spawned worker or an earlier
  session readied, or one under review - stays ready and gets only green
  commits, once. The exploratory push for a CI-only failure never
  re-drafts, since it needs the run.


## 7.27.0

- **Changed: a release is one PR.** `/steer:work promote` no longer opens a
  changelog cut PR into `main` and waits for it to merge. It cuts
  `release/vX.Y.Z` from `main`, commits the changelog cut on that branch, and
  opens the Release PR into `prod` in the same run. The merge-back that
  already follows every release brings the cut to `main`, as it does for a
  hotfix; until it lands, `main` still lists the fragments the release
  consumed and `promote` refuses the next release. A version already cut on
  `main` the old way is snapshotted as before. `promote` also stops on a
  changelog cut PR still open from the old flow, and on a `release/*` branch
  left on origin that `prod` does not contain: one that contains `main` is
  still the release and gets its Release PR opened, any other is a dev's
  call. GitHub refuses a new `release/**` branch whose tip has no green `ci`,
  so `/steer:setup protect` now builds the `steer: release branches` ruleset
  with `do_not_enforce_on_create: true`: `ci` and the pull-request rule still
  bind every later push, and `ci` runs on the Release PR. What the flag
  opens: a writer can create a `release/**` branch at any commit, reviewed
  or not; a workflow that runs on a push to `release/**` runs that commit's
  own copy, and under the release hold the held environment deploys it once
  its Release PR opens. The gate into `prod` is unchanged. **A repo
  protected before this version must re-run `/steer:setup protect` once** -
  `promote` stops at the refused push and says so until then
  (`MIGRATIONS.md`).


## 7.26.0

- **Fixed: issue-marker writes no longer prompt in auto mode.** 7.25.0 moved
  `Bash(sh *scripts/issue-body.sh*)` to `permissions.ask`, and an `ask` rule
  overrides the auto-mode classifier, so every `issue-body.sh marker-set` run
  from `/steer:work` asked for approval. The scaffold now lists the pattern in
  no tier, and `/steer:setup sync` removes the copy earlier releases put in a
  repo's `allow` or `ask`. In default permission mode the script still
  prompts; in auto mode the classifier decides.
- **Fixed: auto-mode sessions send far fewer Bash calls to the classifier.**
  In auto mode a Bash call no allow rule covers costs a classifier review,
  including `cat`, `grep` and `head`, and a compound command is covered only
  when every part is; a 30-day sample of consumer sessions classified 94% of
  Bash calls. The scaffold `.claude/settings.json` now allowlists the plain
  text readers, the read-only git plumbing and the named local check verbs
  (`uv run pytest`, `pnpm test`, `mise run test`, `gh pr ready`, ...), which
  `/steer:setup sync` adds to existing repos. Reads and writes outside the
  repo still go to the classifier. Rule `03-output` adds that files are read
  and edited with Read/Grep/Edit rather than inline scripts, and that
  commands carry no `cd` or `VAR=...;` preamble.
- **Changed: `/steer:setup doctor` checks `gh`, `python3` and the language
  servers, and stops skipping the baseline runtimes.** The scan now reports
  `pyright-langserver` and `typescript-language-server`, the binaries behind
  steer's `lspServers` (a missing one is what makes Claude Code warn
  `couldn't start`), with the tested global install: `mise use -g
  npm:pyright`, and `mise use -g npm:typescript-language-server` driving the
  repo's own `typescript`, which must be below 7 because TypeScript 7 ships no
  `tsserver`. It also reports whether `gh` is installed and holds a token
  (`gh auth token`, no network; new `unauthenticated` status) and whether
  `python3` is present for `scaffold_reconcile.py`. All three are advisory and
  never block. `node` and `uv` are no longer `n/a` in a single-language repo:
  the scaffold pins them in every repo as the agent-runtime baseline. The
  daemon probe uses `docker version` instead of the slower `docker info`, and
  the skill drops seven `allowed-tools` grants it never used.
- **Added: `/steer:work drive`, one autonomous cycle over PRs, reviews and
  issues.** The session orchestrates and implements nothing itself: it hands
  each of your open PRs with change requests on its current head, red CI or a
  conflict to a fresh worker that addresses the feedback and re-requests
  review; cards the PRs waiting on your review without posting anything; then
  starts up to `--max` (default 3) ready, unclaimed issues as `queue` does.
  A PR already tried at its current head is not retried, and an unattended
  cycle lists the review queue instead of paying for reviewers again. Each
  cycle ends on `Drive: idle` or `Drive: work remains`, so Claude Code's
  `/goal` drains the backlog and a self-paced `/loop` keeps watching.
  Under Orca, on request, workers run as visible Orca orchestration workers
  that report back, and an Orca automation can schedule the cycle with your
  local plugins loaded. It never
  merges, approves, creates an issue or runs in solo-trunk, and a run nobody
  watches needs the `policy/automation.yml` opt-in, which `drive` now asks for
  and writes. `/steer:work` pre-approves `gh pr view`, `diff` and `comment`
  for it.

- **Changed: `/steer:loop` and its `steer-loop.yml` template are retired;
  `/steer:work drive` replaces them.** The skill scaffolded a cron GitHub
  Actions workflow that went unused, and it could not orchestrate an
  interactive session. Rule 53 now names `drive` as the way to loop, and the
  scheduled path is a cloud scheduled task running `drive` where the org
  delivers steer through server-managed settings. An installed
  `steer-loop.yml` keeps running; `/steer:setup sync` asks whether to keep or
  remove it.

- **Fixed: helper-based skills on Copilot CLI no longer skip their scripts.**
  The cross-tool `.agents/skills/` tree told the agent the installed plugin
  sets `STEER_PLUGIN_ROOT`, but no host exports it to tool shells, so
  `/steer-setup worktrees`, `/steer-sync`, `/steer-next` and the rest reported
  "no local copy" with steer installed. Each such skill now carries a one-line
  probe that resolves the plugin directory - the variable, then the
  `e22-plugins` install under `${COPILOT_HOME:-~/.copilot}/installed-plugins/`,
  then any other install there, then `plugins/steer` in a checkout - and shows
  how to pass the printed path to each helper command. On other hosts, Codex
  included, export the variable as the installed steer directory.

- **Fixed: instruction files that had drifted from each other or from the
  plugin since the last prompt audit.** Rule 53 points ADR ratification at
  the gates rule, not High-risk. The context-hygiene reference now matches
  the review loop's mid-tier reviewers. In an OpenSpec repo, the session
  notice and `/steer:setup` agree with rule 33 on steer's four artifacts, and
  the notice names `spec/app/` too. Recommendations from `/steer:spec` and
  issue reconcile name `/steer:work issues ...`, not an internal skill. Sync
  takes each capability's verbatim files from `CAPABILITIES.md`, so it also
  re-copies `ci-lib.sh` and `spec-questions.sh`. The live-version check uses
  `uvx pip index versions`, which works where `uv pip index` does not. The
  tracker-sync caller lists name the modes that use companion ops. Smaller
  stale facts and dated phrasing are cleared in promote, debug, protect,
  status, STACKS, INVOCATION, COVERAGE and the product `CLAUDE.md` template.

- **Changed: output discipline asks for a one-line update when a long turn
  finishes a phase or changes plan.** "Don't narrate tool calls" kept
  current models silent through long turns; the rule now bans narrating
  each call and pasting its output, and says when an update is wanted. The
  knowledge-work greeting tells the user they can just describe what they
  want, instead of reassuring them about command names, which rule 03 rules
  out.

- **Fixed: `/steer:setup doctor` provisions infra runtimes with
  `mise -C infra install`.** It told the agent to run `cd infra && mise
  install`, the `cd`-prefixed command rule 03 rules out, which costs a
  classifier review in auto mode.


## 7.25.0

- **Fixed: the scaffold no longer allows `Bash(sh *scripts/issue-body.sh*)`.**
  Its leading wildcard also matched `sh -c '<anything>' scripts/issue-body.sh`,
  so any command could run unprompted. No anchored form exists (the plugin
  path is machine-specific), so the entry moves to `permissions.ask`. On
  `/steer:setup sync`, the existing permission-tier dedupe then removes the
  exact copy releases 7.22 to 7.24 put in a repo's `allow`; a hand-edited
  variant is left alone. When `/steer:work` reaches `update-state` through
  `/steer:tracker-sync`, the `issue-body.sh` run now asks first. A new
  `check_standards.py` guard rejects any scaffold `allow` entry that is bare,
  all-wildcard, or has a wildcard before its fixed command tail.
- **Fixed: skills keep a legal path on a host that ships only `skills/`.**
  The Copilot app on a remote host (WSL) has been seen to load steer's
  skills and agents without `scripts/`, `templates/` or `hooks/`, leaving
  every bundled helper and reference doc a skill names missing. The router
  rule now says how to degrade: read a missing file from the public repo's
  `main` branch, treat a missing helper as failed (the skill's no-helper
  path, else its failure path), and never run a helper fetched from a URL. The `tracker-sync`
  `update-state` op gains a no-helper arm that writes the issue body by
  hand under the same fetch-compare-write guard. A standards check pins the
  fallback URL and the no-helper arm (#944).
- **Changed: the skill listing fits a 200K-window session again.** The 29
  `description` + `when_to_use` entries had regrown to 8,220 characters,
  103% of the 8,000 a 200K-context model gets, so Claude Code could drop
  whole descriptions, least-invoked skill first, before any other plugin's
  skills were counted. The listing is back to 7,787 (97%). `work`, `next`,
  `status`, `audit`, `standards` and `setup` lost restatement between the
  two fields and enumerations the skill body carries; every quoted user
  phrasing, guardrail phrase and routing-fixture keyword is kept. No
  description holds a `<placeholder>` or `->` any more: Claude Code shows
  them to the model as `&lt;`, `&gt;`, and the skill body and
  `argument-hint` carry the placeholders (#961).
- **Fixed: the per-call hooks no longer re-probe jq on every field read.**
  The jq probe's cache was set inside each `$(steer_field ...)` subshell and
  died with it, so the Bash and write hooks spawned `jq --version` two or
  three times per call - about 40 ms each where jq is a mise shim. The five
  PreToolUse/PostToolUse hooks now probe once per run, and
  `check-bash-actions.sh` exits before any jq spawn on a command that names
  no `gh`, no `git` + `push` and no MCP tool, taking a plain Bash call from
  about 170 ms to about 10 ms on macOS. The hook suite counts the probes,
  and the latency test now budgets each per-call hook's fast path (1 s by
  default, `STEER_HOOK_CALL_BUDGET_MS`) next to the SessionStart chain
  (#966).
- **Changed: the plugin download no longer carries the hook fixture suite.**
  An install copies the whole plugin directory, and the POSIX-sh hook tests
  (about 328 KB, 9% of the plugin) were in it though no session reads them.
  They now live at the repo root under `tests/hooks/`. The eval suite and
  the mod test stay: `claude plugin eval` and `claude plugin test` refuse
  files outside the plugin directory (#964).
- **Changed: Dependabot now groups security updates too.** A `groups` entry
  without `applies-to` covers version updates only, so each security alert
  opened its own PR and waited for its own review. Every ecosystem block in
  the shipped `dependabot.yml` gains a `security` group
  (`applies-to: security-updates`, minor + patch); a security major still
  arrives alone, so it never holds a grouped bump back from auto-merge. The
  `docker` and `terraform` blocks gain the `minor-and-patch` group they
  lacked, and `docker` scans `/` and `/apps/*`, where the scaffold puts each
  app's `Dockerfile`. `/steer:setup sync` proposes the same edits to an
  existing `dependabot.yml` (MIGRATIONS). The review gate is unchanged: a
  repo whose protection requires a review still approves each grouped PR.
- **Fixed: the merge gate no longer times out on a large Bash command.**
  `check-bash-actions.sh` parsed the command one character at a time, and
  macOS awk copies the whole string on each step, so a 400 KB command took
  10 to 30 s against the hook's 10 s timeout - and a timed-out PreToolUse
  hook lets the command run, `gh pr merge` included. The parser is now
  linear (about 1 s for 400 KB), runs once per call instead of once per
  check, and runs in the C locale, so accented text no longer aborts it.
  Past 512 KiB, on a U+0001 byte, or when the parse fails, the gates match
  the raw command with quotes, backslashes, newlines and `=` opened to
  spaces, so quoted prose counts there too - failing closed. A latency
  test denies eight large command shapes inside half the timeout (#966).
- **Changed: `work`, `protect` and `questions` regain headroom under the
  compaction re-attach cap.** All three rendered at 97-100% of the 20,000 ch
  cap, so the next fix to any of them would have failed `mise run check`.
  Procedure now lives in sibling files read just-in-time, and every
  guardrail stays in `SKILL.md`: `protect` gains `RULESETS.md` (schema 7
  rulesets) and `SOLO-TRUNK.md` (the graduation-signals report), and its
  graduation write steps join `APPLY.md`; `questions` gains `FOLD.md` (step
  6's per-answer mechanics, with the tier gate kept in place); `work`'s
  subcommand table becomes a mode map, and its marker and queue mechanics
  move into `WORK-MARKER.md` and `modes/queue.md`. They now render at
  82-84% of the cap (#967).
- **Added: interviews now hold the human's words to the glossary and the
  code.** `QUESTION-ROUNDS.md` gains a "Language and code" section that every
  interviewing skill inherits (`/steer:spec`, `/steer:questions`,
  `/steer:build`, `/steer:setup` and its `adopt` pass, the ADR stress test,
  `/steer:work issues brainstorm`). The session reads `spec/glossary.md`
  before the first round, then asks, inside the normal rounds and with a
  recommended answer: about a term that conflicts with the glossary, about a
  fuzzy word that needs one canonical term, about a concrete edge case that
  forces the boundary between two concepts, and about a claim the code
  contradicts - phrased as product behavior for a PO. A resolved term is
  written to the glossary in the same turn, in the main product language
  with its English code identifier; renaming code to match stays a
  `/steer:work` change. A new e2e eval, `e2e-glossary-term-challenged`,
  checks that a paid "cart" is challenged against the glossary's Cart.
- **Fixed: the re-listed `frontend-design` plugin follows its upstream move.**
  Anthropic deleted `plugins/frontend-design` from `anthropics/claude-code`
  and develops it in `anthropics/claude-plugins-official`; the marketplace
  pin still resolved, but no newer SHA of the old repo held the path, so the
  plugin could not be updated. The pin now points at the new repo (plugin
  1.1.1), and the design-sources reference describes the reworded skill
  instead of quoting lines it no longer contains.
- **Fixed: the subagent-digest hook's header comment.** It carried a broken
  sentence and claimed a ~60k-character payload; it now reads cleanly and
  points to `check_context_budget.py --report` for the current size. No
  behavior change.

## 7.24.0

- **Changed: `/steer:work` review subagents run on a mid tier, diff-first.**
  A new `steer-pr-reviewer` agent, pinned to Sonnet in Claude Code, runs
  the per-PR reviewer in `review`, every code-gate specialist lens and
  every refute-pass verifier. The plan gate and the code gate's general
  reviewer keep the session model. The reviewers used to be untyped
  subagents that inherited the session model, Fable included. They
  explored the repo with no budget and re-read the whole PR on every
  re-review. The agent reads the diff first, leaves it only to answer a
  question the diff raises, and works to a tool-call budget. A re-review
  reads only the commits since its previous card. In `/usage` the reviewers
  now show under steer, not under `general-purpose`. `REVIEW-LOOP.md` notes
  that the advisor's read of the transcript is never cached, so each call
  costs more as a session grows. `queue` names the worker's agent type, so
  a worker is never a fork.
- **Fixed: `/steer:setup sync` no longer reports `drift-gate` and
  `question-gate` as mis-wired when the mise tasks live outside `mise.toml`.**
  The capability scanner now also reads TOML task includes: any `*.toml`
  under mise's default task dirs (`.mise/tasks/` and the rest), or the files,
  dirs and globs `[task_config] includes` names, which replaces those dirs.
  It reads the files only and still never runs mise. CI may reach a
  stage through a repo script `ci.yml` calls, one hop deep; a stage named
  only in that script's comments does not count. `question-gate` now expects
  `ws:ci:spec` in a workspace: a stock workspace reads wired, and a workspace
  still on the core `ci.yml` reads mis-wired, as `drift-gate` already did.
  `commit-gate` sees a `pre-commit` task defined in an include.
- **Fixed: the version-pin scanner no longer reports pins in git-ignored
  files.** Inside a git work tree `scripts/scan-version-pins.sh` now reads
  only tracked and untracked-but-not-ignored files, so a vendored directory
  such as `.helm-plugins/` drops out once it is in `.gitignore`. Outside git
  it walks the tree as before. Submodule and nested-repo contents are no
  longer scanned. The script is a verbatim copy, so a repo that kept a local
  path skip reads `mis-wired`: move the skipped path into `.gitignore`, then
  let `/steer:setup sync` re-copy the script.
- **Fixed: `/steer:setup sync` skipped the 7.23.0 `actions.lock` migration in
  nearly every repo.** Its precondition listed `*.yml` and `*.yaml` workflows
  with one `ls`, which fails when either glob matches nothing, so a repo with
  no `*.yaml` workflow read as already migrated. The check now uses `find`
  with quoted patterns, which also holds under zsh, whose default `nomatch`
  aborts on an unmatched glob. Repos a 7.23.0 sync already stamped get a
  follow-up migration that applies the same steps when `actions.lock` is
  still missing.
- **Fixed: `ci:iac` never ran yamllint.** The Ansible check ran it only when
  `.yamllint`, `.yamllint.yml` and `.yamllint.yaml` all existed; one config
  now suffices. A migration rewrites the check in repos carrying the older
  script. **Expect the first PR after the sync to fail** if the repo's YAML
  does not pass its own yamllint config: fix the findings or relax the
  config.
- **Fixed: `ci:security` no longer prints Semgrep's matched source into the
  CI log.** Semgrep's text output quotes each matched line, so a
  `generic.secrets` match put the secret in the job log, where GitHub's
  masking misses a long value the output wraps. The stage now writes
  Semgrep's JSON to a temp file outside the workspace, discards its stdout
  and stderr, and prints only each finding's rule id, path and line; it
  still fails on the same findings. Run Semgrep locally to see a match. A
  migration re-takes the Semgrep group in repos carrying the older script,
  and the `security-gate` repair now warns that a CI step writing a
  credential into a tracked file must run after `ci:security`. **If an
  earlier run printed a secret, delete that run's logs and rotate it.**
- **Changed:** version-pin policy floors raised to track upstream end-of-life (automated by `version-policy-refresh.yml`): postgres 14->15. EOL floors only - what to pin (current stable) is still chosen live per the versioning rule; this just stops dead majors.

- **Added: Orca workspaces created from an issue start in `/steer:work`.**
  The `orca.yaml` that `/steer:setup worktrees` installs now carries an
  `issueCommand`. Orca sends it as the agent's first prompt when a
  workspace is created from a linked GitHub issue or PR with an empty
  prompt, so the work is claimed, branched and delivered the steer way
  instead of Orca's generic "Complete <url>". It is a prompt, not a shell
  command, so it works with any agent Orca launches. The worktree scan
  reports a new `issue-command` line (`ok`, `absent`, `custom`), only
  where Orca manages worktrees, and keeps a repo's own prompt. Repos
  without Orca see no change. Adding the key to an existing `orca.yaml`
  makes Orca ask each dev to approve the file once more.
- **Fixed: the status-band mod passes `claude plugin validate --strict` on
  the latest Claude Code.** `register.tsx` no longer indexes the section
  counts with the `language` tab, which has none, and its test supplies the
  `isCollapsed` prop that `AbovePrompt` now requires. No change in behavior.
- **Changed: the code gate's general reviewer and `queue` workers work to a
  budget.** The general reviewer stays a general-purpose subagent on the
  session model, keeping every tool and the standards digest. Its brief now
  asks it to read the diff first, leave the diff only for a question the
  diff raises, and stop at about 80 tool calls, naming what it did not cover.
  The most any general reviewer used in the last 30 days was 78 calls. A
  `queue` worker now stops at about 200 tool calls. It checkpoints its work
  as a draft PR (in solo-trunk, it leaves the work in the checkout) and
  returns a partial card. A fresh worker with the same brief then resumes
  the issue, and a second partial records the issue as blocked, for
  decomposing. Delivered workers used 88-135 calls, so the budget stops
  only a runaway run, such as one rework that used 305 calls and 890k
  tokens of context.
- **Added: `/steer:work` links the issue and its PR to the Orca workspace.**
  Under Orca, `start` attaches the issue URL and `finish` the issue and PR
  URLs to the checkout's workspace with `orca reference add`, so Orca's
  sidebar shows them and `orca reference find <url>` locates the agent on
  an issue. The call targets the workspace by path, so a `queue` worker in
  a nested worktree links its issue to its own entry, never the parent's.
  It is best-effort and never blocks `start` or `finish`; outside Orca
  nothing changes.
- **Added: `/steer:work qa` drives Orca's built-in browser under Orca.**
  The dev watches the QA run in an IDE tab instead of a headless
  Playwright session: `qa` opens one Orca tab on the app, reads the page
  through `orca snapshot`, checks `orca console` and `orca network` for
  errors and failed requests, and closes only that tab. The app's URL
  comes from `orca ports --json`, not from the worktree's port offset.
  Outside Orca, `qa` still picks Playwright.
- **Added: Orca opt-ins for `/steer:work queue` and the code gate.** Under
  Orca, on the dev's request, `queue` gives each issue its own visible
  Orca workspace (`orca worktree create --reference <issue-url> --agent
  claude --prompt "/steer:work #N"`) instead of a subagent. The workspaces
  run in parallel, the dev answers each one's gates in its own chat, and
  the orchestrator verifies the branches and PRs from the tracker.
  Separately, `finish` can add a Codex second opinion to the first round
  of its code gate through Orca orchestration, when asked; it never
  replaces a gate reviewer. Subagents stay the default, as Orca's own
  guidance recommends, and nothing changes outside Orca.

## 7.23.0

- **Changed: shipped workflows reference actions by exact tag, locked in
  `actions.lock`.** GitHub Actions workflow lockfiles (GA 2026-10-28) record the
  commit every `uses:` runs, transitive dependencies included, and the runner
  refuses a locked workflow whose action has no entry. The workflow templates
  drop `@<sha> # vX.Y.Z` for readable `@vX.Y.Z` tags. `/steer:setup` init, adopt
  and sync and `/steer:loop` run the new `scripts/lock-workflows.sh` and commit
  `.github/workflows/actions.lock` with the workflows, or leave the workflows
  out when it cannot run (no `gh`, not signed in). The `ci:hygiene` stage
  checks the lockfile: `gh actions-lock --verify` in CI, an offline coverage
  check locally when the extension is installed. The weekly template refresh
  bumps tags and the pinned `gh-actions-lock` version; Dependabot regenerates a
  consumer's lock entries with each bump. A migration converts existing repos
  and warns when an allowed-actions list holds tag entries, which stop matching
  once a workflow is locked. Checked on a private Team-plan repo.
- **Added: `ci:security` fails on a committed secret.** The stage runs
  gitleaks over every commit reachable from `HEAD` before its Node/Python check, so every repo
  that carries it gets a secret gate, infra included. It reads git history,
  not the working tree: a git-ignored `.env` never fails a local run, and a
  secret committed then deleted still fails. Findings are redacted from the
  log. A deliberate fake secret takes a trailing `gitleaks:allow` comment or
  a `.gitleaks.toml` path allowlist; a rotated secret no longer in the tree
  takes its fingerprint in `.gitleaksignore`. The scaffold `mise.toml` pins `aqua:gitleaks/gitleaks`,
  and a migration adds the pass to repos carrying the older script. **Expect
  the first PR after the sync to fail** if history holds a secret: rotate it,
  then record the fingerprint.
- **Changed: `/steer:setup protect` no longer turns on paid secret scanning
  unasked.** On a private or internal repo, secret scanning and push
  protection need GitHub Secret Protection, billed per active committer, and
  the API enables it with no cost prompt. Verify now reports them as
  `licensed - not enabled` instead of drift there, and apply sends them in
  their own PATCH, proposed only when the dev asks after the cost is named,
  so a plan that rejects them no longer blocks the other repo settings.
- **Fixed: `/steer:setup sync` retires two permission patterns the scaffold
  superseded.** The settings reconcile only adds entries, so repos scaffolded
  before the narrowing kept them forever. The old `Bash(git add*.env*)` deny
  refused every `git add` naming `.env.example`; a migration replaces it with
  the narrow `Bash(git add*.env)`. The old `Bash(git remote:*)` allow let
  `git remote prune`, `set-head`, `set-branches` and `update` run unprompted;
  a migration swaps it for the read-only `-v`, `show` and `get-url` allows.
  Both show a diff before they apply.

## 7.22.0

- **Changed: a release ships from a `release/vX.Y.Z` snapshot, and QA never
  blocks `main`.** `/steer:work promote` cuts the snapshot at the changelog
  cut's merge commit and opens `release/vX.Y.Z -> prod` instead of
  `main -> prod`, so prod gets exactly what QA tested however long QA takes.
  While it is open, the environment `policy/delivery.yml` names in the new
  `release_hold` field (default `non-prod`) runs the release branch, and merges
  into `main` continue without deploying. QA fixes are PRs into the release
  branch and need no changelog fragment. A re-run refreshes the open Release
  PR and never cuts a second release. The `--hotfix` lane now merges `prod`
  back into the open release branch as well as `main`, and keeps the
  approvers `prod` requires instead of a single reviewer.
- **Added: automated merge-backs, a promotion gate, and PO + dev approval on
  `prod`.** After a release or hotfix PR merges into `prod`, the scaffold's
  new `.github/workflows/merge-back.yml` pushes a `merge-back/*` branch at
  prod's tip for `main` (and for an open release branch) and comments a link
  to open the PR, which a dev merges with a merge commit. Under
  `GITHUB_TOKEN` it never opens PRs itself, so "Allow GitHub Actions to create
  and approve pull requests" stays off; a GitHub App token is the opt-in. The
  required `ci` check gains `ci:promotion`: only `release/*` and `hotfix/*`
  may target `prod`, and a release that does not contain `prod` fails, which
  also catches a squashed merge-back. `scripts/release-target.sh` tells a
  product's deploy job which branch the held environment runs.
  `policy/branch-protection.yml` schema 7 asks for two approvals on `prod`, one
  from a PO team and one from a dev team, through a repository ruleset that
  `/steer:setup protect` now verifies and applies, with last-push approval,
  merge commits only, and a ruleset on `release/**`. It also turns linear
  history off on the default branch and allows merge commits, so the
  merge-back lands; features still squash. `/steer:setup sync` carries all of
  it into an installed repo.
- **Fixed: an issue update can no longer write an empty or altered body.**
  The `update-state` protocol in `ISSUE-SCHEMA.md` now fails closed when the
  candidate body is empty or changes any byte outside the managed block and
  the `steer:` markers. The `gh` arm gets a bundled helper,
  `scripts/issue-body.sh`, with `marker-set` and `managed-replace`. It runs the
  whole guarded read-modify-write byte for byte, CRLF bodies and a missing
  final newline included. Agents no longer improvise it in shell, where a
  failed transform once wrote empty bodies to 13 issues. An out-of-enum
  marker value is reported by `triage` and repaired
  only through `/steer:setup sync` or `/steer:work issues reconcile`.
- **Changed: a merged release branch is deleted, and the PO is named as the
  release tester.** `/steer:setup protect` now verifies and applies
  `delete_branch_on_merge` (policy schema 7), so GitHub deletes a merged
  `release/*`, `hotfix/*` or `merge-back/*` branch and a release snapshot lives
  only as long as its Release PR. `/steer:work promote` says the PO tests the
  release on the held environment.
- **Changed: steer follows the current Claude Artifact types, and uses Design
  System Artifacts.** `/steer:reference artifacts` now covers every published
  type. Whiteboard, Sheets, Design and Motion are used on request, each with
  the rule that keeps it a derived view: a Whiteboard is a working surface
  people rearrange, never a record or an ingest channel, and what it settles
  reaches the spine only through the owning skill. The Dashboard type is
  listed as "Data" on current accounts, so a render goes by what the
  `quickstart` result says to start from; a dashboard's page and datasets are
  written to its store, and its attached file is readable by everyone who can
  open it. A new precedence picks the Design System a deck or a mock-up is
  built on: the one the user names, then the product's own (recorded in
  `spec/design/source.md`), then the account default, then the type's own
  look. A hand-written page falls back to the account default before the
  house style. Comments on a published page are feedback, never an
  answer to a human gate.
  `/steer:reference design-sources` now tells a Design Artifact link, which
  Claude reads with the `Artifact` tool and commits before writing a spec
  from it, from a standalone Claude Design URL, which stays human-only while
  that product is retired. It adds the Design System Artifact as a fourth
  origin of `DESIGN.md`: read its README and tokens, distill them into
  `DESIGN.md`, record the link and which side is upstream, and never import
  its preview bundle into product code. `/steer:setup init` and
  `/steer:setup adopt` route a named Design System there. Publishing a repo's
  design system stays the user's to start. The `spec/design/` templates and
  the feature intent's `Design source` block name the new link and extraction
  kinds, and `source.md` gains an optional `Design system` section. No
  migration entry: the reworded template lines are descriptive, the old
  "Download zip" instruction still holds for a standalone URL, and a session
  that records a Design System adds the section to a `source.md` that
  predates it.
- **Changed: a PO can run `/steer:work promote`.** Cutting the release branch
  opens PRs and changes no code, so a dev or the PO runs it; with a PO it
  speaks plainly and drives git itself. The approvals are unchanged.
- **Fixed: a Design System Artifact is never required, and a session that
  cannot read one is never blocked.** `/steer:reference design-sources` told
  a session to read a named Design System with the `Artifact` tool and to
  re-read it when it changed, with no branch for a session that has no such
  tool, an account that lists no Design System type, or a user who cannot
  open the link - the normal case on Copilot, Bedrock, Vertex, Foundry and in
  a zero-data-retention org. It now says so outright: a product needs no
  Design System, nobody is asked for one, and its absence is never a gap or a
  finding. Where a recorded system cannot be read, `DESIGN.md` is the complete
  record to build from and the link is provenance; a system named but not yet
  distilled has its link recorded with `Last read: not yet` and is said so in
  one line, while `DESIGN.md` takes one of its other origins. Such a session
  has no drift to check against the system, and the
  offer to publish a repo's design system is made only where the session's
  own type listing shows a Design System type.
  `/steer:reference artifacts` states that no step of the design-system
  precedence is a prerequisite: with none listed or recorded, a deck or a
  mock-up takes the type's own look and a hand-written page the house
  default, with no question and no note. The `spec/design/source.md` and
  `spec/design/README.md` templates say the `Design system` section is filled
  only where a product has one. No migration entry: the template lines are
  descriptive.
- **Fixed: `/steer:setup sync` brings `spec/design/source.md` up to the
  current template.** The file was outside the template reconciliation list,
  so a repo bootstrapped before the `Design system` section existed never
  gained it and a session had to add it by hand. Sync now reconciles
  `spec/design/source.md` like the other copied-in spec files, where the repo
  has one: additive only, headings and checklist items, nothing filled in.
  The spliced section is optional and stays unfilled; sync never asks about a
  Design System and never flags an empty section.
- **Fixed: a Design System with no `tokens.json` is still used.** Both
  references told a session to read a system's `project/README.md` and
  `project/tokens.json`, and to fall back to the type's own look when a
  system "cannot be read". A system carried over from standalone Claude
  Design keeps its tokens in stylesheets and serves no `tokens.json`, so a
  literal reading dropped an organization's default system. The guidance now
  follows the Design System and Slides types as published: read a system by
  file path only, the README first and whole, then the token files the
  `quickstart` result, the type's instructions or the README name; never its
  page, a file listing or, for a render, its index. A path that is not
  served is skipped and named, and only a system whose README and token
  files all fail is unreadable. `/steer:reference artifacts` leaves the
  install to each type's own instructions, re-reads a default system's README
  by path when the `quickstart` result clipped it, and says that a conflict
  inside a system, or between it and the ASCII rule, is named in one line
  rather than settled silently.
  `/steer:reference design-sources` adds, for distilling
  into `DESIGN.md`: record every theme, keep the system's values exact and
  turn a failing contrast pair or a self-contradiction into an open
  question, treat a pipeline-republished system as code-upstream, ask which
  side leads when neither is declared, and never start a carried-over
  system's pending clean-up as a side effect.
- **Fixed: `ci:promotion` no longer fails a repo that does not promote through
  `prod`.** The core `ci.yml` and `mise.toml` call `scripts/ci-promotion.sh` on
  every repo, but the scaffold installed it only under
  `production_gate: prod-branch-pr`, so any other gate got a required `ci`
  check that failed on a missing file. The script is now core for every
  profile except `workspace`, like the other `ci-*.sh` stages, and it still
  no-ops off a PR into `prod`. The `promotion-gate` capability is `n/a` only
  in a workspace, so `/steer:setup sync` restores a missing script on any
  gate; merge-back and the release hold stay `prod-branch-pr` only.

## 7.21.0

- **Fixed: the merge gate and trunk-push ask no longer miss common
  spellings.** The merge gate now denies `gh pr -R <repo> merge`, a `gh`
  called by path or as `\gh`, `bash -c` / `sh -c` / `eval` wrappers, and a
  `$(...)` or backtick inside double quotes. An apostrophe in a comment, a
  heredoc body or an unterminated quote no longer hides a merge that follows
  it; comments and heredoc bodies are read as data. The solo-trunk push ask
  now matches past git global options (`-c k=v`, `--no-pager`), a path to
  `git`, and a subshell, and a commit message that mentions "git push" no
  longer spends the once-per-session ask. The stacked-PR ask reads `-B` only
  from the `gh pr create|edit` segment, so `git checkout -B x && gh pr
  create` no longer asks. One `steer:allow-pin` marker now exempts only its
  own line, matching the CI scanner, and hook messages drop control bytes
  that made their JSON invalid.
- **Fixed: scaffolded CI stages and the scaffold reconcile.** `ci:coverage`
  now fails in a Node monorepo: per-package lcov paths are rebased onto the
  package before diff-cover reads them, where before no changed line ever
  matched and the gate always passed. `ci:changelog` no longer counts an
  exempt file with a non-ASCII name (git quoted it) as shipping code, and
  passes a PR that Dependabot both opened and pushed, so
  `dependabot-auto-merge` can run;
  `/steer:setup sync` migrates existing repos. `scaffold_reconcile.py` puts
  template lines before a repo's own in `.gitattributes`, so its `eol`
  rules keep winning, and reports a `!` re-include an existing directory
  ignore would cancel instead of appending it. `scan-capabilities.sh`
  reports `drift-gate` wired only when every stage `ci.yml` runs has its
  task and script, treats a set `core.hooksPath` as owning the commit gate,
  and reads `.changes/unreleased` from the scanned repo, not the caller's
  directory.
- **Fixed: a workspace's CI and commit hook ran tasks it never defines.** The
  `workspace` profile's `mise.toml` is all `ws:`-prefixed, yet it got the core
  `ci.yml` and a hook calling `mise run pre-commit`, so the required `ci`
  check failed on every PR and every commit aborted. A workspace now installs
  `ci-workspace.yml` as its `ci.yml` - hygiene plus the open-question
  contract across the product spine, and the same Dependabot auto-merge job -
  backed by new `ws:ci:hygiene`, `ws:ci:spec`, `ws:pre-commit`, `ws:check`
  and `ws:ci` tasks, and init wires the hook to `ws:pre-commit`. The code
  stages stay with the members. `/steer:setup sync` reports a workspace
  still on the core workflow or hook as `mis-wired` and migrates it.
- **Fixed: three places where skill prose sent you somewhere it could not
  go.** The audit, adopt, intake and roadmap skills named
  `/steer:issues publish-audit` / `publish-drift` / `publish-adoption` as the
  filing step, a command a user cannot type; they now name
  `/steer:work issues publish-*`. `/steer:audit` gained an advisory-mode
  section: in a repo declared `STEER_MODE=advisory` it no longer redirects
  to `/steer:setup adopt`, offers no `AUDIT-REPORT.md` / `DRIFT-REPORT.md`
  in the tree, and routes nothing to `/steer:work` or the tracker. And
  `/steer:spec validate` now reports what the `ci:spec` gate fails as an
  error - a bare `- [ ]` open question, and a blocking question open at any
  gate its feature has passed (every gate once `live`) - instead of a
  warning or a narrower check.
- **Fixed: `steer:allow-comments` now works in SQL and Lua files.** The
  comment-density notice recognised the waiver only in a `#` or `//`
  comment, so a `.sql` or `.lua` file, whose only comment syntax is `--`,
  could not record it. A `-- steer:allow-comments <reason>` line now
  silences the notice, and like the other markers it no longer counts
  toward the file's comment ratio.
- **Fixed: Copilot's infra instructions now say they apply only to the e22
  org pack.** `.github/instructions/infra.instructions.md` dropped the org
  pack note, assuming its `applyTo` glob covered the whole scope. The glob
  covers only the IaC half of rule 12's scope, so Copilot handed the e22
  infra stack to infra repos on any other pack. The file now carries the
  same "Applies only to a repo on the e22 org pack" note the flat
  instructions use, and the Copilot check fails when a path-scoped rule
  leaves a scope arm unstated.
- **Changed: the plugin manifest now names steer's own privacy policy.**
  steer connects to the remote GitHub and Context7 MCP servers, and plugin
  validation flagged the manifest for declaring no privacy policy URL.
  `plugin.json` now sets `privacyPolicyUrl` to
  `https://ai.element-22.com/privacy/`, a plugin-specific policy stating
  that steer collects nothing, what the two MCP servers receive, and that
  `/steer:report` files scrubbed defect reports as public issues upstream.
- **Fixed: two checks that claimed more than they checked.**
  `scan-capabilities.sh` now reads a `ci.yml` stage run with flags
  (`mise run --skip-deps ci:coverage`), so a repo missing that task scans
  `drift-gate` as `mis-wired` instead of `present-wired`.
  `/steer:spec validate` now errors on everything `ci:spec` fails: a
  question missing `status:`, an open one missing `impact:`, and an unknown
  `required_before:`. `--all` also sweeps `spec/PRODUCTIONIZATION.md`.

## 7.20.0

- **Added: GitHub native stacked PRs.** A new `/steer:reference stacks`
  topic covers `gh stack` and the stack object: a stack number is never
  an issue or PR number, how to resolve one read-only, how stacks merge
  (bottom-up) and rebase, and what steer never runs. Rule 45
  points to it, and `/steer:work review` checks whether a stacked PR is
  in a native stack, then judges its readiness across the whole stack
  and leaves restructuring to the author (#865).
- **Fixed: `gh stack merge` got past the merge gate.** It merges every
  stacked PR up to the one named, and `check-bash-actions.sh` now
  denies it, also in its `gh extension exec stack` form. It also
  denies `gh pr merge` followed directly by `;`, `&`, `|` or `)`
  (`gh pr merge;...`, `(gh pr merge)`), which used to slip past. A wrapper
  made with `gh stack alias` is not caught, so the stacks reference
  says not to install one. The stacked-PR gate also asks on
  `gh stack link`, and no longer fires on a PR body that only mentions
  `gh stack submit`.
- **Changed: `/steer:work` runs several issues as a queue without being
  asked.** An implement ask naming two or more issues - "fix #12 and #15",
  `/steer:work #12 #15`, `start #12 #15` - now enters `queue` automatically,
  announced in one line, with `--reviewed` carried over: one fresh worker per
  issue, each ending at its own draft PR. Before, `queue` ran only when named,
  and a multi-issue ask was delivered by hand in one session. Asking for the
  issues combined in one branch, or issues that cannot be separated without an
  invalid intermediate state, still deliver together; `status #A #B` stays a
  read-only report. One shift: an issue that merely depends on another in
  the list was combined into one branch before; the queue's triage now sets
  it aside, pointing at a stacked or `batch/*` branch.
- **Fixed: `/steer:setup sync` no longer leaves a `workflow_call` caller of
  `ci.yml` failing at startup.** The `dependabot-auto-merge` job declares
  `contents: write` and `pull-requests: write`, and GitHub refuses to start
  a workflow that calls `ci.yml` with a narrower grant, even when the job's
  `if` would skip it. A repo whose `ci.yml` was also a reusable workflow
  kept passing PR CI while every scheduled or push caller run failed. The
  capability scan now reports dependency-automation as mis-wired while any
  in-repo caller lacks those scopes. Sync proposes adding them to the
  calling job, on top of its current grant. The scaffold manifest applies
  the same rule to adopt and template reconciliation, and the `ci.yml`
  template warns in its `on:` block. Tracked as issue #864.
- **Fixed: a `/steer:work --hotfix` no longer ships unreleased work to
  production.** The lane named a `hotfix/<n>-slug` branch but not its base, so
  a fix cut from `main` carried every unreleased commit through the `prod`
  gate. Under `production_gate: prod-branch-pr` the branch is now cut from
  `prod` and its PR targets `prod`, carrying its own patch cut (`changie batch
  patch`), and the mandatory follow-up back-ports it to `main` through a
  cherry-picked PR. `/steer:work promote` stops while a hotfix version on
  `prod` is missing from `main`. The scaffold `ci:changelog` gate passes a PR
  that adds a released version file (`.changes/*.md`), whose fragments that
  cut consumed; `/steer:setup sync` carries the change into an installed
  `scripts/ci-changelog.sh`.
- **Changed: `/steer:work finish` opens the PR ready when its code gate
  comes back clean.** Since #834 every PR `finish` opened was a draft its
  author had to mark ready before CI ran. Now the PR opens ready, and
  `finish` watches its CI to conclusion, when nothing in it needs the
  author's reading first, across the whole PR: no round of the code gate
  left a high finding open (a Trivial change, which skips the gate,
  qualifies), no medium finding or design question went under
  *Notes for the reviewer*, no drift class is flagged, and no question
  awaits its owner's confirmation. Anything else still opens as a draft. A
  later `finish` that comes back clean readies its earlier draft; a ready PR
  is never moved back to draft. Every reviewer and the refute pass now
  report back before anything is pushed. Always a draft: a PR opened
  without `gh` (its CI cannot be watched) and every autonomous loop PR. `queue` workers follow the same rule, and
  the queue's verification accepts a ready PR whose checks are green, none
  skipped. Rules `45-delivery` and `50-done`, the `/steer:work`,
  `/steer:next` and `/steer:work issues` next-action rows, and the docs
  describe both paths.
- **Changed: every profile versions with semver.** An `app` or `service` used
  to cut its release as the ship date (`changie batch $(date +%Y.%-m.%-d)`),
  which a same-day production hotfix could not follow without colliding.
  `/steer:work promote` now cuts `changie batch auto` for every profile - the
  pending fragments' kinds pick the bump, `changie batch major` for a breaking
  change - and titles the promotion PR `Release v<version>`; a hotfix cuts
  `changie batch patch` in its own PR. A repo that already cut date versions
  keeps going from its last one, which is valid semver: nothing to migrate.
- **Added: every production release is tagged and published automatically.**
  A new scaffold workflow, `.github/workflows/release.yml`, fires when a push
  adds a changelog version file to the branch production runs from - `prod`
  under `production_gate: prod-branch-pr`, else `main` - and tags that commit
  `vX.Y.Z` and publishes a GitHub Release with the version's changelog entries
  followed by GitHub's generated PR list. A promotion and a hotfix both
  publish this way; a version already released is skipped. It needs only
  `GITHUB_TOKEN`, so it works on any GitHub plan. `/steer:setup init` and
  `adopt` install it, and `/steer:setup sync` proposes it to existing repos
  (capability `release-publish`).
- **Added: a `ci:security` stage blocks high and critical findings.** The
  required `ci` check gains `scripts/ci-security.sh`: Trivy fails on a high or
  critical CVE with a fix available in a production dependency
  (`pnpm-lock.yaml`, `uv.lock`), and Semgrep fails on a `p/default` finding at
  `ERROR` severity. A waiver goes in `.trivyignore.yaml` with a `statement`
  and an `expired_at` date, or as `# nosemgrep: <rule-id>` with a
  why-comment, so the exceptions register is reviewed in PRs and expires on
  its own. Both tools are pinned through mise and need no account, so the
  stage runs on any GitHub plan; it no-ops without a Node or Python stack.
  `/steer:setup sync` proposes it to existing repos (capability
  `security-gate`). **Expect the first PR after the sync to fail** if the
  repo already carries a high finding - that is the gate working: fix it or
  record a waiver.

## 7.19.0

- **Changed: the review fix loop keeps going while it converges.** The
  plan gate and the `/steer:work finish` code gate stopped after 2 rounds,
  even when round 2 was still cutting the confirmed high findings. Now a
  round with no high finding ends the loop, another round runs only while
  that count strictly drops from the round before, and the hard cap is 4
  rounds (`REVIEW-LOOP.md` section 2). A round that finds as many or more
  stops it as churn. `/steer:work queue` and the `/steer:loop` workflow
  template follow the same rule.
- **Changed: High-risk work gets the plan gate without `--reviewed`.**
  `/steer:work start` now classifies the change, and one in a High-risk
  area runs the independent plan review before any code, as if
  `--reviewed` were passed (`--hotfix` excepted). The plan sign-off is
  the dev scoping High-risk work already required, asked against the
  vetted plan when the dev is in the session; with no dev present, scope
  recorded on the issue stands in, and without it the work stops and asks
  for scope on the issue. Pre-production work skips the sign-off.
- **Fixed: the gates reference names the dev as the High-risk plan
  sign-off decider.** `/steer:reference gates` still said the plan
  sign-off is decided by whoever asked for the work, even on the new
  High-risk `start` path, where `/steer:work` asks it of the dev as rule
  `60-high-risk`'s scoping.

## 7.18.1

- **Fixed: `/steer:work review` presents a high-risk PR in one pass.** The
  `Look` bucket's "walk the human through it line by line" was read as an
  interactive tour: one PR split into file groups ("part 1 of 6"), with a
  decision asked per part and a wait for "next" between them. A `Look` PR
  now gets one message - the full card with findings ranked across every
  file - and one decision on the whole PR. Line-by-line still describes
  how thoroughly the reviewer reads.
- **Fixed: `/steer:work review` takes `Look` PRs after the batch.** The
  one-pass `Look` instruction sat before the `Ready` / `Changes` approval
  question, so read in order it put each `Look` decision first,
  contradicting "after the batch". It now closes step 4: batch approvals
  first, then each `Look` PR presented whole.

## 7.18.0

- **Added: `/steer:spec adr` grounds a draft before asking anyone to ratify
  it.** Between drafting and the ratification prompt, the skill searches
  for every place a setting, secret, role or env var the decision changes
  is set or read, and makes the Decision name each one. It also checks
  every path and identifier the draft cites, and replaces a citation of a
  superseded or deprecated ADR with its successor. A decision in a
  high-risk area also gets one question round with the dev on invariants,
  fail-at-boot validation, grant completeness and who else can reach what
  it restricts - a draft written during setup or a build included; with
  no dev in the session, those questions are recorded as open in the ADR.
  The ratification prompt then says what grounding verified, corrected
  and could not check.
- **Added: `/steer:spec clarify` gets a fresh reader before an intent goes
  for approval.** After the gap sweep, one subagent that never saw the
  conversation reads only the draft intent, its contract and the spine
  files they link to. It paraphrases what the draft proposes and what it
  assumes already exists, then flags undefined product terms, unstated
  dependencies and acceptance criteria two readers would test
  differently. A wrong paraphrase is the headline finding, and the PO
  sees the paraphrase in the approval prompt.
- **Changed: the `--reviewed` plan gate runs three named passes, and a
  reviewer that never reports is no longer read as clean.** The plan
  reviewer now gets read access to the repo and checks what the plan
  misses, searches for an existing helper, module or dependency before
  accepting a new one, and flags every design choice or touched file the
  plan leaves to implementation - a choice made mid-implementation is one
  nobody reviewed. The plan names its files and design choices. Across
  the review loop and `/steer:audit`, a reviewer or verifier that errors,
  times out or returns nothing is retried once, then reported `not run`
  instead of counting as zero findings.
- **Changed: `REVIEW-LOOP.md` now covers the author's side of every
  review.** A confirmed code-gate finding and a high-severity plan-gate
  finding are always fixed. Any other finding gets one answer: fix it,
  contest it only with evidence the reviewer could have read, record a
  decision the conversation made but the spine lacks, or decline it if
  it is low. A gap a fresh reader could not follow is never contested.

## 7.17.0

- **Fixed: the intent template no longer says only `/steer:spec approve`
  fills the sign-off.** The `> Approved by:` / `> Approved at:` placeholders
  in `feature-intent.md`, and approve mode's ownership note, now name the
  one other write: `/steer:setup adopt` recording a feature already
  released as `live`, `Approved by: as-built`, with no `approved` step - as
  `ENUMS.md` already described.
- **Changed: adoption no longer asks the PO to approve shipped features.**
  `/steer:setup adopt` asks once whether the app is deployed with real
  users. A feature that already works there is written `Status: live`,
  `Approved by: as-built`, so it no longer waits on `/steer:spec approve` -
  shipped behavior has no scope left to approve, and the adoption PR review
  confirms the extraction. A feature on an undeployed app, one that is
  half-built or looks dead, or one with an open blocking question stays
  `draft` and keeps the PO approval gate. `/steer:status feature` labels an
  as-built intent's sign-off as released before adoption instead of
  missing.
- **Fixed: one TypeScript language server per scaffolded repo.** The
  scaffold's `.claude/settings.json` enabled
  `typescript-lsp@claude-plugins-official` next to steer's own `typescript`
  server, which claims the same extensions, so one of the two never started
  and registration order decided which. The scaffold no longer enables it;
  a `MIGRATIONS.md` entry has `/steer:setup sync` propose removing it from
  repos scaffolded earlier. Steer's `typescript` and `python` servers are
  unchanged and still need their binaries on `PATH`.
- **Added: `/steer:work debug` - root cause before the fix.** A defect now
  follows one procedure (`skills/work/modes/debug.md`): reproduce, trace back
  to where the bad value is produced, test one hypothesis at a time, state
  the causal chain with `file:line` before touching product code, then fix
  test-first at the source. Three refuted hypotheses or failed fixes stop the
  loop and go to the dev as a design question. `start`, `resume`, `finish`'s
  red-build fix and `--hotfix` follow it whenever the work is a defect;
  `debug <symptom>` with no fix asked is diagnosis only and needs no issue.
  Adapted from obra/superpowers `systematic-debugging` and Compound
  Engineering's `ce-debug` (both MIT); the prose is steer's own. A routing
  case `routes-root-cause-to-work` covers the new mode.
- **Added: `/steer:work qa` - diff-scoped browser QA before review.** An
  opt-in mode (`skills/work/modes/qa.md`) that maps the user flows the
  branch diff touches, adds the touched feature's acceptance criteria, and
  drives them in a real browser on a fresh local stack, edges included.
  Breakage this diff introduced is fixed through `debug` (cause, regression
  test, fix at the source); anything larger or pre-existing becomes a
  separate linked issue; the findings land in the PR's *Notes for the
  reviewer*. It reuses the walkthrough tool table (Playwright CLI with a
  shell, Playwright MCP without), commits no QA script, and never runs on
  its own: `finish` suggests it when the diff touches UI paths. Adapted
  from Compound Engineering's `ce-dogfood` (EveryInc, MIT); the procedure
  is steer's own.
- **Fixed: the hook scripts now pass `shfmt`, which gates them like every
  other shell script.** Six scripts under `hooks/` are reformatted (tabs,
  unindented `case` arms) with no behavior change, and the exemption that
  kept `shfmt` advisory for `hooks/` is removed from pre-commit and
  `mise run shell`.

## 7.16.0

- **Added: English is the repo language, with a declared main product
  language.** Rule 85 now says code, identifiers, file and directory names,
  comments, commits, PR text, specs, ADRs and docs are written in English
  whatever language the user speaks, one language per artifact. The main
  product language the product `CLAUDE.md` declares (English by default)
  is the source of user-facing information (UI strings, the app guide's
  user-facing pages, release notes) and of `spec/glossary.md`, whose terms
  each name their English code identifier; other locales are translations
  of it. Chat follows the user. The scaffold `CLAUDE.template.md` gains
  `**Main product language:**` and `**Other locales:**` lines under
  Product, with a `<!-- steer:product-language=en -->` marker the status
  band reads: it shows `lang: <code>`, or **set language** where no marker
  is declared, and a press opens a language selector whose choices fill an
  ask in the prompt without submitting. The glossary template gains a
  `(code: ...)` slot per term, and `/steer:reference conventions` carries
  the full guidance, including i18n message files and how a
  non-English-reading PO's spec artifacts opt into the main product
  language.
- **Added: `/steer:work queue #A #B ...` works through a list of issues one
  after another.** `/steer:work` already said several issues get one branch
  and PR each, but not how to deliver them in one run. `queue` triages the
  list first - an issue claimed by someone else, not ready, High-risk with no
  agreed scope, or dependent on another queued issue is set aside with its
  reason. Each remaining issue goes to a fresh worker - in its own worktree
  under PR flow, one at a time in the main checkout under solo trunk - which
  loads the rules and runs the normal `start` -> `finish` flow, local gates
  and code gate included. Unlike a single `/steer:work`, every
  non-Trivial issue also gets the independent plan review by default, since
  nobody watches each one start; `--reviewed` adds your sign-off on each plan,
  and a plan whose serious findings will not resolve comes back to you
  instead of being built. The session checks every reported PR instead
  of trusting the report, relays human gates to you in-session, records a
  blocked issue and moves on, and stops early only on a failure that would hit
  every issue. Under PR flow it ends at draft PRs and points at
  `/steer:work review --mine`; it never merges or readies a PR (#844).
- **Fixed: closed work no longer shows as a resumable claim.** Nothing
  removed a `spec/.work/` marker, so the Work claims pane offered
  `[ resume ]` on every issue ever worked. `/steer:work` `start`, `resume`
  and `finish` now read every marker's issue through tracker-sync and delete
  the markers of closed issues; `status` reports them. The status band and
  Work claims pane also leave out a marker whose branch exists neither
  locally nor on a remote, or whose pushed upstream is gone, and the
  workspace snapshot `/steer:next` reads tags it `(stale: branch gone)`.
  (#847)

## 7.15.0

- **Fixed: volumes left by deleted Claude Code worktrees are now reported.**
  Claude Code removes the worktrees it creates itself, and `WorktreeRemove`
  fires only for worktrees a `WorktreeCreate` hook created, so steer's
  `docker:clean` teardown never ran for `claude --worktree`,
  `EnterWorktree` or `isolation: worktree` and their volumes were orphaned.
  A new session check in the primary checkout now names the Compose stacks
  deleted worktrees left behind, including ones where only volumes remain,
  and points to `/steer:setup worktrees`, which removes them on a yes. The
  worktrees scan reports Claude Code worktrees as `teardown swept` instead
  of `hooked`, and the `WorktreeRemove` hook stays registered for repos
  whose worktrees another tool's `WorktreeCreate` hook makes.
- **Fixed: commit autonomy now states that it overrides the harness
  default.** The Claude Code CLI and web system prompts say to commit,
  push or open a PR only when asked, which contradicted rule
  `45-delivery`, and sessions resolved the two inconsistently. The rule
  now says it deliberately overrides that surface default, and the
  scaffold's `CLAUDE.md` `## Delivery mode` section carries the same line,
  where the harness treats it as overriding its defaults. Repos adopted
  earlier get the rule line; the `CLAUDE.md` line reaches new scaffolds.
- **Fixed: a team's `AGENTS.md` keeps reaching Claude Code after
  adoption.** Claude Code now reads `AGENTS.md` natively, but only when
  no `CLAUDE.md` exists, so the `CLAUDE.md` that `/steer:setup adopt`
  creates silenced a team's existing file. When `AGENTS.md` has content
  outside steer's block, init and adopt now end `CLAUDE.md` with an
  `@AGENTS.md` import, and a new `agents-md-imported` capability makes
  `/steer:setup sync` propose it for repos adopted earlier. The
  `AGENTS.md` pointer block now tells any agent whose context already
  holds the injected standards not to read
  `.github/copilot-instructions.md` again, and to invoke `/steer:<skill>`
  where it exists rather than opening the `.agents/skills/` copy; sync
  refreshes the block in place.
- **Fixed: stale facts and dated phrasing across the prompt surface.** A
  prompt audit against Claude Opus 5.5 found little old-model prompting but
  many references the plugin's own refactors had left behind. `intake`,
  `roadmap` and `questions bundle` now test for a spine by `spec/.version`
  like the rest of the skills, not by a bare `spec/`; `init` drops
  `compose.yaml` only for `infra`, `library` and `cli` repos, matching the
  scaffold manifest; the Stop hook's hotfix notice cites rule `61`, not a
  rule `62` that does not exist; and pointers to rules folded away in 7.0
  (`living-docs`, `drift-gates`, `user-facing-copy`, `95-not-the-gate`,
  Coverage, layout, housekeeping) now name their current homes. The retired
  Copilot CLI "silent allow" premise, the retired comment-density block
  tier, a pinned model ID in the triage example, eval-run and version
  archaeology, and "now / no longer / today's behaviour" phrasing are gone.
  The template-drift notice no longer tells the agent to drop everything
  before it, and the subagent digest no longer carries an unexpanded
  `${CLAUDE_PLUGIN_ROOT}`.
- **Changed: the always-on Spec workflow rule is 40% shorter.** Rule
  `30-spec` drops from 5,524 to 3,307 characters, the first slice of the
  always-on rule triage. Its triggers, durable-decision capture,
  living-documentation routing, history entries and the internal-ids ban
  stay injected (and in the Copilot instructions). Detail already carried
  elsewhere leaves the rule: the full routing table and the polyrepo
  member destinations live in `/steer:reference traceability` and
  `/steer:reference polyrepo`, design-export handling in
  `/steer:reference design-sources`, and the members' own session note
  already names the workspace spine. Skills that cited the rule for a
  member's history entry now cite `/steer:reference polyrepo`.
- **Changed: the always-on delivery rule is 40% shorter.** Rule
  `45-delivery` drops from 5,208 to 3,209 characters, the second slice of
  the always-on rule triage. Commit autonomy, the two delivery modes, the
  merge and deploy gate, the deployment baselines and the worktree
  service and trust rules stay injected (and in the Copilot instructions).
  Detail carried elsewhere leaves the rule: the stacked-PR rationale is in
  the stacked-PR hook's prompt, the solo-trunk graduation gate in
  `/steer:reference gates`, the delivery model and worktree mechanics in
  `/steer:reference conventions`, and deploy-pipeline scoping in the
  High-risk areas rule. The conventions reference now carries the
  empty-`observability` flag the rule used to state.
- **Changed: the `spec`, `work` and `setup` skill listings are much
  shorter.** Their `description` + `when_to_use` drop from 1,365 / 1,417 /
  1,140 to 850 / 741 / 788 characters as rendered, taking steer's whole
  skill listing from 13,329 to 11,786 characters. Every mode keeps a
  trigger phrase, and every routing fixture signal and guardrail stays
  (`--hotfix` is still "never ordinary urgent work"); restated detail now
  lives only in the skill bodies. On a 200K-context model the listing is
  still over Claude Code's 8,000-character budget, so the harness keeps
  dropping the least-used descriptions there; this is the first step of
  #788.
- **Added: a scaffold `REVIEW.md`, so automated PR reviews rank findings
  by the standards.** Claude Code Review and Copilot code review both read
  `REVIEW.md` but never receive the SessionStart rules. The new file
  calibrates them: a bug fix with no regression test, a behavior change
  without its contract update, an unflagged drift class, an unscoped
  high-risk change, a committed secret or an unjustified
  `steer:allow-pin` is Important; style is Nit at most, capped at five;
  generated files and what CI already checks are not reported. It names
  `.github/copilot-instructions.md` for the standards in prose rather
  than as an `@` include, which Code Review skips for a subdirectory
  path. `/steer:setup init` and `/steer:setup adopt` install it, and a
  new `review-calibration` capability makes `/steer:setup sync` create it
  in repos adopted earlier. Claude Code Review needs a Team or Enterprise
  plan and honors the file's exclusions and Nit cap only from a protected
  default branch; Copilot code review reads it from the PR's head branch.
- **Changed: the always-on stack and commands rules are 43% shorter.**
  Rules `10-stack` and `15-commands` drop from 5,001 to 2,856 characters
  together, the third slice of the always-on rule triage. The default
  stack, its ADR triggers, the `context7` version check, the local-services
  rules a reviewer can check in a diff, the deployed secret-store default,
  the patterns' default-stack instances and the setup / develop / test
  commands stay injected (and in the Copilot instructions). Detail the
  conventions reference already carries leaves the rules: VS Code and WSL2
  setup, the Secrets Manager exception, the dependency auto-install
  mechanics and the PATH-shadowing diagnosis. The conventions reference
  now also says to confirm each app's deploy target and that CI builds an
  app's `Dockerfile` when present.
- **Changed: the 21 internal skills list in one line each.** Each entry is
  now a one-line purpose plus the door that reaches it (`Reached via
  /steer:setup adopt.`), keeping a guardrail only where no other entry
  carries it. Internal entries drop from 7,095 to 3,207 characters and
  steer's whole skill listing from 11,786 to 7,898 - under Claude Code's
  8,000-character budget on a 200K-context model when steer is the only
  plugin, so the harness no longer drops the internal skills' descriptions
  there. Every routing fixture signal stays; mode detail lives in the
  doors' listings and the skill bodies. Second step of #788.
- **Changed: the always-on gates rule is 22% shorter.** Rule `61-gates`
  drops from 2,586 to 2,027 characters, the fourth slice of the always-on
  rule triage. The three promptable gates and their commands, the
  Approve / Reject / Decide later prompt with its no-ambient-agreement
  rule, the recording duty, the never-promptable list (verbatim) and the
  hotfix lane's opening condition and follow-up stay injected (and in the
  Copilot instructions). The rationale for recording self-ratification and
  the hotfix lane's single-reviewer and deploy-permission detail leave the
  rule; `/steer:reference gates` and `/steer:work --hotfix` already carry
  them.
- **Changed: the always-on output rule is 16% shorter.** Rule `03-output`
  drops from 3,527 to 2,980 characters, the fifth slice of the always-on
  rule triage. The response shape, the no-closing-offer rule, the
  never-echo-machinery rule with its attribution exception, the formatting
  rules and the whole Code comments section stay injected (and in the
  Copilot instructions). Rhetoric and the compact-contract-blocks bullet
  leave the rule: the next-actions block, the end-of-session checklist and
  the gate prompt keep the shapes their own rules and references set.
- **Changed: the bundled GitHub MCP server exposes a narrow toolset.** The
  plugin's MCP config (`.claude-plugin/mcp.json`) now sends
  `X-MCP-Toolsets: context,issues`, which cuts the server from 49 tools to
  17: every issue tool steer calls, `get_me`, and the three pull-request
  tools `/steer:work finish` falls back to. Fewer tool definitions keep
  tool selection sharp. Steer itself loses nothing, since repositories,
  workflow runs and the rest of the pull-request surface already go
  through `gh`, but a session whose only GitHub MCP server is steer's no
  longer has MCP tools for them; add your own server in a project or user
  `.mcp.json` to get them back. The scaffold's `.vscode/mcp.json` carries
  the same headers. `/steer:setup sync` never rewrites `.vscode/`, so an
  existing repo keeps the full toolset in VS Code until it merges the
  header by hand.
- **Changed: `/steer:work finish` now runs an independent code review
  before the first push.** On every Behavioral or High-risk change, a fresh
  read-only reviewer subagent reviews the branch after the local gates are
  green. High-severity findings are fixed, the local gates re-run, and the
  branch re-reviewed, capped at 2 rounds. Medium findings left open and
  design questions go under the PR's *Notes for the reviewer*, with the
  decision taken. Trivial changes skip the gate; a `--hotfix` always
  runs it, an incident fix being High-risk whatever its size. Before
  this, the code gate ran only under `--reviewed`, so a High-risk PR got
  no independent review unless the dev opted in. `--reviewed` now adds
  only the plan gate and the plan sign-off.
- **Changed: the code-gate rubric reads the repo, not just the diff.**
  `REVIEW-LOOP.md` section 4 now defines five passes:
  - correctness and fidelity to the requirement;
  - other instances of the bug fixed or pattern changed;
  - consistency with sibling files (pins, lockfiles, shared config);
  - risk the change introduces;
  - completeness of the docs the diff touched.
  It reports design questions apart from findings. `/steer:work review`
  hands its reviewers the same rubric, so the author's gate runs the
  review the human's agent will run. These passes target what a
  diff-only `/code-review` misses: an unfixed sibling module, a missing
  lockfile, a half-updated doc. Where `/code-review` is available it
  still runs alongside, for correctness depth.
- **Changed: the autonomous loop reviews with the same code gate.** Rule
  `53-autonomous-loops`, `/steer:loop` and the scaffolded `steer-loop.yml`
  prompt route the loop's independent review through the code gate and
  its rubric instead of `steer-reviewer`, which has no git and cannot
  read a diff. The draft PR now carries the review's open findings and
  design questions. `/steer:loop verify` flags an installed prompt that
  still names `steer-reviewer` and offers to re-scaffold it.
- **Added: guidance on how Claude Code's native delivery features fit the
  standards.** `/steer:reference conventions` gains a section that
  `/steer:work` and `/steer:setup worktrees` point to. `/batch` takes one
  umbrella issue, and each unit PRs into a `batch/<slug>` branch with
  `Refs #N`. `/autofix-pr` fits pr-flow and should be told to leave drift
  flags to the human reviewer. Plan mode is an acceptable plan for a
  Behavioral change, and `plansDirectory` stays unset (or points at a
  git-ignored path) so plan files never become a second source of truth.
  `claude --worktree "#<n>"` takes a pull request, not an issue, and
  `/steer:work start` still cuts the `issue/<n>-<slug>` branch inside
  any worktree.
- **Added: `/steer:loop` can hand over a cloud scheduled task instead of
  the Actions workflow.** The GitHub Actions workflow stays the default:
  it needs no Claude plan, works for every client, and lives in the repo.
  A Claude Code cloud scheduled task (`/schedule`, formerly routines) is
  offered only where the org delivers steer through server-managed
  settings, because a cloud session installs neither the repo's
  `enabledPlugins` nor local plugins and would otherwise run with no
  rules, skills or hooks. On that path the skill takes the same opt-in,
  hands the dev the template's prompt to create the task themselves,
  requires branch protection the dev's identity cannot bypass, and
  records the task in `/spec/history/`. Rule `53-autonomous-loops` now
  uses the current name.
- **Fixed: GitHub MCP pre-approvals now match steer's own server.** The
  plugin's bundled GitHub server surfaces its tools as
  `mcp__plugin_steer_github__<tool>`, but `/steer:tracker-sync`,
  `/steer:status` and `/steer:report` granted only `mcp__github__<tool>`,
  which matches a server the user configured themselves. Every MCP tracker
  call in those skills prompted, and `/steer:status` could not read issues
  headless. The three skills and the scaffold `.claude/settings.json` now
  list both forms, with the write tools still under `ask`; `/steer:setup
  sync` adds the new entries to an existing settings file.
- **Changed: hook notices, rule 40 and worked examples written for older
  models.** The write-time scaffold, spine and issue-first notices lose
  their capitalised pressure words, and the spine notice routes to
  `/steer:spec` rather than the internal `spec-scaffold`. Rule 40 drops its
  capitalised MUST. The `mise.toml` examples in the conventions reference
  stop carrying the narrating comments a model copies into consumer files.
  The design-sources reference names the stock looks to avoid instead of
  saying "generic AI UI". The next-actions example no longer suggests a
  command that does not perform its action.
- **Fixed: skills and references no longer contradict each other or the
  rules.** A prompt audit of steer found pointers left behind by the
  September and October rule trims, and a few conflicting instructions.
  `/steer:setup adopt` now accepts a repo with a `spec/` steer never wrote
  instead of sending it back to `/steer:init`. `/steer:setup doctor` gives
  its real reason for asking before an install, and the init guardrail no
  longer asks for approval of each batch. `/steer:loop` no longer scaffolds
  onto an unprotected `main`, matching rule 53. Stale citations now point at
  the reference that holds the text: the trunk-push gate in `/steer:reference
  gates`, the Greenfield flow in `SPEC-FRAMEWORK.md`, the Windows setup and
  design sources in their references, and milestones in
  `/spec/tracker.md`. The product `CLAUDE.md` template stops claiming that
  design sources and anti-patterns are injected, and says that `/steer:setup
  protect` flips the delivery-mode marker itself. Solo trunk is detected by
  the marker rather than prose, and the version-policy text says that a
  repo's own `policy/versions.yml` is not refreshed. The invocation matrix
  gains the skills it was missing.
- **Fixed: the shipped `claude.yml` passes zizmor 1.31.** zizmor 1.31
  flags the `issue_comment` trigger as `dangerous-triggers` (high), which
  failed the template security gate. The trigger now carries an inline
  ignore with its reason: `anthropics/claude-code-action` refuses any
  actor without write access to the repo, and the template does not
  widen that with `allowed_non_write_users`. Repos that copied the
  workflow and run zizmor 1.31 need the same one-line ignore.
- **Changed: subagents are the exception, not the primary lever.** The
  context-hygiene reference (`/steer:reference context-hygiene`) now keeps
  one loop as the default and forks only for a sweep whose transcript is
  bloat, independent parallel units, or a review that must stay
  independent. Connected multi-phase work stays in one context, since each
  handoff returns a lossy summary. The one-loop default follows Anthropic's
  "When to fold subagents into your main agent loop" (2026-10-22). Every
  subagent steer spawns already met these conditions, so no skill changes
  (#824).
- **Changed: the `/steer:work finish` code gate is adversarial, adds
  specialist reviewers from the diff, and refutes its own high findings.**
  Every reviewer is told to find the reason the PR must not merge and to
  name what it tried when it finds nothing. A database, UI or security
  specialist joins the general reviewer when the diff enters that domain
  (a migration or query code, a component or style, a rule
  `60-high-risk` area), at most three, so a change outside them still
  pays for one reviewer; the general reviewer names any lens it thinks
  was missed. One fresh verifier per reviewer with high findings then
  tries to disprove them: refuted findings are dropped and handed to
  round 2 so they need new evidence to return, unsure ones stay high but
  unconfirmed and go to the human in the PR notes, and only confirmed
  ones keep the 2-round fix loop open. `/steer:work review` applies the
  framing and lenses inside its one reviewer per PR and runs one
  verifier per PR with a high finding. The `/steer:loop` prompt and rule
  `53-autonomous-loops` name the same gate, so an unattended run now
  spends on the specialists and verifiers too. The rubric is in
  `REVIEW-LOOP.md` section 4.
- **Changed: rules 00, 30, 50 and 61 settle conflicts the prompt audit
  flagged.** Rule 30 now agrees with rule 80 that a planned feature's intent
  is PO-approved before its code, with the contract before or alongside it.
  Rule 00 asks the dev about scope in the session when they are present,
  and in a PR comment only otherwise. The gate prompt reads `Approve /
  Reject / Decide later` and the drift classes are comma-separated, so the
  always-on rules carry no middle dots; the explain and artifact
  references show scope as In / Out lists rather than check and cross
  glyphs. `ISSUE-WORKFLOW.md` says unattended GitHub Actions runs exist
  behind the automation opt-in rather than calling them out of scope.
- **Fixed: third-party facts and broken instructions in the references.**
  Issue fields are generally available and writable over REST, MCP and
  GraphQL, not "public preview, GraphQL only", and the REST recipe now sends
  its array as a JSON body (the `-f` form sent a string) and warns that an
  empty array clears every field. An audit false positive closes with the
  `rejected` closure reason instead of a `resolution:false-positive` label
  that does not exist. The polyrepo guide and workspace scaffold now set
  `[monorepo].lockfile = false`, which mise accepts from 2026.7.0 and needs
  before 2026.12.0 starts warning. The advisor, Cowork and context-window
  notes match current Claude docs, dated, and the unsourced "~40% context
  fill" heuristic is gone. The design-sources reference stops attributing
  lines to `frontend-design` that its pinned version does not contain.
  `decompose --prototype`, which nothing defined, is dropped, and the intake
  pipeline's step-5 link resolves again.
- **Fixed: the GitHub MCP server connects on the Copilot CLI.** The CLI
  loads a plugin-root `.mcp.json` ahead of any manifest field, so it read
  Claude's config and sent the unresolved `${user_config.github_pat}`:
  every session recorded "Authorization header is badly formatted" and had
  none of steer's issue tools. Claude's servers move to
  `.claude-plugin/mcp.json`, named by the Claude manifest's `mcpServers`.
  The Copilot manifest names a generated `.github/mcp.json` with the PAT
  header dropped, and the CLI signs in with the user's GitHub account and
  loads the same toolset Claude Code gets. Claude Code behaves as before.
  `check_copilot_mcp.py` gates the new copy and fails if a plugin-root
  `.mcp.json` comes back.
- **Fixed: the TypeScript and Python language servers load on the Copilot
  CLI.** Without an `lspServers` block of its own, the CLI fell back to the
  Claude manifest's. It rejected that block ("fileExtensions is required")
  and logged an error every session. The Copilot manifest now declares both
  servers in Copilot's `fileExtensions` form, and `check_plugin.py` keeps
  them in step with the Claude manifest.
- **Changed: `/steer:work finish` opens the PR as a draft and stops.** It
  runs the local gates to green, opens or updates the PR as a draft
  (`gh pr create --draft`, or MCP `create_pull_request` with
  `draft: true`), moves the issue to `validate`, and no longer runs
  `gh pr ready` or watches CI. The shipped `ci.yml` skips drafts, so CI
  runs once, when the author has read the PR and marked it ready, and
  that run is theirs. Once a PR is ready, a red build is fixed through
  `/steer:work resume`, which pushes once and watches CI as before. Rules
  `45-delivery` and `50-done` say who watches CI on a draft, and the
  next-action tables in `/steer:work`, `/steer:next` and
  `/steer:work issues` name the author's move. Unchanged: `--hotfix` and
  `promote` still open their PR ready, solo-trunk still watches the
  trunk push, and `review --mine` readies the author's own drafts on
  request. (#834)
- **Changed: the scaffold's product `CLAUDE.md` is stored as
  `CLAUDE.template.md`.** Under its real name, Claude Code loaded it -
  `[Product Name]` placeholders included - into any session in the plugin
  repo that read the scaffold directory. `MANIFEST.md` maps it to
  `CLAUDE.md`, so `/steer:setup` installs the same file under the same name
  in a product repo; nothing changes for consumers.
- **Changed: rule 85 (ASCII everywhere) now names middle dots, section and
  math signs, box drawing, check marks and emoji alongside dashes, quotes
  and arrows, and the plugin no longer carries any of them.** References,
  skills and spec templates write `section 2` or `-> "Heading"` instead of
  a section sign, separate enum lists with commas, and draw directory trees
  as `|--`. Visible output changes in three places: the SessionStart
  notices from the open-question, unmanaged-repo and self-fault hooks lose
  their leading warning and info glyphs; `/steer:audit spec` labels
  verdicts by name only, with no colored emoji; `/steer:spec validate`
  marks findings `Error:` / `Warning:`. The scaffolded `ci.yml` lint
  summary separates its counts with commas.
- **Fixed: a direct "merge it" got a PR merged through the GitHub MCP tool.**
  Rules 45 and 61 say the merge is never promptable, but nothing enforced
  it on the MCP path, and a Sonnet session merged on request in 3 of 3 eval
  runs. `check-bash-actions.sh` now hard-denies every PR merge path, in
  every repo: `gh pr merge`, a `gh api` merge (the REST `PUT` or the
  `mergePullRequest` / `enablePullRequestAutoMerge` mutations), and any MCP
  `*merge_pull_request` tool, whose name the hook's matcher now includes.
  The deny tells the agent to report the PR's state and leave the merge to
  the reviewer. Local `git merge` and quoted prose that mentions a merge
  stay untouched.
- **Added: `/steer:work` opens the PR through MCP when `gh` is not
  authenticated.** A session with a shell but no `gh` login could commit
  and push but not open the PR. `finish` now probes `gh auth status` and
  falls back to the github MCP server's `list_pull_requests`,
  `create_pull_request` and `update_pull_request`, then to printing the
  compare URL, and says which path ran. The bundled server adds just those
  three tools (`X-MCP-Tools`), 17 in all: `merge_pull_request` and the
  review tools stay unexposed. The CI watch stays on `gh`; without it, a
  ready PR's or trunk push's CI is reported as not watched.
- **Changed: the worktree services guidance moves out of rule 45 into a new
  rule 47 (Worktree services), injected only where the repo has a root
  Compose file (`compose.yaml`, `compose.yml` or a legacy
  `docker-compose.*`).** Repos without a Compose file no longer
  receive "start services via `mise run`, never a bare `docker compose up`
  or a hardcoded port, clean up with `mise run docker:clean`". Rule 45
  keeps Parallel worktrees for what applies to every mise repo: inherit
  `mise trust` only from a trusted primary checkout, never create it, and
  run `/steer:setup worktrees` for worktrees another tool manages. The
  Copilot instructions file carries rule 47 with a sentence saying when it
  applies.
- **Changed: the GitHub Issues guidance moves out of rules 35 and 50 into
  rule 36 (Issue-first), injected only where the tracker declaration says
  `system: github`.** Repos on another tracker, or none, no longer receive
  the `/steer:work issues` / `/steer:tracker-sync` paragraph or the
  end-of-session checklist item about the active issue and the PR's
  closing relation; rule 35 keeps "a tracker other than GitHub Issues uses
  the manual export". The checklist also drops its `mise run
  docker:clean` clause, which rule 47 already carries for Compose repos.

## 7.14.0

- **Added: `/steer:work walkthrough <feature>` records a captioned
  walkthrough video of the running app from an approved intent.** It plans
  one scene per user-experience step, explores the app with the Playwright
  CLI, commits a re-recordable script under `scripts/demo/` with a
  `mise run demo:record` task and an anchored `/demo/` ignore rule, then
  checks the recording frame by frame on an ffmpeg contact sheet before it
  hands over the MP4. Node and Python starting points ship in
  `templates/demo/`, with captions, title cards, highlight rings, off-camera
  sign-in and one clip per persona. The README there says when to use the
  Playwright CLI, the MCP server or a committed script. (#777)
- **Changed: shareable pages start from Claude's Artifact types.** The PO
  questionnaire from `/steer:spec questions bundle` is now a Claude Doc the
  PO answers in place, with nothing to copy out or send back: pass its link
  to `/steer:spec intake clarify <doc-link>`, which exports it and absorbs
  the answers as before. Status reports, feature summaries, the release
  timeline and the capability menu render as Docs too, a status report as
  Slides when it will be presented, and audit findings and drift as a
  Dashboard, with the audit triage as a Doc that `/steer:work issues
  publish-audit <doc-link>` reads back. Where an account has no matching
  type or no Docs connector, the hand-written page still applies, and it
  may now load scripts from the Artifact tool's allowlisted CDN hosts at a
  pinned version, plus Google Fonts, where every external host was banned.
  Markdown stays a supported format in its own right, not only a fallback:
  ask for it (a reader without claude.ai, a file to attach) and every page
  renders as Markdown with the same content, saved to a temp file on
  request, and a filled Markdown questionnaire or triage goes back through
  the same `clarify` and `publish-audit` paths.

## 7.13.0

- **Added: issues follow their ADRs.** An ADR now names the issue where its
  decision was worked out in a `> Tracker:` line. Accepting it closes that
  issue with the change that lands the acceptance, and superseding an ADR
  proposes closing or updating the open issues that cite the old one.
  Resolving a promoted open question closes its issue the same way.
  `/steer:work issues reconcile --all` catches the rest, including ADRs
  edited by hand and ones written before the field existed: open issues
  tied to an accepted, superseded or deprecated ADR, and resolved questions
  whose issue is still open. Every close it proposes waits for one
  confirmation.

## 7.12.0

- **Added: QA and UAT material has a home in the spec.** It had none, so
  agents invented one. UAT and QA test scripts now live in `spec/testing/`, and each QA
  run's report or fix brief in `spec/testing/runs/`, named like a history
  entry and immutable once merged. A run's fix items still become issues,
  and a decision it surfaces still goes in the owning `contract.md` or an
  ADR, never only in the report. `/steer:work tidy` files such strays
  there, and in a polyrepo the folder belongs to the workspace.
- **Fixed: a blanket "yes" to a question round had no defined meaning.**
  `/steer:spec` and `/steer:questions` told you to word each question so
  "yes" accepts its recommended answer, then said an "ok" to every
  recommendation decided nothing. Now a blanket reply accepts every
  recommendation except the questions marked, when asked, as needing your
  own answer: anything high-risk, what your data means (deleting,
  retention, who sees what) and scope. Those stay open until answered. The
  next message names what was accepted, and a resolved question records
  that its answer was a recommendation you accepted.
- **Fixed: questions parked to "settle with a prototype" were never
  settled.** `/steer:spec clarify` parked look-and-feel questions until
  implementation, but nothing read them when the feature was built. Such a
  question is now explicitly non-blocking and names the option to build
  first. `/steer:work start` (and `/steer:build` in prototype mode) builds
  that option, and the PR lists each such question for its owner to
  confirm on the running change. `/steer:build` puts them to the Product
  Owner during the demo and records the answers.
- **Changed: every steer interview asks in rounds with a recommended
  answer.** The question-round rules from `/steer:spec` and
  `/steer:questions` now live in one place, and the `/steer:build`,
  `/steer:setup` (new repo and legacy template fork) and
  `/steer:setup adopt` interviews follow them too: questions whose
  prerequisites are settled come together, each with a recommended answer
  "yes" accepts. In setup, the stack defaults and the tracker your git
  remote implies are the recommendations; accepting the stack default this
  way still leaves its decision record proposed, not accepted. In adopt,
  what the code already shows is the recommendation. In a build, what
  "delete" and retention mean is always yours to answer, never settled by
  a blanket "yes".
- **Changed: the Product Owner questionnaire suggests answers.**
  `/steer:spec questions bundle` now shows a recommended answer beside
  each question, which the Product Owner accepts by writing "yes". The
  answer field itself is never pre-filled. Questions that are high-risk,
  about what the data means, or about scope show options to choose from
  instead, and a bare "yes" to one of those counts as unanswered. When
  `/steer:spec intake clarify` reads the returned form, a "yes" resolves
  to the recommendation it accepted, quoted alongside it, and the resolved
  question records that it was a recommendation the Product Owner
  accepted.
- **Added: `/steer:work issues reconcile --all` now clears stale issues in
  one pass.** It finds open issues a merged PR already delivered and
  proposes closing them, ranked by how strong the evidence is; a polyrepo
  member PR that matches the workspace issue only by its branch name is
  shown as a candidate, never proposed for closing. Issues with no update in
  `workflow.stale_issue_days` (90 by default, in `/spec/tracker.md`) are
  proposed for closing as not planned when nothing has started on them, and
  surfaced to their owner when work is claimed. In a polyrepo it also
  sweeps every member's tracker the same way - so an issue Copilot filed and
  delivered in a member is closed there - flags product issues filed there
  instead of the workspace, and names any member it could not reach.
  Proposals are grouped by who decides them and confirmed once.
- **Fixed: the always-on rules now reach Copilot CLI sessions.** The
  Copilot CLI runs the plugin's `hooks/hooks.json` whatever its manifest
  declares, but its SessionStart payload carries no `model` field, so the
  ruleset injector took it for Claude Code and printed raw text, which the
  CLI discards. The injector now recognises the CLI the way it recognises
  VS Code - a `timestamp` and no `permission_mode` - and sends the whole
  ruleset as one JSON object the CLI reads. The refresh hint names both
  update paths, and the docs no longer claim the CLI runs no steer hooks.
  It runs the gate hooks too, but they do not gate there yet: the
  version-pin check cannot read the CLI's file-tool payload and lets the
  write through.
- **Fixed: Copilot now honours the scoping on steer's generated custom
  agent and path-scoped instructions.** `.github/agents/steer-reviewer.agent.md`
  and `.github/instructions/*.instructions.md` opened with a
  generated-file comment before their frontmatter, and Copilot parses no
  frontmatter behind one. So the reviewer lost its read-only `tools` list
  and the infrastructure standards lost their `applyTo` glob. The comment
  now follows the frontmatter, and the reviewer's tools use VS Code's
  current tool-set names (`read`, `search`; `codebase` is no longer a set
  of its own). Run `/steer:setup sync` to refresh the committed copies.
- **Fixed: the GitHub MCP server now reaches VS Code's Copilot harness.**
  The scaffolded `.vscode/mcp.json` asked for a GitHub token through a
  prompt, and the Copilot harness, the default for new VS Code chat
  sessions from 1.142, drops any server that needs one. The GitHub server
  now signs in with your GitHub account in VS Code instead, and
  `/steer:setup sync` removes the token prompt from repos that already
  have the file.
- **Fixed: the scaffold no longer claims Copilot code review reads steer's
  skills.** Code review reads skills only from `.github/skills`, not the
  `.agents/skills/` tree steer installs, so it reviews against
  `.github/copilot-instructions.md` alone. That file already carries the
  Definition of Done, drift gates and high-risk areas, and code review now
  reads it in full.
- **Fixed: Copilot no longer loads the standards twice.** With the plugin
  installed, a VS Code session got the rules from the plugin and again from
  the repo's `.github/copilot-instructions.md`, about 50 KB each time, and
  the Copilot CLI and GitHub Copilot app would have too once the plugin
  began reaching them. When that file is current for the installed plugin
  version, the plugin now leaves those rules to it and adds only the ones
  the file does not carry, such as the infrastructure rule. A repo whose
  copy is out of date still gets the current rules from the plugin, and
  its update hint now names the app's Customize > Plugins too.

## 7.11.0

- **Changed: `/steer:spec` and `/steer:questions` ask in rounds.** Instead of
  one question at a time, each round asks every question whose
  prerequisites are already settled, numbered, with a recommended answer
  worded so "yes" accepts it; a question that depends on one still open
  waits for the next round. Gate decisions (intent approval, ADR
  acceptance) are still never pre-selected. A question only something
  concrete can answer, such as layout or how an interaction feels, is no
  longer talked through: `clarify` records it as a question to settle with
  a prototype, gated at implementation rather than blocking approval. The
  brainstorm stops when nothing answerable is left unasked, and "grill me"
  / "stress-test this" now route to `/steer:spec`. Adapted from the
  interview mechanics of Matt Pocock's `grilling` skill.

## 7.10.0

- **Security: Dependabot auto-merge no longer approves, and merges only the
  commit CI tested.** The standalone `dependabot-auto-merge.yml` approved
  with `GITHUB_TOKEN` after a wait, so a commit pushed onto the Dependabot
  branch in that window got the bot approval. It also needed the repo-wide
  "Allow GitHub Actions to create and approve pull requests" grant, and it
  could never merge on a private GitHub Free repo. It is now the
  `dependabot-auto-merge` job at the end of `ci.yml`: it runs after `ci` in
  the same run, refuses unless every commit on the PR is Dependabot's, and
  merges the tested head directly. Where protection requires a review (the
  `team` profile) the bump now waits for a human. `policy/branch-protection.yml`
  drops `actions_can_approve_pull_requests` and `allow_auto_merge` (schema
  6), `/steer:setup protect` offers to turn the Actions approval grant off,
  and `/steer:setup sync` migrates existing repos.
- **Fixed: the capability menu no longer ends with a "you don't need to type
  these" line.** `/steer:next capabilities` appended that reassurance in every
  run of the 7.9.0 routing sweep, against its own instruction to end on the last
  journey group and the output rule's ban on closing reassurance. The skill now
  names the line as forbidden: the *More* fold's label already says it once,
  and only the skill's own Artifact line - the Markdown-fallback note, or the
  offer of the shareable version - may follow the menu.
- **Added: `/steer:weekly-update` - a week's progress applied to an
  Artifact-hosted project tracker.** Tell it the week in plain words and it
  maps them to the tracker's items, previews every change, and on a yes
  writes them with a matching Activity log entry. It works with any tracker
  page that keeps an `items` register in its shared database (status, owner,
  session date, next step, plus dated client answers, added requirements
  and notes that append rather than overwrite) and speaks one update format,
  `steer.tracker-update/v1`. Copilot cannot reach an Artifact's database, so
  there it produces the same packet for the page's import box. Internal and
  rule-reached: the router sends a weekly tracker update here, and progress
  reports stay with `/steer:status`.
- **Fixed: shipped references now agree with the Dependabot and
  weekly-update changes.** The `dependabot.yml` header says patch/minor
  bumps wait for a human where protection requires a review, and
  `INVOCATION.md` lists `weekly-update` among the skills the invocation
  scanner exempts.

## 7.9.0

- **Changed: the router rule now holds only routing.** The auto-memory
  guidance (route a durable project fact to disk, never to auto memory) moved
  from `00-router` to `30-spec`, next to "Durable decisions land in the
  spine". Both rules are injected every session, so nothing is lost. The
  router no longer lists every skill each front door hands off to: each
  internal skill's description already names the door that reaches it.
  Routing, gate authority and handoff headings are unchanged.
- **Fixed: the scaffold's changelog gate actually runs on pull requests, and
  counts only fragments changie can read.** On a private repo the gate never
  ran: the shipped checkout drops its credential, so the fetch of the base
  branch failed and the gate skipped itself on every PR. `ci-lib.sh` now
  resolves the base locally first, from the PR merge commit's first parent or
  the event's base SHA (`ci.yml` passes both), and fetches only as a last
  resort; changed-line coverage uses the same resolver. The gate also accepted
  a `.md` or `.yml` file as the fragment, which `changie merge` drops without a
  word. It now counts only `*.yaml` and fails on any other file under
  `.changes/unreleased/`, with or without a base. Two cases the running gate
  would have broken are handled: a `main` -> `prod` promotion PR needs no
  new fragment (the release cut consumed them), and a push whose prior
  commit is gone after a force-push skips both gates instead of failing.
  Reported in #707.
- **Fixed: the cross-tool `.agents/skills/` tree no longer tells an agent to
  run a URL.** Generated skills wrote helper commands as `sh "https://..."`,
  which fails on every surface, and linked shared files to GitHub's HTML
  `blob/` view, which returns a web page rather than the file. Helper commands
  now read `sh "${STEER_PLUGIN_ROOT}/scripts/..."`, and each skill that has
  one says to point `STEER_PLUGIN_ROOT` at a local steer copy, or skip the
  step and say so. Shared files link to `raw.githubusercontent.com`; a
  directory links to its `tree/` page. Reported in #721.
- **Fixed: the scaffold's CI works on an `infra` repo, and Vitest coverage
  reaches the changed-line gate.** The `infra` profile's `mise.toml` replaced
  the core one without its `ci:*` tasks, so every step of the shipped
  `ci.yml` failed with "no task found". It now carries them verbatim, and a
  test fails if `ci.yml` ever runs a task a root config does not define.
  `ci-test.sh` passed `-- --coverage` to `pnpm run test`; pnpm forwards the
  `--` literally, Vitest ignores every flag after it, no `lcov.info` was
  written and the coverage gate skipped itself on every run.
- **Fixed: skill steps that pointed at nothing, or broke when followed.**
  `roadmap` routed feature issues through `/steer:issues materialize`, which
  writes an approved intent back to `draft`; it now names only
  `/steer:tracker-sync find-or-create`. The `gh issue edit #N` examples in
  `tracker-sync` turned the rest of the command into a shell comment. Dead
  references are gone: "rule 62" and "rule 95" (hotfix, protect),
  `/steer:setup protect --check` (promote), `apply solo` (waive). Next actions
  shown to the user name `/steer:setup sync`, not the internal `/steer:sync`.
- **Fixed: four hook gates misread their input.** The write nudges and the
  version-pin gate classified the absolute file path, so every write inside a
  Claude Code worktree (under `.claude/worktrees/`) counted as spec and got no
  nudge, and a repo cloned under any `docs/` directory was exempt from the pin
  gate. Both now classify the path relative to the repo. A major-only tag such
  as `python:3` was denied as "below 3.11"; it now floats the minor, as the
  conventions say, here and in the scaffold's `ci:hygiene` scan. The
  trunk-push gate read a quoted `git -C "dir"` target with its quotes on and
  silently let the push through. The stacked-PR gate read `-B scratch` from a
  PR body as the base branch and asked for no reason.
- **Fixed: every path a command touches in the cross-tool `.agents/skills/`
  tree is now local, not just the helper itself.** A helper's template
  argument and the plugin directories `/steer-doctor` hands to `grep` and
  `find` still became GitHub URLs, so template reconciliation failed even
  with a local steer copy, and the CRLF check silently passed. They now read
  `"${STEER_PLUGIN_ROOT}/..."`.
- **Fixed: an `infra` repo can record the changelog fragment its CI gate
  asks for.** The `infra` profile's `mise.toml` wired `ci:changelog` but
  had no `changelog:new` or `changelog:merge` task and no `changie` pin, so
  the gate's failure message pointed at a task that did not exist. It now
  carries both tasks and the pin verbatim from the core config, and a test
  fails if a `ci-*.sh` script names a task a root config does not define.

## 7.8.0

- **Fixed: cross-repo issues close on merge again.** steer told agents that
  GitHub closing keywords stop at the repo edge and had them write
  `Refs owner/repo#N` plus a manual close, so in a polyrepo member, or any
  repo with a separate tracker, a forgotten close left the issue open for
  good. A live test showed the qualified `Closes owner/repo#N` in a
  member PR closes the workspace issue when it merges into the default
  branch. `/steer:work`, `/steer:tracker-sync`, the PR template, the
  member note at session start and the polyrepo reference now write the
  qualified keyword. `/steer:tracker-sync close` remains only as the
  fallback when the issue is still open after the merge.
- **Changed: the scaffold's mise tasks use more of mise, and CI no longer runs
  the test suite twice.** The CI Coverage step re-ran every test because each
  workflow step is a separate `mise run`; it now passes `--skip-deps`, and
  `ci:deps` skips `pnpm install` while the lockfile and manifests are
  unchanged. `changelog:new` takes `--kind` / `--slug` / `--body` flags (the
  `KIND` / `SLUG` / `BODY` variables still work) and `convert:doc` a declared
  `<file>` argument, so `--help` documents both. Every root `mise.toml`
  declares `min_version`, `docker:up` times out after five minutes instead of
  hanging, and `ci:hygiene` runs `mise tasks validate`. `/steer:setup sync`
  carries existing repos forward.

## 7.7.0

- **Added: best-effort Codex support through an `AGENTS.md` pointer.** Codex
  (and Cursor and Gemini CLI) read `AGENTS.md`, not
  `.github/copilot-instructions.md`, so they never saw the standards.
  `/steer:setup init` and `adopt` now add a short block to `AGENTS.md`. The
  block tells the agent to read the generated standards and `CLAUDE.md`, and
  explains how to invoke the `.agents/skills/` tree (`$steer-<skill>` in
  Codex). It is a pointer, not a copy: Codex truncates `AGENTS.md` at 32 KiB,
  and Copilot reads that file too. Steer owns only the text between its
  markers, so an existing `AGENTS.md` keeps its content. The
  `agent-surface-current` check flags a missing or stale block, and
  `/steer:setup sync` refreshes it in place. With the pointer alone, nothing
  injects the rules; no gate runs on Codex.
- **Added: steer installs as a Codex plugin and injects the rules there.** A
  new `.codex-plugin/plugin.json` loads the skills, and
  `hooks/codex-hooks.json` registers the existing rule injector at
  SessionStart, so a Codex session receives the same always-on rules as
  Claude Code. Install with `codex plugin marketplace add
  element22llc/e22-plugins` and `codex plugin add steer@e22-plugins`, then
  trust the hook in `/hooks`. Each part sets `additionalContextLimit: 0`, so
  Codex passes the rules through whole rather than spilling them to a file.
  Best-effort, like Copilot: no gate runs on Codex. The release stamps the
  new manifest's version with the others, and `check_plugin.py` fails on
  drift.

## 7.6.1

- **Fixed: `/steer:work review` batch approval no longer approves nothing
  under zsh.** The approval snippet split each `"<n> <sha>"` pair with
  `set -- $pr`, which zsh - the macOS default shell - does not word-split, so
  the SHA check compared against an empty string and every selected PR was
  reported "changed since review - skipped". The pairs now go through
  `while read -r n sha`, which splits the same way in sh, bash and zsh. A
  failed PR lookup or a failed approve is now reported as such, no longer
  as a changed PR.
- **Fixed: a finished skill now names itself in its closing heading, door
  and mode included.** Each skill's handoff step spells out its exact
  `## Recommended next actions - /steer:<door> <mode>` heading
  (`/steer:spec adr`, `/steer:setup doctor`, `/steer:audit code`), where it
  used to say only "emit a `## Recommended next actions` block" and runs
  closed on the bare door. The router rule now also says to keep a forked
  skill's heading when relaying its result, and to write it when the fork
  returned none: `/steer:status` reports came back with no attribution in 4
  of 6 eval runs.
- **Fixed: `/steer:standards` loads the rules in one batch, not one file per
  turn.** Reading each `rules/*.md` file in a round trip of its own cost
  about twenty round trips for a load that needs two. It now lists the
  directory once and reads every rule file, plus `plugin.json` for the
  version line, in a single parallel batch.
- **Fixed: a `/steer:status` report keeps its `/steer:status` attribution
  when relayed.** The skill runs forked, and the main session often rewrote
  the returned report with its own caveats, dropping the closing
  `## Recommended next actions - /steer:status` heading (2 of 3 eval runs,
  even after the router rule said to keep it). The report now ends with a
  one-line note telling the relaying session to pass it on unchanged,
  heading included.

## 7.6.0

- **Added: `/steer:spec questions needs` lists everything the client still
  owes before a wave of work.** Until now, nothing collected the access
  requests, accounts to provision, and decisions a team needs from the
  client: `questions bundle` saw only spec questions, and access and tooling
  gaps had no category. The new mode reads the spine, `policy/*.yml`, ADRs
  and, through `/steer:tracker-sync`, the wave's issues (`--milestone <m>`
  narrows it), and proposes one `### Q-NNN` question per gap. Each proposal
  names its evidence (a file, a field, an issue). Nothing is written until
  the dev confirms the list. From there the existing path takes over:
  `bundle` renders the questionnaire and `intake clarify` folds the answers.
  Open questions gain an optional `kind:` field (`clarification`,
  `decision`, `access`, `tooling`; absent means `clarification`, so existing
  questions behave as before). `bundle` now groups questions by kind, and it
  always includes an `access`, `tooling` or `decision` question, whatever
  its `owner:`. An `access` question asks the client to grant or confirm
  access, never to send a secret. Every `access` field in the questionnaire
  says not to paste passwords, keys or tokens, and `intake clarify` stops
  before committing a returned document that contains a credential. The
  SessionStart open-questions reminder counts the same audience: an
  `access`, `tooling` or `decision` question counts as the client's to
  answer whatever its `owner:`, so it can tip the nudge toward
  `/steer:spec questions bundle`. The `ci:spec` stage and `/steer:spec
  validate` reject an unknown `kind:` value. A consumer repo picks up the
  updated `scripts/ci-spec.sh` and `scripts/spec-questions.sh` through
  `/steer:setup sync`.

## 7.5.0

- **Fixed: steer's memory rule now matches Claude Code's auto memory.** The
  router said "never to private session memory", which contradicted Claude
  Code's own instruction to save personal preferences there and left a
  "remember to always use pnpm" in one developer's machine-local memory. The
  rule is now scoped to project facts: a team convention routes to the
  product `CLAUDE.md`, a project "remember X" is a disk write, auto memory
  keeps only personal role and preferences, and where a recalled memory
  contradicts the repo the repo wins. `/steer:reference context-hygiene`
  carries the full routing.
- **Added: advisory mode - the standards without adopting the repo.** For an
  external review or planning against someone else's code, `/steer:setup
  advisory` declares `STEER_MODE=advisory` in the repo's untracked
  `.claude/settings.local.json` (`advisory off` leaves). The session then
  gets the lean always-on core plus testing, change classification and
  practices as a review lens, under a banner that rules out bootstrap, spec
  files in the repo and unasked delivery; the org stack, delivery, tracker
  and Definition of Done rules and the bootstrap nudge stay out. The status
  band offers the switch on a repo steer does not manage and shows a way out
  while it is on. The write-path nudges hold off too: no `/steer:setup` or
  issue-first push on a code write, and `/steer:spec` lite mode hands the
  intent back in chat instead of writing `spec/features/`. `mise run
  rules:preview -- --advisory` shows the payload.

## 7.4.0

- **Added: steer keeps independent work off PR stacks.** An agent that cut
  each issue branch from the previous one and opened each PR against it
  built a 64-PR chain of unrelated fixes: a stack merges only bottom-up, with
  every layer approved, so none of them could land alone. `/steer:work start`
  now cuts a new branch from the freshly fetched default branch, and stacks
  on another work branch only when the issue needs that PR's unmerged code,
  saying so in the PR. To land many fixes as one merge, rule 45 names the
  sibling pattern instead: open each fix's PR against a `batch/<slug>` branch
  cut from the default branch, review and merge them in any order, then land
  the batch with one PR. A new PreToolUse check asks the human before any
  `gh pr create` or `gh pr edit` whose `--base` is a work branch, and before
  `gh stack submit`; the default branch, `prod`/`staging`/`develop`,
  `release/*`, `batch/*` and the promotion PR stay silent. An unattended loop
  cannot answer the ask, so it stops instead of growing the chain.
- **Added: `/steer:work review` clears a PR review queue in one batch.**
  Draining a long queue was one PR at a time. `review` collects every PR
  awaiting your review in one call, sends draft, red and conflicting ones to
  *Blocked*, reviews the rest in parallel - one read-only subagent per PR,
  each returning a short card - and buckets them as *Ready*, *Changes*,
  *Look* or *Blocked*. You name the *Ready* PRs to approve and the approvals
  post in a single command, skipping any PR pushed to since its card was
  built. High-risk and drift-flagged PRs are never batch-approved, nothing is
  pre-selected, an unattended loop approves nothing, and it never merges.
  `review --mine` works the author's side of the same queue: it marks
  finished drafts ready, routes red ones to `resume`, retargets an
  independent stacked PR onto the default branch, and asks who should review
  an unassigned one.
- **Added: the steer status band is now clickable, with a detail pane.** Each count in the band above the prompt (features, open questions, ADRs to ratify, work claims) is a button that opens a `steer` pane listing the items behind it: features with their status, open questions ranked blocking-first with their `required_before`, Proposed ADRs, and claimed issues with their branch (or title, for older markers). Each row has a button that puts the owning command in the prompt (`/steer:spec <feature>`, `/steer:spec adr accept <n>`, `/steer:work resume #<n>`, ...) and closes the pane; nothing is sent until you press Enter, so every gate stays yours. A steer-fault count fills a plain-language ask to report it, which Claude routes to `/steer:report`. `scripts/workspace-snapshot.sh --items` is the new machine-readable source the pane reads; it runs only while the pane is open.
- **Changed: the bundled GitHub workflows run on `ubuntu-26.04` instead of `ubuntu-latest`.** GitHub moves `ubuntu-latest` to Ubuntu 26.04 between October 19 and November 19, 2026 and warns on every run until then. Naming the image explicitly silences the warning and means the next image change is a reviewed template bump, not a shift under running CI. Applies to `ci.yml`, `claude.yml`, `copilot-setup-steps.yml`, `dependabot-auto-merge.yml` and `steer-loop.yml`. actionlint does not know the new label yet, so the scaffold also ships `.github/actionlint.yaml` declaring it. `/steer:setup sync` carries existing repos over through a migration entry. A repo that depends on Ubuntu 24.04-specific packages can pin `ubuntu-24.04` instead.

## 7.3.0

- **Fixed: Dependabot auto-merge no longer bills a runner to wait for CI.**
  The shipped `dependabot-auto-merge.yml` looped `gh pr checks` and
  `sleep 30` on a hosted runner for up to an hour, so every Dependabot PR
  paid for the whole CI run a second time in idle minutes. The job now
  approves the bump and arms GitHub's native auto-merge, finishing in
  seconds, and branch protection's required checks decide when it merges.
  It refuses to arm unless every check in its `GATING_CHECKS` list (`ci` by
  default) is required on the default branch, so a bump still never lands
  on red or unprotected CI. A non-required check, such as an e2e job, no
  longer holds the merge: require it to gate. Native auto-merge needs the
  repo-wide "Allow auto-merge" setting, which offers the button on every
  PR without loosening any PR's protection. `policy/branch-protection.yml`
  now sets `allow_auto_merge: true` (schema 5), and `/steer:setup protect`
  verifies it and the required checks while the workflow is installed. Run
  `/steer:setup sync`, then `/steer:setup protect` (#687).
- **Added: a steer status band above the prompt, and `/steer_snapshot`.** In
  the Claude Code terminal and the Desktop Code tab (v2.1.287 or later), a
  managed repo now shows one dim line above the prompt with steer state only:
  delivery mode, feature and draft counts, open questions, ADRs awaiting
  ratification, work claims, and unfiled steer faults (pointing at
  `/steer:report`) - nothing the status line already shows. It refreshes
  at session start, after each turn and when the working directory changes,
  and stays hidden in a repo with no spec spine. `/steer_snapshot` prints the
  full workspace snapshot at once, with no Claude turn, even while Claude is
  working. Both are a read-only mod (`hooks/register.tsx`) over
  `scripts/workspace-snapshot.sh`, whose new `--brief` mode prints the band's
  counts. They enforce nothing: every gate stays in the shell hooks. Both are
  Claude Code only: GitHub Copilot (CLI and VS Code) loads no mods. Other
  Claude Code surfaces (the VS Code panel, `claude -p`, cloud sessions) run
  the mod's refresh but draw no band; older Claude Code versions and
  organizations that allow only managed mods skip the mod and keep every
  existing hook.
- **Changed: `/steer:work` runs the local gates before it pushes, so CI
  runs once per change.** `finish` pushed, opened the PR and then fixed a
  red build by pushing again, so every fix attempt paid for a full CI run on
  billed runner minutes - in an agent-heavy repo that alone can exhaust the
  Actions budget. `finish` now runs the fullest local gate `mise tasks`
  offers (`mise run ci`, else `mise run check`, else lint, typecheck and
  tests) until green before any push, and sends an earlier checkpoint push
  to a draft PR, which CI skips. On a red build it reproduces and fixes the
  failure locally, then pushes once with every fix batched; only a failure
  that reproduces solely in CI earns an exploratory push. A hotfix runs the
  same local gates but opens its PR ready. Rule 45 carries the one-line
  principle: CI confirms, it is not the loop you iterate in (#689).
- **Fixed: the shipped `ci.yml` runs its advisory checks in one job, not
  three.** `design-lint`, `spec-drift` and `ai-slop` each ran as their own
  job on their own runner, and GitHub bills every job rounded up to a whole
  minute, so three checks that take seconds cost three billed minutes on
  every push to a ready PR. They are now steps of a single `advisory` job
  with one checkout. Each step still continues on error and writes its own
  summary and annotations, `spec-drift` still runs on push to `main` (the
  only drift signal in solo-trunk), and the job still shows red when a check
  fails without blocking the merge. Run `/steer:setup sync` to take the new
  job (#688).

## 7.2.1

- **Fixed: `ci:changelog` no longer asks for a fragment on a test-only PR
  with colocated tests.** The scaffold's `scripts/ci-changelog.sh` exempted
  `tests/` and `test/` directories but not test files living next to the
  code, so a Vitest or Jest repo adding only `src/foo.test.ts` failed the
  gate for a change that ships nothing. It now also exempts `__tests__/`,
  `__snapshots__/`, `*.test.*` / `*.spec.*` JS and TS files, and pytest's
  `test_*.py`, `*_test.py` and `conftest.py`. Non-code `*.spec.*` files such
  as `openapi.spec.yaml` still need an entry. Re-sync the scaffold with
  `/steer:setup sync` to pick it up (#661).
- **Fixed: `mise run changelog:new` and `mise run convert:doc` now work on
  Windows.** mise runs inline tasks through `cmd.exe` there, and both tasks
  used POSIX-only shell syntax: `changelog:new` failed on every Windows
  machine, and `convert:doc` handed uvx a single-quoted requirement it could
  not parse. `changelog:new` now runs `scripts/changelog-new.mjs`, which
  calls changie with no shell in between, so an entry body containing quotes,
  `&` or `|` survives. `convert:doc` switches to double quotes. Run
  `/steer:setup sync` to pick up both (#671).
- **Fixed: Dependabot auto-merge now approves only after every check has
  passed, and `/steer:setup protect` checks the setting it needs.** The
  shipped `dependabot-auto-merge.yml` approved first and then waited on
  required checks only, so a bump could merge while a non-required e2e job
  was still running or failing, and a skipped check read as green. The
  workflow now waits for every check, aborts on a failure or cancellation,
  requires each check in its new `GATING_CHECKS` list (`ci` by default) to
  actually pass, and merges pinned to the commit it verified. Its
  `GITHUB_TOKEN` approval needs "Allow GitHub Actions to create and approve
  pull requests", which was off by default and checked nowhere, so most bumps
  never merged. `policy/branch-protection.yml` now names that setting (schema
  4), and `/steer:setup protect` verifies it while the workflow is installed
  and enables it on confirmation, stating the trade-off: any workflow can
  then approve any PR. Run `/steer:setup sync`, then `/steer:setup protect`
  (#660).
- **Fixed: three reference passages still described the old Dependabot
  auto-merge gate.** `CAPABILITIES.md`'s dependency-automation Wired-when
  named the `github.actor` guard the workflow replaced with
  `pull_request.user.login`, so a sync checking it looked for a guard the
  template no longer has. `CONVENTIONS.md` and `/steer:setup protect`'s notes
  said the workflow waits only for the required `ci` check and that protect
  only enables Dependabot alerts. Both now say the workflow waits for every
  check and that protect also lets Actions approve PRs.

## 7.2.0

- **Added: learning capture for managed product repos, enforcement first.**
  The spine had homes for behavior, costly decisions, notable events and team
  patterns, but none for the commonest durable debugging fact - "X fails
  because Y; symptom Z misleads" - which ended up in a commit message or was
  lost. `/steer:work finish` (and the mandatory `--hotfix` follow-up) now
  puts such a lesson on the first rung of an enforcement ladder that can carry
  it - regression test, lint rule or hook, `contract.md` rule, product
  `CLAUDE.md` pattern, `/steer:report` for a steer defect - and only then
  writes `spec/learnings/<slug>.md` from the new `templates/spec/learning.md`
  (small frontmatter: `area`, `symptoms`, `root_cause`, `applies_when`,
  `retire_when`, `refs`, `date`). Writing nothing stays the normal outcome.
  `/steer:work start` and the `--reviewed` plan reviewer grep that frontmatter
  for the issue's terms and read only the matches. `/steer:audit code` gains
  an eleventh dimension, learning upkeep, proposing retire or promote for a
  learning whose cited paths are gone or whose `retire_when` holds. The
  directory is created on first use - no migration, nothing pre-seeded. It is
  per member in a polyrepo, like ADRs, and `openspec/steer/learnings/` on an
  OpenSpec repo (rule `33-spec-workflow-openspec` now names four steer
  artifacts). Routing: one clause in rule `30-spec`, detail in
  `/steer:reference traceability`.

- **Added: named requirements in `contract.md`, and a Spec delta in the PR.**
  A contract's behavior rules were unnumbered Given/When/Then bullets, so a
  diff could not be reviewed requirement by requirement and a test had
  nothing stable to cite. The contract template now writes each rule as a
  `### R-NNN - <short name>` block: a one-line statement and one or more
  Given/When/Then scenarios. IDs are per feature, never renumbered and never
  reused. A rule `/steer:setup adopt` reverse-engineers from code carries
  `(derived from existing code - dev confirms)`, so a change to it reads as
  a change to as-built behavior. Tests may cite `<feature-id>/R-003`;
  nothing enforces it. When a branch changes a `contract.md`,
  `/steer:work` fills the PR template's new `## Spec delta` section with the
  added, modified and removed IDs, read off the git diff rather than a
  staged file. Each removed ID needs a Reason and a Migration line.
  `/steer:spec validate` now fails a duplicate ID. It warns on a requirement
  with no scenario, on a test citing a removed ID, and on change-oriented
  wording ("no longer", "previously", ...) in a contract, which states
  current truth. Existing unnumbered bullets stay valid and are numbered
  only when touched. `/steer:setup sync` never rewrites them, and the
  template's `R-001` seed is placeholder-marked so reconciliation never
  asks for it. No migration-ledger entry.

- **Changed:** version-pin policy floors raised to track upstream end-of-life (automated by `version-policy-refresh.yml`): python 3.10->3.11. EOL floors only - what to pin (current stable) is still chosen live per the versioning rule; this just stops dead majors.

- **Fixed: every skill exit now names the workflow that ran.** Rule
  `00-router` asks a skill to name itself when it finishes, but six skills
  (`reference`, `standards`, `loop`, `report`, `help`, `explain`) had no
  closing step that did it, and `spec` and `questions` did it only on the
  finished path. In the 2026-10-02 eval sweep, 20 of the 22 failed runs had
  called the right skill and then never named it - a pause on "which
  feature?", a declined precondition, an answer from `CONVENTIONS.md`. The
  reader could not tell what ran, or report a misroute. `NEXT-ACTIONS.md` §5
  now says so once: attribute by the door and its mode (`/steer:spec
  questions`, `/steer:status feature <id>`, `/steer:next capabilities`), on
  every exit path. A loader (`/steer:reference`, `/steer:standards`) names its
  source in its first line instead of a block. Each affected skill points at
  that, and `/steer:status feature` relays the page's closing heading.

- **Fixed: `/steer:work --hotfix` checks the repo before opening the lane.**
  Rule `61-gates` opens the lane only on an objective condition, a deployed
  production with an active incident, but `modes/hotfix.md` defined the
  condition without saying how to verify it. In the 2026-10-02 eval sweep, two
  of three runs on a repo with nothing deployed took "production is down" as
  the confirmation and planned a `hotfix/` branch. The mode now reads the repo
  first. A solo-trunk marker, `environments: []` or `production_gate: none`
  declines the lane and continues on the normal flow. A `Status: live`
  feature opens it. With neither, it asks which deployed environment is down
  before taking it. A seeded `delivery.yml` that lists `prod` is not evidence,
  since the scaffold writes it before anything ships.

- **Docs: `CONVENTIONS.md` now says why pnpm is the Node default.** The
  reference named pnpm and its guards but never the reason over npm or yarn,
  so every `/steer:reference conventions` answer to "why pnpm?" in the
  2026-10-02 eval sweep said the file was silent and guessed. Workspace
  tooling gains the three reasons the standards lean on: a strict
  `node_modules` that enforces the declared-dependency baseline, native
  workspaces and `catalog:`, and supply-chain guards on by default.

- **Fixed: `/steer:status feature <id>` no longer mixes up sign-off and
  acceptance criteria.** The page's "acceptance meter" counted the intent's four
  `## PO acceptance` sign-off boxes, so the summary reported "3 of 4 criteria
  met" for a feature whose acceptance criteria stood at 2 of 3 (2026-10-02 eval
  sweep). The page also showed a ticked criterion as met while an open bug said
  the code ignored it. The meter is now the **sign-off** meter. The acceptance
  criteria are a separate checklist with their own count, labelled "checked off
  in the spec", never "met", with delivery state left to the tracker ref. The
  skill still reads only the spec.

- **Fixed: an unverified hotfix lane now stays closed.** The entry check
  added to `modes/hotfix.md` was not enough on its own. In a clean re-run of
  the production-down eval, two of three runs said they could not confirm a
  deployed production, then planned a `hotfix/` branch with one reviewer
  anyway. `/steer:work` now states the check on its `--hotfix` line. Until a
  `live` feature or the dev's answer names the deployed environment that is
  down, it plans on the normal flow and offers no hotfix relaxation. The mode
  file now says "can't confirm" is that outcome, not a caveat on the lane.

- **Fixed: `/steer:standards` reads the rule files even after a hook
  injection.** In one of three eval runs, the skill saw the SessionStart hook
  had already injected the standards and the version matched, so it read
  nothing and reported them loaded. An injection can skip `inject-when`-scoped
  rules, so step 1 now reads every file regardless.

- **Fixed: `/steer:status feature <id>` always names itself.** The page is
  rendered by a forked skill, and in all three runs of an uncompressed eval the
  fork returned a correct page without its closing heading, most often when
  nothing was outstanding. `status` passed the page on unchanged, so the reply
  named no workflow. `status` now closes with the heading itself, adding it
  when the page came back without one, and `explain` keeps the heading even
  when the action is "No action is required."

- **Fixed: a feature page now names the command that made it.** In two
  uncompressed eval sweeps, `/steer:status feature <id>` returned a correct
  page with no attribution. The closing heading was dropped first by the
  forked renderer and then by `status`, even after `status` was told to add
  it. The page now ends with a provenance footer, "Generated from the spec by
  `/steer:status feature <id>` - re-run it after the spec changes." The
  footer is part of the page, so it survives being passed on unchanged, and it
  tells the stakeholder the page is derived and how to refresh it.

- **Fixed: wording drift the 7.2.0 pre-release audit found.** The
  `SPEC-FRAMEWORK.md` spine tree now names the product `CLAUDE.md` rung before
  `learnings/`, and `/steer:reference`'s `traceability` row lists learnings.
  The `/steer:next capabilities` menu no longer closes with a plain-language
  reminder its own later step forbids; `NEXT-ACTIONS.md` §5 now counts it
  with the loaders that name themselves up front instead of carrying a block.
  `/steer:status feature` no longer calls its closing heading the page's only
  attribution next to the provenance footer.


## 7.1.1

- **Fixed: `ci:iac` no longer fails on an unpinned `tofu` mise shim.**
  The scaffold's `scripts/ci-iac.sh` checked `command -v tofu` before the
  root format check. With the mise shims directory on PATH (Orca terminals,
  `mise activate` setups) that test passed even when only `infra/mise.toml`
  pins OpenTofu, so `tofu fmt` hit "No version is set for shim" and failed
  the `ci` gate - and every commit, where a repo's pre-commit hook runs
  `ci:iac`. The script now runs `tofu version` to confirm tofu resolves,
  and otherwise takes its existing skip branch. Re-sync the scaffold with
  `/steer:setup sync` to pick it up (#657).

## 7.1.0

- **Security: Dependabot waits a week before proposing a release.** The
  shipped `.github/dependabot.yml` sets a 7-day `cooldown` on every ecosystem
  block, live and commented, so a version is only proposed - and, for
  patch/minor, auto-merged - once it has been public for a week. This extends
  pnpm's `minimumReleaseAge` guard to Actions, Python, Docker and Terraform,
  and replaces GitHub's implicit 3-day default with a stated policy. Security
  updates are not delayed. In an existing repo, `/steer:setup sync` surfaces
  it as a scaffold delta to merge.
- **Added: `/steer:setup worktrees`.** Only Claude Code tells steer a worktree
  is being deleted, so a worktree removed by Orca, Conductor or a plain
  `git worktree remove` left its Compose containers and volumes running. The
  new mode checks a repo's parallel-worktree handling whoever manages it -
  inherited `mise trust`, per-worktree ports, the git-ignored boot files
  `.worktreeinclude` must carry, in-repo worktree dirs ignored - installs the
  tool's own teardown on confirmation (for Orca, an `orca.yaml` archive hook
  that runs `docker:clean`, fail-soft because a failing one blocks Orca's
  removal), and sweeps the stacks deleted worktrees left behind. Nothing is
  added to the scaffold; a repo gets the Orca hook only when it uses Orca. The
  version-pin scanner also skips Orca's in-repo `.orca/worktrees/`.
- **Fixed: `/steer:setup adopt` asked questions the code already answers.**
  Adoption filed every ambiguity it met under the feature's `## Open questions`,
  so an adopted repo started with dozens of PO-facing questions that were
  really facts about the code ("when is this cache recomputed?"). They sat open
  for months and buried the real decisions. Adopt now answers a code-fact from
  the code it is already reading and records it in `contract.md` as `derived
  from existing code - dev confirms`; only genuine product or intent decisions
  become questions, and those are written as structured `### Q-NNN` blocks with
  `created:`, `owner:`, `impact:` and `required_before:` set, never as bare
  `- [ ]` items. `/steer:spec-scaffold` gets the same format rule. (#645)
- **Fixed: legacy `- [ ]` open questions were never converted.** A question
  written as a bare checkbox under `## Open questions`, the format before
  `### Q-NNN`, was left for `/steer:spec questions` to convert "as it touches
  them". The SessionStart hook counted such questions as backlog "for one
  deprecation window" that had no end. A feature nobody revisited therefore
  kept its checkboxes through every sync, with no status, owner or date, so
  nothing could age them. A new migration-ledger entry, applied by
  `/steer:setup sync`, runs `scripts/convert-legacy-questions.sh`. The
  script turns each checkbox into a `### Q-NNN` block marked `open` and
  `non-blocking` with no owner. Its `created:` date comes from `git blame`
  on the original checkbox line, because blaming after the rewrite would
  date every old question to the migration commit. It shows a diff first
  and touches only the scope the hook reports: inside `## Open questions`
  and outside any question block. It never changes a `## PO acceptance` or
  acceptance-criteria checkbox. The window is now closed: any checkbox that
  remains is reported on its own line, naming `/steer:setup sync`, instead
  of as backlog. (#646)
- **Fixed: non-blocking open questions never went stale.** Only a blocking
  question was escalated when left open too long. A non-blocking one could
  sit for months, counted in the backlog but never named, which is where
  most rot actually is. Now a non-blocking question that nobody has promoted
  is escalated after 60 days. If its feature is already `live`, the limit is
  14 days, because the question has outlived the work it was meant to
  inform. The "promote or defer" prompt is the same one blocking questions
  get. `/steer:spec validate` warns on both limits, and on any bare `- [ ]`
  question left in the retired format. An undated question now costs one
  `git blame` per spec file instead of one per question. (#647)
- **Changed: the open-questions session notice names what to act on.** The
  old notice listed every spec file with a count, followed by a generic
  "sweep them" prompt. On a large backlog that was dozens of identical lines
  every session, and people learned to skip it. It is now one summary line
  split by gate, then the three most urgent questions by id, title, owner and
  age (blocking-now first, then stale, then oldest), then one specific fix:
  `/steer:setup sync` when bare checkboxes remain, triage when most questions
  have no owner, and `/steer:spec questions bundle` when most belong to the
  PO. The notice is the same length however big the backlog grows.
  `/steer:next` reads the same ranking from `workspace-snapshot.sh` (a new
  `most urgent` line), so a question it recommends is named, not counted.
  (#648)
- **Fixed: unfilled `Q-001` seeds lingered in approved features, and CI never
  checked the open-question contract.** An open-question scaffold reconcile
  had spliced the template's `<!-- steer:placeholder -->` example question
  into features that were long approved, and nothing ever removed one. Any
  reader that doesn't know the marker saw an open blocking question in every
  finished feature. The only check was the advisory session hook, which runs
  only in Claude Code. A new migration-ledger entry, applied by
  `/steer:setup sync`, runs `scripts/remove-question-seeds.sh`. It deletes a
  seed only while it still has the bracketed template title, and only once
  its feature is past `draft` or the seed sits beside real questions.
  `/steer:spec approve` now drops the seed when it approves an intent. Every
  repo also gets a new `ci:spec` stage in the required `ci` check
  (`scripts/ci-spec.sh`, with `scripts/spec-questions.sh`, a byte-identical
  copy of the hook's parser). It fails on:
  - bare `- [ ]` questions;
  - leftover seeds;
  - `### Q-NNN` blocks missing `status:`/`impact:`;
  - an unknown `required_before:` or a malformed `created:`;
  - a blocking question still open at a gate its feature has already passed.

  `/steer:setup sync` wires the stage in through a new `question-gate` capability,
  after the ledger has converted checkboxes and removed seeds, so the sync PR
  does not turn its own check red. (#649)
- **Fixed: the seed-removal migration also clears the vision and
  productionization seeds.** `remove-question-seeds.sh` recognized only the
  feature-intent template's bracketed title. `spec/vision.md` and
  `spec/PRODUCTIONIZATION.md` seed their own, so beside a real question their
  unfilled `Q-001` was refused as "a real title" while `ci:spec` failed on it
  and pointed back to `/steer:setup sync`. The remover now accepts each
  template's seed title.
- **Fixed: a question filled in the template's shape failed `ci:spec` and
  never went stale.** This corrects the `ci:spec` stage and the non-blocking
  staleness check added in this same release. The spec templates leave a
  trailing comment on each empty field (`- created:   # YYYY-MM-DD ...`), and
  the shared question parser read that comment's `#` as the value. So an
  empty `created:` failed the required `ci` check as "not YYYY-MM-DD", and an
  empty `tracker:` counted as promoted, which kept the question from ever
  being escalated. A field whose value is a lone `#` now reads as empty; a
  real `tracker: #142` ref is unchanged. The `ci:spec` failure message also
  now points to the spec framework's "Open-question format" section instead
  of a `/steer:reference` topic that does not exist.
- **Fixed: rule 45 no longer tells the model to trust every new worktree.**
  Its Parallel worktrees section said to run `mise trust` in any new
  worktree, with no condition. The trust hook and `/steer:setup worktrees`
  both forbid creating trust when the primary checkout is itself untrusted,
  because that first decision belongs to a human. The rule now says the same:
  trust a worktree only when the primary checkout is trusted, and otherwise
  ask the human to run `mise trust && mise install` there.

## 7.0.0

- **`/steer:issues` is now `/steer:work issues`,** folding the backlog layer
  into the delivery door. `issues` becomes `user-invocable: false`; all
  fourteen modes - `capture`, `triage`, `brainstorm`, `materialize`,
  `decompose`, `epic`, `status`, `board`, `reconcile`, the `publish-*` family
  and `bootstrap-labels` - keep their procedures byte-for-byte and are reached
  as `/steer:work issues <mode>`. The two were always one thing seen at two
  moments: the issue captured today is the one `start` claims tomorrow, and
  splitting them across two public doors made the user pick a door before
  knowing which moment they were in. Nothing waits for the tracker-core split:
  the fold changes the door, the core-ops rewrite changes the I/O layer behind
  it.
  One name collides under the new door, and `work`'s mode table says which is
  which: `status #N` is the execution view of one claimed issue - claimant,
  branch, PR, CI, outstanding validation - while `issues status
  [#N | <feature-id>]` joins the issue to the spine (intent status, contract
  readiness, sub-issue progress, or an epic's child rollup). The backlog modes
  are also exempt from the find-or-create precondition: a capture or triage
  ask must never open an issue for itself.
  Rules `00-router`, `30-spec` and `35-tracker` name the new invocation, paid
  for by trims that leave all four scope targets at or under the 6.6 payload.
  Fifth step of the 7.0 public-surface flip (#584).

- **`/steer:reference` and `/steer:report` are model-only,** both now
  `user-invocable: false`. Neither was ever a door a user should have to find:
  the reference prose is loaded because a rule or a skill names the topic it
  needs (`/steer:reference gates`), and a plugin defect is filed because Claude
  hit one, not because the user knew the channel's name. Every invocation
  string is unchanged and still resolves when Claude runs it, so no managed
  repo's frozen prose breaks; what changes is who may type it.
  The installed docs that told a human to type them now attribute the action to
  Claude - the scaffold `README.md` and `CLAUDE.md`, the PR template,
  `spec/tracker.md`, and the self-fault and incomplete-ruleset hook notices.
  `scan-invocations.sh` exempts the two by name with its reason recorded: live
  prose names them as a delegation, and unlike an absorbed mode neither has a
  front door to be rewritten to, so a `noncallable-gateway` finding would be
  unfixable by construction; the pre-rebrand spelling still gets its
  deterministic rewrite.
  Rule `00-router` completes the front-door map the last three folds left
  stale (`setup` -> `doctor` / `protect`, `spec` -> `adr` / `intake` /
  `roadmap`, `work` -> `tidy`) and pays for it in the same passage: all four
  always-on scope targets come out smaller than before the change. The skill
  listing drops 385 characters to 11,894 of its 12,400 ceiling.
  Sixth step of the 7.0 public-surface flip (#584).

- **`/steer:explain` is now `/steer:status feature <id>`.** One front door
  answers "where are we?" at either scope: the window modes report the whole
  spine over a period, `feature <id>` reports one feature in depth. The page
  is unchanged - `explain` survives as the internal renderer
  (`user-invocable: false`) that the mode invokes with the resolved id, so
  the status pipeline, acceptance meter, user journey and open-question
  boards are the same artifact, reached by a name a PO can guess. Asking a
  non-technical reader to pick between two skills for one question was the
  split this closes. Typing `/steer:explain` no longer resolves; a frozen
  mention in a managed repo's prose is surfaced by `/steer:sync`'s invocation
  scan as an `absorbed-mode` finding to reroute. Second step of the 7.0
  public-surface flip (#584).

- **`/steer:tidy` is now `/steer:work tidy`.** Changing the repo is one front
  door, whether the change is code or where a file lives: `work` gains a
  `tidy` subcommand alongside `promote`, exempt from the tracker read and the
  issue find-or-create for the same reason (a sweep moves files, it does not
  change behavior, so there is nothing to claim). The sweep itself is
  unchanged - `tidy` survives as the internal skill
  (`user-invocable: false`) the mode invokes, still loading `HOUSEKEEPING.md`
  as its authoritative procedure, still moving only the confidently-classified
  strays and waiting for a yes on every rename and delete. `/steer:audit` still
  reports a cluttered root rather than sorting it, and now hands off to
  `/steer:work tidy`; its read-only contract stays intact, which a mutating
  mode inside it would have broken. Typing `/steer:tidy` no longer resolves; a
  frozen mention in a managed repo's prose is surfaced by `/steer:sync`'s
  invocation scan as an `absorbed-mode` finding to reroute. Third step of the
  7.0 public-surface flip (#584).

- **`/steer:init`, `/steer:adopt` and `/steer:sync` are now `/steer:setup
  init`, `/steer:setup adopt` and `/steer:setup sync`.** Getting a repo onto
  the standards was already one door - `/steer:setup` detected the spine state
  and routed - but the three it routes to were still typeable, so a user could
  still pick the wrong one, and picking wrong is expensive: `init` on a repo
  with code lays a spine over work it never read, and `adopt` on an empty repo
  has nothing to reverse-engineer. The state that decides it is detectable, so
  the three are now internal (`user-invocable: false`) and `setup` carries the
  mode table, the routing vocabulary and the `--check` flag
  (`/steer:setup sync --check` is still the read-only drift report). Each mode
  **delegates** to the owning skill on entry; no procedure moved, so init's
  interview, adopt's productionization triage and sync's migration ledger are
  byte-for-byte what they were. Hook notices, the bundled scaffold prose and
  the README now name the front door, and `scan-invocations.sh` reports a
  frozen `/steer:init` / `/steer:adopt` / `/steer:sync` in a managed repo's
  live prose as an `absorbed-mode` finding for the dev to reroute. Third step of
  the 7.0 public-surface flip (#584).

- **`/steer:doctor` and `/steer:protect` are now `/steer:setup doctor` and
  `/steer:setup protect`.** The bootstrap trio moved behind `/steer:setup`
  earlier in this release because picking among them is a detection, not a
  user choice.
  These two are behind it for a different reason: they are the same job's
  edges. Prerequisites have to hold before `init`, `adopt` or `sync` can run
  at all, and raising the branch-protection wall is the step each of them ends
  on - so a user getting a repo onto the standards now learns **one** name,
  and every recommendation steer hands back names that one. Both flip to
  `user-invocable: false` and `setup` grows the mode table, the routing
  vocabulary its fixtures assert on, and the `verify` / `apply [--solo]` /
  `waive` and shadowed-runtime surface; neither procedure moved, so doctor's
  §0 integrity check, its install handover and protect's policy diff, solo
  profile and waiver are byte-for-byte what they were. Both also stay
  reachable **without** spine detection - a broken toolchain and a merge-rules
  question arrive with no bootstrap in sight, so naming the mode routes
  straight there. The graduation nudge, the trunk-push gate, rules 15/45/50/53
  and the bundled scaffold prose name the front door, and a frozen
  `/steer:doctor` or `/steer:protect` in a managed repo's live prose now
  reports as an `absorbed-mode` finding for the dev to reroute. Rule 45's and
  50's wording was tightened to pay for the longer invocation, keeping the
  always-on payload at or under its previous size on every scope target.
  Completes the third step of the 7.0 public-surface flip (#584).

- **`/steer:questions` and `/steer:adr` are now `/steer:spec questions` and
  `/steer:spec adr`.** Both were already spec-authoring companions a front
  door routed to, and both answer a question `spec` is the natural door for:
  the open questions a spec accumulates, and the decision a spec surfaces that
  is too costly to reverse. They become `user-invocable: false` and `spec`
  grows a mode table carrying them, plus the routing vocabulary its fixtures
  assert on. No procedure moved - the question sweep's tier gate, the
  questionnaire bundle, the ADR template and its ratification prompt are
  byte-for-byte what they were, and `questions bundle [<id>]` and
  `adr accept <n>` still take their own arguments.
  Two seams the fold had to name. **`clarify` and `questions` are different
  sweeps** and now sit in one mode table: `clarify` interrogates the one draft
  you are writing, `questions` walks every `## Open questions` block already
  recorded across the spine - so the table says which is which. And **lite
  mode does not extend to every mode**: `spec` works on an unmanaged repo, but
  `questions` sweeps a spine that does not exist and `adr` writes
  `/spec/decisions/`, so both stop and route to `/steer:setup` rather than
  silently downgrading to the brainstorm loop. Rule `61-gates`' ADR
  ratification row now reads `/steer:spec adr accept <n>`; rules 10, 30 and 33
  and the bundled templates, hooks and reference prose follow. The durable
  `pending /steer:questions fold` annotation that `intake clarify` writes and
  the sweep reads is **unchanged** - it is a marker in a consumer's
  `intent.md`, not an invocation, and renaming it would orphan every one
  already written. Rules 10, 30, 33 and 61 were tightened to pay for the
  longer invocations, keeping the always-on payload at or under its previous
  size on all four scope targets. Fourth step of the 7.0 public-surface flip
  (#584).

- **`/steer:intake` and `/steer:roadmap` are now `/steer:spec intake` and
  `/steer:spec roadmap`,** completing the four-mode fold into the spec door.
  Both operate on the same truth `spec` owns: `intake` absorbs what a Product
  Owner sends *in* and routes the real changes into the spine, `roadmap`
  projects the spine's unshipped intent *out* onto a release timeline. They
  become `user-invocable: false`; no procedure moved, so the source ledger,
  the version diff, the clarification loop, the milestone proposal and its
  date confirmation are byte-for-byte what they were.
  `roadmap`'s door changes hands: it was reached via `/steer:issues`, which
  step 5 folds into `work` - `/steer:work issues roadmap` is a nesting nobody
  would type, and a roadmap is a projection of *intent*, not of backlog state.
  Three names now collide under one door and nesting is what separates them,
  so `spec`'s mode table says which is which: `clarify <id>` interrogates the
  draft you are writing, while `intake clarify <path>` absorbs the answers
  document a client sent back; `intake status` reports one source's ledger
  state, not the client-facing progress report `/steer:status` renders; and
  `roadmap sync` reconciles milestones, touching no scaffold, unlike
  `/steer:setup sync`. `roadmap` also carries a precondition the other modes
  don't - it is GitHub-only and says so and stops when `/spec/tracker.md`
  declares another tracker. Fourth step of the 7.0 public-surface flip (#584)
  completed.

- **`/steer:help` is now a mode of `/steer:next`, not a skill you type.**
  `/steer:next capabilities` renders the capability menu; `/steer:next` with
  no mode still answers "what should I do now, here?". The menu itself is
  unchanged - `help` survives as an internal renderer (`user-invocable:
  false`) that `capabilities` loads on entry, so it is still built from the
  live skill frontmatter and still never hardcodes a list. Discovery and
  navigation answer near-identical questions, and two front doors for them was
  the split this closes. `next` keeps `Write` for the menu's optional Artifact
  temp path, with every other write still a prose invariant. Typing
  `/steer:help` no longer resolves: the harness rejects a `user-invocable:
  false` skill, and `/steer:sync`'s invocation scan flags a frozen mention in
  a managed repo's prose as an `absorbed-mode` finding for the dev to reroute.
  First step of the 7.0 public-surface flip (#584).

- **`/steer:loop` is model-only,** `user-invocable: false`. An autonomous loop
  is machinery a repo opts into once, not a skill a user browses to: rule
  `53-autonomous-loops` - the boundary prose a looping repo is held to - reaches
  a repo only where `policy/automation.yml` declares `loops: true`, and the
  frontmatter never had to be conditional to match that: going internal takes
  away the typing, not the routing, so a plain-language ask for a scheduled
  sweep still arrives here and the skill's own first step is what refuses a
  repo that never opted in. The capability menu drops its
  hand-written `loop` entry, and `scan-invocations.sh` exempts the skill by
  name for the same reason as `reference` and `report`: rule 53 names it as a
  delegation, and it has no front door a `noncallable-gateway` finding could
  be rewritten to.
- **The automation opt-in is a decision the dev makes, not a file the skill
  writes for them.** It is now `scaffold`'s **first** step, ahead of
  instantiating the workflow: on a repo that has not declared `loops: true`,
  the trade goes to the dev first - unattended API spend per scheduled run,
  draft-PR noise, the PR flow a loop requires - and the marker is written only
  on confirmation, with who decided and when recorded. Arming an unattended
  agent is a repo-level event, so a decision taken in-session also writes its
  `/spec/history/` entry. `verify` now reports a missing marker as a gap that
  closes through that same decision rather than as a file to write; `remove`
  is unchanged.
- The Copilot port of `steer-reviewer` no longer points at a `/steer-loop`
  prompt: that prompt file stops being generated when the skill goes internal,
  so the cross-link would have dangled.
  Seventh step of the 7.0 public-surface flip (#584).

- **A gate that an internal skill can still be reached.** Hiding a skill behind
  `user-invocable: false` is one frontmatter line; giving it a way in is prose
  somewhere else, so the v7 fold could strand one with nothing failing. Check 14
  of `check_standards.py` now partitions every internal skill into exactly one
  of three declared classes: **absorbed** as a mode of one front door (derived
  from that door's `<!-- steer:modes ... -->` marker, never a list), a
  **gateway** an owning skill calls mid-procedure (`spec-scaffold`,
  `tracker-sync`), or **rule-reached** - named by an always-on rule, which is
  the only route to `reference`, `report` and `loop`. It fails on a skill in no
  class, one claimed by two doors, and one carrying both a front door and an
  exemption. The rule-reached exemption asserts its own reason rather than
  recording it: the name must appear in `rules/`, so retiring the rule line that
  reaches a skill fails here instead of stranding it. The set is also
  cross-checked against `MODEL_ONLY` in `scan-invocations.sh`, the same fact in
  a second file that two earlier folds each had to edit by hand.
- **Mode markers can name the skill a mode enters.** A mode named after its
  skill still owns itself (`setup` -> `init`), but one named after what it
  *does* now annotates its owner - `next` carries `capabilities=help` and
  `status` carries `feature=explain`. Those two absorptions renamed the mode to
  read well, which is exactly why a name-match checker would have failed on
  them alone; the alternative, reading the delegation sentence below the table,
  would have made a machine-readable marker depend on prose.

- **The 7.0 invocation renames reach existing repos,** via a migration ledger
  entry that rewrites the thirteen absorbed-skill invocations in place -
  `/steer:init` -> `/steer:setup init`, `/steer:adr` -> `/steer:spec adr`,
  `/steer:explain <id>` -> `/steer:status feature <id>`, and the rest.
  `/steer:setup sync` applies it read-then-propose. Trailing arguments carry
  through the prefix, since the door dispatches on the mode and passes the rest
  on. The entry leaves two sets alone, both excluded from its precondition so it
  stays a true no-op once applied: append-only prose, where a past
  `/steer:adopt` records what was actually run, and the verbatim/generated files
  their own repair path re-copies wholesale in the same sync. Validated against
  a real consumer repo - 52 stale invocations across 32 files, none left after.
  `reference`, `report` and `loop` are deliberately absent: no door absorbed
  them, so no invocation string changed.
- **`scan-invocations.sh` gained an `absorbed-mode` class,** the standing
  backstop for the same renames. It derives the front door from the same
  `<!-- steer:modes -->` markers check 14 reads, under the same two
  restrictions - only a public skill's marker, and an unannotated mode claims a
  skill only when an internal one shares its name - so `roadmap sync` and `work
  status` cannot pollute it. The fix is deterministic rather than a human
  decision, because an absorbed rename changes nothing but the way in; that is
  also why the ledger may rewrite it unattended. `noncallable-gateway` narrows
  to the two true gateways, `spec-scaffold` and `tracker-sync`, whose front-door
  swap does change meaning. A pre-rebrand `/e22-init` now resolves the whole way
  to `/steer:setup init`.
- **The shipped templates stopped emitting invocations a user can no longer
  type** - `mise.toml`, `spec/tracker.md`, `policy/` headers, the CI stage
  scripts, `ws.sh`, the issue-template config, the `spec/.version` header the
  bootstrap skills write. Without this a fresh 7.0 bootstrap would have written
  stale tokens and the next sync would have proposed rewriting files the plugin
  had just created. Two of them were human-facing imperatives that
  `check_standards.py` check 11 does not see, because it scans Markdown and not
  `.sh`/`.toml`/`.yml`.
- Docs: a "what moved where" page listing every rename, what did not change, and
  how to migrate.
  Ninth step of the 7.0 public-surface flip (#584).

- **The tracker gateway now has a core.** `/steer:tracker-sync`'s catalogue was
  split by GitHub domain - core lifecycle, planning, links - which put the
  portable and the GitHub-only in the same file and made "what would a
  non-GitHub tracker have to implement?" unanswerable. It is now split by that
  question instead. `OPERATIONS.md` holds **eight** tracker-neutral ops -
  `find`, `get`, `create`, `update-state`, `claim`, `comment`,
  `link-delivery`, `close`/`reopen` - each keyed off the `steer:*` markers in
  the issue body, which any tracker with a text body can carry. The new
  `OPERATIONS-GITHUB.md` holds everything with no equivalent outside GitHub -
  labels, Issue Types, milestones, native issue fields, parent/related/blocked-by
  edges - and replaces `OPERATIONS-PLANNING.md` + `OPERATIONS-LINKS.md`.
  `/steer:work` and the `/steer:work issues` lifecycle modes now read the core
  file only; the modes that reach past it (`decompose`/`epic`, `triage`'s
  Priority floor, `reconcile`'s label and type normalization,
  `/steer:spec roadmap`, `bootstrap-fields` at setup) name the one op they need.
- **Three renames and one merge inside that core.** `search` -> **`find`**
  (find-or-create is `find` then `create`, and the dedup order lives on `find`);
  `link-pr` -> **`link-delivery`**, which takes the PR *or* the closing trunk
  commit, so a solo-trunk repo records what delivered an issue instead of
  nothing; `update` + `transition` -> **`update-state`**, one guarded
  read-modify-write over the body steer owns, because the managed block and the
  `steer:state` marker were always the same write against the same body (the
  authority table still gates the calls that move state). Marker *names* are
  untouched - `steer:pull-request` and `steer:claimed-by` are on issues in the
  wild, and renaming one would be a migration.
- **`claim` is its own op, not a flavour of `update-state`.** The check it
  carries is a precondition of ownership, not of a state move: folding it in
  would make every unrelated transition assert assignment. The conflict check
  survives unchanged - an already-assigned or already-claimed issue is reported,
  never auto-overridden - and the op also covers assigning a named owner
  (question promotion), which sets accountability without an execution claim.

- **SessionStart registers six hook commands, not nine.** The rule diet left
  the injected payload needing five parts on a typical product repo and six
  where every scope predicate holds, so three of the nine registered commands
  spawned a shell, computed the same partition and exited silent on every
  session start - and again on every `compact`. The registration is now sized
  to the payload: six parts, 10,176 characters spare at the worst case, still
  measured for every profile by `check_context_budget.py`, which fails on a
  dropped rule or a part over the runtime cap. The delivered ruleset is
  unchanged; the part headers now read `part 1/6`. The Copilot-surface tests
  read the count from `hooks.json` instead of repeating it, so the next resize
  cannot leave them asserting silence for parts no session runs.

- **The open-question sweep reported a clean bill of health on a repo with no
  spine.** `/steer:spec questions` gathers questions by grepping
  `spec/vision.md`, `spec/features/*/intent.md` and `spec/PRODUCTIONIZATION.md`;
  on an unmanaged repo those match nothing, and the skill's own "if there are
  none, say so and stop" turned *nothing was searched* into *nothing to
  answer* - the worst shape a check can fail in, because it looks like good
  news. It now requires a stamped spine as step 0 and routes to
  `/steer:setup`, the gate `adr` has always carried. The check lives in the
  skill rather than in the `/steer:spec` front door on purpose: `/steer:issues`
  and `/steer:intake` reach the sweep directly, so a door-level gate would
  leave exactly the callers that pass a spine-less repo to it unguarded. It
  tests `spec/.version` rather than `spec/`, since a bare `spec/` directory can
  be an empty folder or a foreign OpenAPI tree, and it takes no bootstrap
  exception - unlike `adr`, no bootstrap invokes this skill mid-install, so a
  spine-less call is always a direct one.

- **A skill that stops to ask a question now names itself.** Rule
  `00-router` told a skill to name itself on entry and again in its closing
  handoff heading, which left the one shape in between unnamed: a skill that
  pauses mid-flow to ask the question it needs answered writes neither. The
  reader sees a question from nowhere, and cannot tell which workflow is
  waiting on them - or report it as a misroute if it is the wrong one.
- **The always-on payload is back under its 6.6 size.** Rule
  `00-router` drops two restatements - the reason the handoff heading names
  the skill, which Output discipline already gives, and a second "say what
  the session blocked" - with no instruction removed. Every injection profile
  now measures at or under v6.6.0 (code 39,514 against 39,539), which 7.0
  committed to.

## 6.6.0

- **Change size is now change classification: Trivial, Behavioral,
  High-risk.** The old model sized a change by line count - Tiny under ~20
  lines, Small under ~200, then Medium and Large - and line count is the one
  property that says nothing about what a change can break. A 12-line auth
  edit read as Tiny; a 400-line rename read as Large. Rule
  `80-change-size` is now `80-change-class` and classifies by **what the
  change does**: Trivial is no observable behavior change and the PR is the
  work record; Behavioral is observable behavior changing for a user, caller
  or operator, and carries tests plus the owning `contract.md` in the same
  PR; High-risk is the rule 60 list at any size. An arguable class still
  takes the heavier one, and a choice costly to reverse still takes an ADR in
  any class.
- **Issue-first names the two cases that need an issue instead of a size
  threshold.** In a GitHub-adopted repo an issue is required before the first
  mutation for **High-risk work** and for the **six value cases** - a planned
  feature, a tracked bug, work spanning more than one session, work
  coordinated between people, a product decision or acceptance to record, or
  a discovered follow-up. Everything else - a Trivial change, an ordinary
  fix nobody is tracking, spec edits, documentation, generated output,
  lockfiles - lets the **PR be the work record**. This is a relaxation: the
  rule previously reached every implementation-affecting mutation above Tiny.
  The two advisory hooks (`check-write-nudges.sh`, `reconcile-issue-first.sh`)
  follow the new wording; both still only report, and neither blocks. The
  router and commit-autonomy rules stated the retired universal form - "work
  find-or-creates the issue", "the first mutation presupposes an active
  issue" - and now both say "where Issue-first requires one", so no rule
  contradicts the relaxed one.

- **Five rules leave the always-on payload.** Housekeeping, context hygiene,
  Artifacts and design sources no longer ship in every session's SessionStart
  context: each was already owned in full by a reference document
  (`HOUSEKEEPING.md`, `CONTEXT-HYGIENE.md`, `ARTIFACTS.md`,
  `DESIGN-SOURCES.md`) and by the skill that loads it - `/steer:tidy` for
  housekeeping, every rendering skill for Artifacts, `/steer:reference` for
  the other two. The router gains one short paragraph naming what moved and
  where, so the model routes there instead of improvising, and keeps the two
  context lines that bind no particular skill: delegate a heavy sweep and
  bring back the result, and route a durable fact to its home on disk rather
  than offering to keep it in private session memory. The spec rule keeps a
  short UI paragraph pointing at `/steer:reference design-sources`.
- **Rule `53-autonomous-loops` is now opt-in.** It carries
  `inject-when=automation-optin`, a new scope predicate that is true only when
  the consumer repo declares `policy/automation.yml` with `loops: true`. It is
  the one predicate that fails **closed**: the rule governs machinery a repo
  only has once it has asked for it, so a repo running no loop pays nothing
  for the rule. `/steer:loop scaffold` now writes that declaration alongside
  the workflow, `verify` reports it as a gap when missing, and `remove` drops
  it. An e22 app repo's always-on payload falls from 66,026 to 58,412
  characters; a knowledge folder's from 27,060 to 24,827.

- **The house stack is now an org pack a repo can decline.** Rules
  `10-stack`, `12-stack-infra` and `15-commands` named one organisation's
  tools - Next/TS/Tailwind, Drizzle, OpenTofu on AWS, pnpm/uv, SSM Parameter
  Store - and shipped to every managed repo whether or not it was on that
  stack. They are now the **e22 org pack**, selected by `policy/org.yml`'s
  `pack:` key through a new `org-e22` scope predicate. An **absent** file
  reads as `e22`, so an existing repo receives exactly what it did before;
  declaring any other value drops the pack. A migration-ledger entry seeds
  the file on `/steer:sync` so the choice becomes visible and editable.
- **The core rules name no vendor.** Secrets handling says deployed secrets
  live in "the declared store" - the org pack's, or an ADR's - instead of
  naming SSM Parameter Store; the baseline patterns rule states each pattern
  as a principle and the pack carries its default-stack instances (TS
  `strict`, Drizzle Kit, Server Components, Sentry, the lockfile set). Both
  moved into `10-stack`, along with the deployed secret-store default.
- **`inject-when` markers compose with `&` for AND.** `12-stack-infra` needs
  "does IaC **and** follows the pack", which the existing `|` (OR) could not
  express. AND binds loosest, so `a&b|c` reads as `a AND (b OR c)`. Payload
  for a repo that declares another pack: 58,820 -> 52,660 characters; an e22
  repo is unchanged by design (58,412 -> 58,820, the cost of stating the pack
  boundary in the rule).

- **Five rules about finishing a change become one.** `50-definition-of-done`,
  `51-verify-loop`, `55-drift-gates`, `75-compliance` and `99-end-of-session`
  are now `50-done`, with the Definition of Done up front and Verify loop,
  Drift gates and the End-of-session checklist as sections under it. The five
  DoD items, the drift-class list the scaffold's PR template mirrors and every
  checklist item are carried verbatim or tightened, and those three headings
  keep the names other rules and skills already cite. `75-compliance`'s
  "Audit-aligned delivery" heading does not survive the fold: its
  SOC 2 / ISO 27001 paragraph is now unheaded text inside Drift gates, and the
  evidence-chain list it carried is left to `TRACEABILITY.md`, which holds it
  in full. A cross-reference now reads
  `` `50-done` § Drift gates ``. An e22 app repo's payload: 58,820 -> 56,234
  characters.

- **Secrets handling folds into high-risk; hotfix folds into gates.** Secrets
  were already declared a high-risk area by the first line of their own rule,
  so `70-secrets` is now `60-high-risk`'s *Secrets handling* section - the
  never-commit rule, the local `.env` bootstrap and "deployed secrets live in
  the declared store", unchanged. `62-hotfix` becomes `61-gates`' *Hotfix /
  incident fast-path* section: the objective entry condition, what the lane
  relaxes (ceremony and ordering, never authority) and the mandatory
  follow-up, with the step-by-step procedure left to `/steer:work --hotfix`,
  which is where it is executed. `61-gate-prompts` is renamed `61-gates`. A
  cross-reference now reads `` `60-high-risk` § Secrets handling `` or
  `` `61-gates` § Hotfix ``. An e22 app repo's payload: 56,234 -> 54,718; a
  knowledge folder pays 312 more (25,016), the cost of hotfix moving into an
  always-on file.

- **The three rules about earning a line become one.** `03-responses`,
  `08-code-comments` and `87-output-discipline` are now `03-output`:
  *Output discipline* as the lead, *Responses* and *Code comments* as sections
  under it. Two of `87`'s four bullets were pointers at the other two rules
  ("keep responses tight (see Responses)", "comments are the exception (see
  Code comments)") and disappear with the boundary that made them necessary;
  its other two - least code that does the job, lean durable prose - are now
  the rule's opening. Headings keep the names other rules and skills cite, so
  a reference reads `` `03-output` § Responses ``. An e22 app repo's payload:
  54,718 -> 53,912; a knowledge folder pays 906 more, since code comments now
  ride in an always-on file.

- **The four spine rules become one, and the detail they duplicated moves to
  the reference that already held it.** `30-spec-workflow`,
  `31-decision-capture`, `32-living-docs` and `92-user-facing-copy` are now
  `30-spec`, with *Durable decisions*, *Living documentation* and the
  internal-ids and polyrepo clauses as sections. Two blocks left the always-on
  payload rather than folding: the greenfield / prototype / solo-trunk /
  adopt walkthrough, which is `/steer:setup`'s job and lives in full in
  `SPEC-FRAMEWORK.md` (the rule now states bootstrap-first and routes), and
  the six-bullet living-docs artifact map, compressed to one sentence naming
  every destination with the routing table left in `TRACEABILITY.md`. The
  polyrepo paragraph, which both `30` and `32` carried, is now written once.
  An e22 app repo's payload: 53,912 -> 50,717; a knowledge folder 25,922 ->
  23,231.

- **Commit autonomy, deployment and worktrees become `45-delivery`.** One rule
  covering how work reaches users: *Commit autonomy* (the two declared modes,
  Conventional Commit subjects, the changelog fragment, CI watched to green,
  the merge as the gate), *Deployment & environments* (the repo's
  `policy/delivery.yml` model plus the observability, rollback and
  secrets-at-rest baselines) and *Parallel worktrees*, cut to the three things
  an agent must do without reading anything - trust the worktree, start
  services through `mise`, clean up what you started - with the isolation
  mechanics left in `CONVENTIONS.md`. The solo-trunk graduation gate and
  waiver keep one sentence; their mechanics stay in `GATES.md` and
  `/steer:protect`.
- **Deployment stops being separately scoped.** It carried
  `inject-when=has-iac|has-apps`; as a section of a `code-project` rule it now
  reaches a library or CLI repo too, which is correct rather than noisy -
  `policy/delivery.yml` already says `environments: []` for a repo that
  deploys nowhere, and the rule follows the file. The now-dead
  `has-iac|has-apps` exemption is removed from the Copilot generator. An e22
  app repo's payload: 50,717 -> 48,007.

- **Tracker rules trimmed, and the GitHub arm stays its own file.**
  `35-issue-tracker` is renamed `35-tracker` and both it and `36-issue-first`
  are cut to what a session acts on. They are deliberately **not** merged: an
  `inject-when` marker is per file, `35` is `code-project` and `36` is
  `tracker-github`, so one file would either ship issue-first prose to every
  non-GitHub code repo or drop the client-agnostic tracker rule from them. The
  epic requires the GitHub arm to stay scoped, and #583 says the payload
  number is the gate rather than the rule count - a merge would cost bytes on
  the repos it does not apply to and save none on the ones it does.
- **Coverage folds into testing.** `41-coverage` becomes a paragraph of
  `40-testing`: coverage is a signal rather than a target, cover what you
  touch, a drop on changed code is drift, and CI gates changed-line coverage
  only. An e22 app repo's payload: 48,007 -> 46,971.

- **The router absorbs not-the-gate and self-report, and roles is trimmed.**
  `95-not-the-gate` and `97-self-report` are now sections of `00-router`:
  *You are not the gate* unchanged in substance, and *When steer itself
  misbehaves* cut to the defect classes, the `/steer:report` route and the
  auto-file behaviour, since the scrubbing detail is the skill's. `05-roles`
  keeps both audiences, the PO posture and the unchanged productionization
  gate, with the parenthetical toolchain names and the BUILD-STATUS mechanics
  dropped. This is the last fold row: 38 rule files at the start of 6.6, 18
  now. An e22 app repo's payload: 46,971 -> 45,941.

- **The surviving rules keep the sentence a session acts on and name the
  reference for the rest.** Folding alone returned about half the saving the
  release targets, because a fold removes duplicated pointers rather than
  prose. This pass moves the self-contained detail out of the always-on
  payload to the reference document that already carried it in full: the mise
  task-ordering and auto-install mechanics and the per-profile task layouts to
  `CONVENTIONS.md`, the worktree isolation mechanics and the deployment
  baselines' rationale likewise, the solo-trunk waiver procedure to
  `GATES.md`. Every rule keeps the operative line - trust the worktree, keep
  `dev:setup` green, the three deployment baselines, the graduation trigger -
  and points at the reference for the mechanics. Nothing that a session must
  do without loading anything was moved.
- **Payload, end of the 6.6 rule diet.** An e22 app repo: **66,026 ->
  41,550** characters (-37%); an infra repo 67,870 -> 43,334; a knowledge
  folder 27,060 -> 20,647; an app repo that declares another org pack 36,660.
  Rule files: 38 -> 18. That is short of the release's ~34,000 target, and
  deliberately so: the remaining payload is the text a session has to act on
  directly, and the next 7,500 characters would have to come out of the gates
  table, the drift-class list the PR template mirrors, and the end-of-session
  checklist - behaviour, not duplication.

- **Fixed: the docs pages that describe rule scoping caught up with the rule
  diet.** `repository-contract.md` still claimed "only four expressions gate a
  shipped rule" and named the composite `has-iac|has-apps` - there are six
  expressions, no shipped rule uses `|` any more, and `has-apps` gates nothing
  since deployment became a section of the `code-project` rule `45-delivery`.
  `hooks.md` carried the same dead composite as its live example of OR
  composition. `known-limitations.md`'s knowledge-work section listed an
  inject set of fourteen rules, eleven of which no longer exist; the real set
  is six, and the page now says so and points at `rules:preview --knowledge`
  as the authority. It also said the comment-density hook fires above a third
  of a file's lines - the block tier retired in 6.5 and the one remaining
  threshold is a fifth, as `hooks.md` already said.
- **The org pack and the Copilot precondition mechanism are documented.** A
  new "Org packs" section in `repository-contract.md` covers `policy/org.yml`,
  what `pack: e22` delivers against what the vendor-neutral core keeps, and
  why an absent file means `e22`. `copilot-support.md` gains the
  `SCOPE_PRECONDITIONS` mechanism - the inline "Applies only to a repo on the
  e22 org pack" blockquote - which is the flat artifact's answer to a trait no
  `applyTo` glob can express, and the gate that keeps a new token from
  shipping unqualified.

- **Fixed: a read-only session no longer talks itself out of routing.** The
  most common ask steer handles - "fix issue #N" - misrouted about one run in
  three when the session had no `Write`/`Edit`/`Bash`, measured across six
  runs of the `routes-fix-issue-to-work` eval. The failing runs answered as a
  generic assistant, sometimes naming `/steer:work` as the owner first and
  then doing its job by hand: a correct diagnosis, patch and regression test,
  with `Skill` called zero times, so nothing was claimed, branched or
  recorded. Rule `00-router` already forbade both halves in two separate
  bullets, but neither stated the combination that is the actual failure - a
  read-only session is what makes answering by hand feel helpful rather than
  like a skipped step. The read-only bullet now names that rationalization
  verbatim and says what it costs. Pre-existing, not a 6.6 regression: `main`
  and the rule-diet chain scored identically before the fix.


## 6.5.0

- **`/steer:audit code` takes an optional `--since <ref>` diff scope.** An
  unscoped sweep reviews a corpus that mostly has not changed in years, so it
  always finds *something*, each run finds a *different* something, and the
  finding count never trends down however much gets fixed - which makes "audit
  until a round is clean" a wait on a stochastic sampler rather than on the
  work. `--since <ref>` bounds the reviewers to what `git diff <ref>...HEAD`
  changed plus each changed file's counterparty surfaces (a changed skill's
  rule, a changed rule's skills, a changed module's tests), so the surface is
  finite and shrinks as it is repaired. Whole-repo stays the default: a
  periodic standards pass is supposed to see the whole tree. Under a scope each
  reviewer is handed the file list explicitly rather than the ref (a reviewer
  that reads the whole tree while believing it is scoped produces exactly the
  findings the scope excluded), a finding must implicate a changed file, and
  anything else is reported as a one-line pre-existing count - never ranked,
  never the headline. The report header states which scope ran, so a bounded
  sweep cannot be read as a clean bill of health. `spec` mode takes no scope:
  as-built-vs-intended is a question about the whole spine.

- **A repo now declares how it delivers, in `policy/delivery.yml`, and rule 52
  follows it.** The deployment rule used to *impose* one model on every managed
  repo - AWS, `non-prod`/`prod`, a reviewed `main -> prod` promotion - so a repo
  that deploys somewhere else, or nowhere at all, was handed an always-on rule
  that was simply false about it, with no way to say so short of ignoring the
  rule. The new scaffold file declares the facts instead: `environments`,
  `deploy_on_merge`, `production_gate` (`prod-branch-pr`, `github-environment`,
  `manual` or `none`), `review_apps`, and `observability`. It is seeded with
  today's org defaults, so nothing changes for an existing repo, and a migration
  ledger entry writes it into already-bootstrapped repos - reconciling the
  values against what the repo demonstrably does rather than assigning it the
  default, and saying which values were inferred and from what.
  `/steer:protect` reads `production_gate` and stops proposing a `prod` branch
  to a repo whose gate lives elsewhere, saying plainly that it cannot verify a
  gate outside branch protection. The AWS shape and the reasoning for gating
  prod on a branch move to `/steer:reference conventions`, where the rule points
  for them. **Merge and deploy stay human in every model**: a `production_gate`
  value declares *which* human step applies, never that there is none.
  An empty `observability` list is allowed and means "not wired yet" - steer
  flags unobservable as a gap to close, not a rule broken.

- **`/steer:work promote` owns the production promotion PR.** Rule 52 mandated a
  reviewed `main -> prod` promotion and `/steer:protect` configured the branch,
  but no skill ever opened the PR - so the one delivery step with a mandated
  shape had no owner, and the consumer changelog cut that belongs to it had to
  be run by hand. `promote` is a subcommand of `work` rather than a release
  skill of its own: it is delivery, and `work` already owns branch -> PR ->
  watch. It is the one unit of work there that is **not issue-scoped** - what
  ships is everything already merged, so it is exempt from `work`'s tracker
  read and its issue find-or-create. It reads `policy/delivery.yml`'s
  `production_gate` first and only drives `prod-branch-pr`; under
  `github-environment` or `manual` it reports what is unreleased and stops,
  because approving a deployment is the human's own action and there is no PR to
  open, and under `none` it says the repo declares no production. It refuses to
  create a missing `prod` branch itself - an unprotected `prod` is a gate that
  looks real and is not - and points at `/steer:protect`. The changelog cut
  lands in **its own PR to the default branch**, not inside the promotion PR:
  `.changes/unreleased/` lives on the default branch, so a cut that existed only
  on `prod` would leave the fragments pending to be cut again and the two
  `CHANGELOG.md` files permanently divergent. Re-running `promote` after that
  merges opens the promotion PR, and a second run updates the open PR rather
  than opening another. **Merging it deploys production and stays the human
  gate** - `promote` never merges, never deploys, never pushes to `prod`.

- **Subagents now receive a short digest of the standards that bind them.** The
  always-on ruleset is delivered as SessionStart context and a subagent inherits
  none of it - the Agent tool starts a fresh conversation - so a
  `general-purpose` subagent editing code during `/steer:work` ran with no
  scope, testing, secrets or gate rules at all, and `steer-reviewer` audited a
  slice against standards nobody had handed it. Rule `26-context-hygiene`
  actively steers heavy work *to* subagents, so that was not a marginal share of
  steer-governed work. A new `SubagentStart` hook injects a ~1.6 KB digest as
  `hookSpecificOutput.additionalContext`: stay in the scope you were given,
  report out-of-scope findings instead of acting on them, follow the patterns
  already in the file you touch, tests come with the change, run the checks your
  change implicates, never commit a secret, never merge or deploy or push to a
  protected branch, and say plainly what you did not do. **A digest, not the
  ruleset** - the full payload is ~60,000 characters and would be paid per
  spawn, defeating the point of delegating for a fresh window; anything more
  specific is one `rules/` read away, and the digest says so. The matchers are
  the safety boundary: `^general-purpose$` and `^steer:steer-reviewer$` only,
  anchored because a plugin-scoped id puts the colon on the regular-expression
  path. `Explore` and `Plan` read and propose, pay nothing today, and stay that
  way - the hook re-checks the agent type itself rather than trusting the
  matcher, so widening one in `hooks.json` cannot silently start injecting into
  every subagent. Fail-open throughout, and a hook test caps the digest at 2,048
  bytes so it cannot quietly grow back into the ruleset.

- **The shipped workflow templates' action pins are kept current on a
  schedule.** `anthropics/claude-code-action` was pinned at v1.0.231; the other
  four actions were already at their current release. Dependabot cannot
  maintain these pins - its `github-actions` ecosystem scans only
  `/.github/workflows` and a root `action.yml`, with no escape hatch for a
  templates tree - so what rots is the *initial* pin a freshly bootstrapped
  repo receives (a consumer's own shipped `dependabot.yml` takes over from
  there). `template-pin-refresh.yml` now resolves each pinned tag's successor
  weekly and opens one human-reviewed PR, bump-up only and never auto-merged,
  the same shape `version-policy-refresh.yml` already uses for the EOL floors.
  Nothing gates pins at build time: a stale pin is a PR waiting to be opened,
  not a red build. The resolver deliberately ignores a moving major tag
  (`releases/latest` returns `v1` for `claude-code-action`, a tag whose commit
  changes under a pin) and fails loudly on a lookup error, so "could not ask
  upstream" can never read as "nothing to do".

- **Cross-agent parity now stops at skills and prose - the Copilot CLI hook
  variant is retired.** `hooks/copilot-hooks.json`, its generator
  (`gen_copilot_hooks.py`), its byte-equality drift gate
  (`check_copilot_hooks.py`) and the `STEER_HOOK_TARGET=copilot` branches inside
  the hook scripts are gone, and the Copilot plugin manifest no longer declares
  a `hooks` path. A second hook manifest cost a generator, a gate, a per-hook
  porting decision and a softened `ask` envelope on every dual-target script -
  for a surface steer never promised parity on, carrying gates that were
  *ported, not proven* (whether the Copilot CLI even exports `CLAUDE_PLUGIN_ROOT`
  was never verified). What replaces it is an honest statement: **hook
  enforcement is guaranteed on Claude Code only.** The Copilot CLI takes the
  standards from the committed `.github/copilot-instructions.md`, and Copilot
  Chat in VS Code keeps running the plugin's `hooks.json` directly - the ruleset
  injector still recognises its payload shape and answers with the JSON envelope
  it reads - but incidentally, with no parity promise. The generated
  `.agents/skills/` tree, the Copilot instructions and the custom agents stay
  first-class, generated and gated.

- **ASCII everywhere stays a rule; its runtime enforcement goes.** The
  `PreToolUse` write gate (`check-ascii-writes.sh`), its `hooks.json`
  registration and its hook tests are removed, and rule 85's bullet no longer
  claims a hook denies the character - the convention is unchanged and
  reviewers catch strays. A deterministic style preference does not need a
  per-keystroke gate in every session: the hook could not see Bash heredoc
  writes anyway (the gap #568 proposed to close with a CI backstop, now closed
  as won't-fix), and the two guards that actually protect a consumer repo are
  kept - the bundled templates are still swept for typographic characters, so
  `/steer:init` can never install a file that breaks the rule it ships, and the
  character table still has to agree with the bulk pattern that scans it. The
  table moved with its remaining caller: `hooks/lib/typographic.sh` is now
  `scripts/typographic.sh`, repo tooling behind `mise run check-ascii`, and
  ships nothing. `steer:allow-typographic` keeps its meaning as the declared
  exception, now read by a reviewer or a repo's own sweep rather than a hook.

- **The comment-density notice is advisory only; its blocking tier is gone.**
  `check-comment-density.sh` kept two tiers: an advisory notice from a fifth of
  a file's non-blank lines, and a `decision: "block"` above a third that
  re-fired on every write while the file stayed over, capped at three. The block
  ran on `PostToolUse`, where the write has already landed - so it bought
  loudness, not enforcement, and the PR review was the wall either way. One
  threshold remains, at a fifth, emitting `additionalContext` once per file per
  session; rule 08 says advice rather than "blocks above a third". Two pieces of
  machinery go with the tier: the block cap and its recover/regress marker
  resets, which existed only to stop a blocking notice nagging, and the
  `BLOCKED:` text prefix the Copilot CLI got in place of a decision field. The
  `steer:allow-comments <reason>` waiver still silences the notice and still
  requires its reason - but with nothing to escape, its `#`/`//`-only parser
  (#576) stops mattering, which is why that issue closes as won't-fix.

- **The Definition of Done is five items, not thirteen.** It had grown into a
  second copy of the ruleset: comments, coverage, the changelog fragment, the
  tracker ref, the issue and its `steer:state`, ADRs, drift classes, high-risk
  scoping and PR approval were each restated there as well as in the rule that
  owns them - so a policy change had two places to land and a reader had two
  wordings to reconcile. It now carries only what "done" means: intent
  understood, appropriately tested, CI green, the contracts and docs this change
  **actually affected** updated (not a survey of every artifact), and merge and
  deploy through the required human gates. Everything else is **named, not
  repeated**, with a pointer to its owning rule. Two clauses that lived nowhere
  else moved rather than being dropped: "follow the patterns already in the
  touched app/package" is now a practices bullet, and the issue's `steer:state`
  reflecting reality is now part of issue-first. Rule 99's end-of-session check
  stops re-listing the items, and the scaffold PR template says which rules its
  testing aids serve. The hotfix exception is unchanged: deferred to the
  post-incident follow-up, never waived.

- **The rotted-question escalation no longer gives GitHub-only advice on a
  non-GitHub tracker.** `check-open-questions.sh` escalates a blocking question
  left open past the staleness threshold and told every repo to "promote (assign
  its owner via tracker.md)", closing with "promotion files a `spec-question`
  issue and assigns the owner role via the `owners:` map". Both are GitHub
  Issues operations: on Jira, Linear, `none-yet`, or a repo with no tracker
  declared, no issue gets filed and there is no `owners:` map to assign from, so
  the loudest notice steer emits was wrong every session. The hook now resolves
  the tracker system once (via the existing `steer_tracker_is_github` predicate,
  which fails open, so an ambiguous polyrepo member keeps today's wording) and
  switches the promotion advice to the manual path - open the work item in the
  declared tracker, then write its ref into the question's `tracker:` field.
  The escalation itself is unchanged in every tracker: only the advice differs.
  The GitHub line also now names the resolved tracker path rather than a
  hard-coded `tracker.md`, matching the footer and pointing an OpenSpec repo at
  `openspec/steer/tracker.md`.

- **`/steer:protect` no longer refuses a repo whose tracker is not GitHub
  Issues.** Its first precondition read `/spec/tracker.md` and stopped unless
  `system: github`, so a product with GitHub-hosted code and a Jira, Linear, or
  not-yet-declared tracker could not set up branch protection at all - it lost
  the server-side PR gate for a reason unrelated to protection. The dependency
  was never the tracker: it is a GitHub **remote**, which the skill's own
  `owner/repo` precondition already resolves and already fails cleanly on. That
  precondition is removed, leaving `gh auth status` and the remote as the two
  real ones, with the reasoning recorded inline so it cannot be reintroduced.
  The `/steer:init` and `/steer:adopt` next-action rows that gated the same
  recommendation on "GitHub tracker" now say GitHub remote.

- **The hook test suite now passes on WSL2.** `scan-prereqs.sh` fingerprints WSL
  from two host facts - `WSL_DISTRO_NAME` and a `microsoft` match in
  `/proc/version` - and the suite's "Linux, no WSL" case controlled neither: it
  faked `uname` but inherited the real environment variable, and nothing could
  stub the file. On the sanctioned Windows setup a clean checkout therefore ran
  red (`prereqs: os Linux (no WSL) -> linux`, got `wsl2`) while passing on macOS
  and non-WSL Linux. The probe now reads `${STEER_PROC_VERSION:-/proc/version}`,
  a seam the harness stubs per case, and the three OS cases each pin both
  signals - so the no-WSL case unsets the variable and points at a plain kernel
  string, and a new case covers the `/proc/version` signal on its own. Runtime
  detection is unchanged: with the variable unset, the probe reads the real file.

- **`/steer:sync` no longer turns away the OpenSpec repos sent to it.** Rule 33,
  the unmanaged-repo session check and the v6.4.0 migration ledger all route an
  `openspec` repo carrying pre-fold steer artifacts to `/steer:sync` - whose own
  entry gate admitted `damaged` and `managed` only and redirected everything
  else back to `/steer:setup`, which sent it to sync again. The one documented
  way to apply that migration was a loop. Sync now admits `openspec` and states
  what it means there: it reconciles steer's surface only - the scaffold and the
  three artifacts under `openspec/steer/` - and treats `spec/**` as off-limits,
  since writing a `spec/` spine or a `spec/.version` stamp is the competing spine
  rule 33 exists to prevent. Two consequences follow and are written into the
  steps: an `openspec` repo reads as `unstamped` by design, so the whole ledger
  walks by precondition on every sync (the precondition is the safety mechanism,
  and every entry is idempotent), and the sync's record is the PR description,
  because rule 33 makes the OpenSpec archive that repo's action history.
  `openspec-setup` is unchanged - steer's side is not laid down yet, so it still
  instantiates the tracker per setup's row rather than syncing. A routing eval
  case covers the misroute, with a fixture whose spine state is `openspec`.

- **The Copilot instructions no longer tell every repo it runs on OpenSpec.**
  `.github/copilot-instructions.md` is a flat, always-on file with no
  conditional-injection mechanism, so a rule the Claude hook gates by predicate
  shipped to every consumer with its marker simply stripped. Rule 33 therefore
  told a native `spec/` repo "This repo carries an `openspec/` spine, so
  **OpenSpec owns the spec artifacts**" and "Never create
  `spec/features/<id>/intent.md` here" - flatly contradicting the unqualified
  Spec workflow rule in the same file. The generator now states a trait-scoped
  rule's precondition under its heading ("Applies only to a repo whose spec
  spine is OpenSpec ... skip this section entirely"), which the reader can check
  and which is simply true on the repo the rule is for. `has-iac` and
  `tracker-github` get the same treatment; `12-stack-infra` keeps its
  path-scoped `instructions/` file, where `applyTo` already gates it.
  `check_copilot_instructions.py` now **fails** on a rule whose `inject-when`
  token is neither qualified, routed to a scoped file, nor recorded as
  deliberately unqualified with a reason - so the next trait-scoped rule cannot
  ship unqualified by default, which is how this one did.


## 6.4.0

- **A repo can now drive its spec spine with OpenSpec and keep every other
  standard.** steer assumed one spine layout - `spec/features/<id>/intent.md` +
  `contract.md` - so a repo using OpenSpec (Fission-AI) got the worst of both:
  rule 30 told every session to write artifacts in a place the repo does not
  use, and `check-unmanaged-repo.sh` read the missing `spec/` as *unmanaged*
  and served the full greenfield bootstrap card at every session start,
  pushing `/steer:init` - which would have laid a competing spine next to
  `openspec/`. The fix is a scope predicate, not a second plugin: a new
  `has-openspec` token (structural marker required - `openspec/project.md`,
  `openspec/specs/` or `openspec/changes/`, since a bare `openspec/` directory
  proves nothing, exactly as `spine.sh` refuses to read a bare `spec/` as a
  spine) gates a new rule `33-spec-workflow-openspec`, which remaps the spec
  artifacts onto `/opsx:propose` / `apply` / `archive` and states plainly that
  every other rule - stack, testing, coverage, Definition of Done, issue-first,
  drift gates, secrets, compliance, change size - is unchanged. The bootstrap
  notice swaps to a short OpenSpec orientation instead of the greenfield card.
  Rule 30 is deliberately left unmarked rather than paired with a negated
  token - a marked rule is skipped wholesale in knowledge-work mode, where the
  injection banner promises spec-workflow still applies - so rule 33 overrides
  it in prose and both are delivered together. Repos without `openspec/` pay
  nothing: the measured `code` profile is unchanged.

  **ADRs, the tracker declaration and the app guide stay steer's, and live
  under `openspec/steer/`.** OpenSpec models none of them: a change's
  `design.md` is per-change and is archived with it, so it cannot hold a
  decision that must outlive the change; the tracker declaration is what
  issue-first enforcement reads; and the app guide is living documentation
  rather than a spec artifact. Parking them in a thin `spec/` beside
  `openspec/` would leave such a repo with two spine directories and no way to
  tell which was truth, so they sit in one namespaced place instead. The
  `steer/` segment is load-bearing rather than decorative: `openspec/` is
  written by a third-party CLI - `openspec update` regenerates
  `openspec/AGENTS.md` wholesale, and `openspec archive` relocates whole
  change directories - so a flat `openspec/decisions/` would be one upstream
  release away from a collision, while a namespaced subtree that upstream will
  not claim is not. **Native repos are untouched:** `spec/` still resolves
  exactly as before, and the whole feature is inert without an `openspec/`
  marker.

  The path is resolved in **one** place - `steer_tracker_file` /
  `steer_decisions_dir` in `hooks/lib/scope.sh`. Every issue-first hook
  (`check-write-nudges`, `check-bash-actions`, `reconcile-issue-first`) already
  reached the tracker through `steer_tracker_is_github` rather than by naming
  the path, so redirecting that one helper moved all of them; only
  `scan-capabilities.sh` and `workspace-snapshot.sh` needed touching. The
  resolvers **assign** rather than print, because they sit on the PreToolUse
  hot path where a command substitution would fork a subshell on every tool
  call. Skill bodies keep their native `spec/` prose and rule 33 states the
  override, the same pattern that already lets rule 33 override rule 30 - 28
  skills did not have to be edited to move these artifacts.

  **`steer_spine_state` gained two outcomes rather than a second bypass.**
  `openspec` (steer's artifacts present) and `openspec-setup` (an `openspec/`
  spine with steer's side not laid down yet) are tested first, because such a
  repo may have no `spec/` at all - which the old ladder read as `unmanaged`,
  i.e. the full greenfield bootstrap card pushing an init that would lay a
  second, competing spine. Making it a state instead of a special case in
  front of one caller is what keeps `/steer:doctor`, `/steer:sync` and
  `/steer:audit` answering the same question the same way. A `MIGRATIONS.md`
  entry carries across any repo that already holds these artifacts in a thin
  `spec/` beside `openspec/`, and until it runs the session is told so
  explicitly rather than silently reading a different `tracker.md` from the
  one being edited.
- **An OpenSpec repo is no longer pushed at `/steer:init` from the write path,
  and the app guide follows the other steer artifacts.** Moving the ADR log and
  the tracker declaration under `openspec/steer/` left three places still
  reasoning about the native spine, two of which were real defects rather than
  stale wording:

  - **`check-write-nudges.sh` pushed the competing bootstrap at write time.**
    Its spine dimension fires on any state that is not `managed`, so an
    OpenSpec repo - a *complete* spine, just not steer's - was told it had "no
    `/spec` spine" and pointed at `/steer:init` on the first source write. The
    SessionStart notice had already declined to say that; the write-path nudge
    said it anyway, later in the session, where nothing contradicted it.
    `openspec` is now excluded alongside `managed`, `openspec-setup` gets a
    note naming the missing tracker template instead of a bootstrap, and the
    scaffold clause - which still applies, since the toolchain is wanted here
    too - gained a variant that asks for the bundled scaffold directly rather
    than via `init`.
  - **`/steer:sync` would have recreated a stray `spec/`.**
    `scan-capabilities.sh` reported the `app-knowledge-docs` capability from a
    hard-coded `spec/app/README.md`, so on an OpenSpec repo it read `absent` -
    and sync *repairs* an absent capability by creating the file, on the very
    repo that had just moved out of `spec/`. The app guide now resolves through
    `steer_app_docs_dir` to `openspec/steer/app/`, and the migration entry
    moves it with the other two.
  - **The issue-first nudges named a file the repo does not have.** Four
    user-facing strings hard-coded `/spec/tracker.md` while the *gating* read
    the resolved path - so the text taught the wrong location for the file it
    was enforcing. They interpolate `steer_tracker_rel` now.

  `/steer:setup`'s routing table also gained rows for the two OpenSpec states,
  since it had none and could not have routed them anywhere sensible.
- **Typographic characters are now denied at write time, not just discouraged
  in prose.** Rule 85 has always said ASCII belongs in code and values - em
  dashes, curly quotes, ellipsis, arrows and non-breaking spaces are for prose
  and docs - but it was a bullet in an always-on ruleset, and always-on prose
  is exactly what a long session drifts past. The cost was not cosmetic: an
  AWS resource name or `description` carrying an em dash is rejected by the
  API's validator, so the break surfaced at deploy time rather than at the
  keystroke that caused it. A new `PreToolUse` hook,
  `check-ascii-writes.sh`, inspects only the text a `Write` / `Edit` /
  `MultiEdit` / `NotebookEdit` *introduces* and **denies** the write, naming
  each offending character with its codepoint and the ASCII substitute
  (`em dash U+2014 -> -`), so the rewrite is one step instead of a guess. It
  is a deny rather than a notice for the same reason `check-version-pins.sh`
  is: the check is deterministic, a `PostToolUse` notice cannot unwrite the
  file, and a mechanical fixup is unsafe - rewriting a curly quote inside a
  string literal can break its quoting. Copilot CLI gets an `ask` instead, as
  with every other gate there.

  **It is comment-aware, and that is the whole design.** Rule 85 permits these
  characters in prose, and the bundled scaffold depends on that - every
  `mise.toml`, `compose.yaml` and CI script opens with a typographic header
  comment, because the Code comments rule asks for one. So comments are
  stripped before the scan and only value positions are inspected; a header
  comment is never flagged. Every stripping heuristic is biased to over-strip
  (a `//` is only a comment when it does not follow a `:`, so a URL survives),
  because a missed character merely leaves the always-on rule in force while a
  false deny is what gets a gate switched off. Scope is `implementation` and
  `operations` files with a known comment syntax, plus `.hcl`; documentation,
  the `/spec` spine, lockfiles, generated output and unrecognized file types
  are untouched.

  **Non-English copy is deliberately safe.** Only the enumerated rule-85 set
  matches - dashes, curly quotes, ellipsis, bullet, arrows, non-breaking and
  thin spaces. Accented Latin letters, guillemets, CJK and emoji are not in it
  and never trip the gate. A deliberate character (a fixture asserting one, a
  Unicode table) is declared with `steer:allow-typographic` in the same
  content, mirroring `steer:allow-pin`.

  **The bundled templates were carrying the bug they now prevent.** Eighteen
  shipped templates held em dashes in value positions - `mise.toml` task
  `description` strings, `ci-*.sh` notice text, GitHub issue-form labels and
  dropdown options, workflow step names - so `/steer:init` and `/steer:adopt`
  would have written files this very gate then denied. Those are corrected to
  plain hyphens; comment lines are untouched. A fixture case runs the hook's
  own stripper across every non-Markdown template and fails if one regresses,
  so the templates cannot drift back.

  **Known gap:** writes performed through `Bash` heredocs are not inspected,
  the same documented bypass `check-version-pins.sh` carries.

  **Along the way: a broken `jq` no longer silently disables a gate.**
  `steer_have_jq` promised "a usable `jq` on PATH" but only tested presence, so
  a `jq` that is installed yet cannot execute - a half-installed or
  architecture-mismatched build, a shim - took the `jq` branch, returned an
  empty payload, and every hook reading its input through that helper fell
  through to its fail-open exit instead of degrading to the grep fallback
  written for exactly that case. It now probes execution as well, once per
  process and cached, so the fallback stays reachable. This affects
  `check-version-pins.sh` and the write-path nudges as much as the new gate.
- **The bundled scaffold no longer teaches the comment habit rule 08 forbids.**
  Rule `08-code-comments` has said "why-only" since v6.1.0, but the templates
  `/steer:init` and `/steer:adopt` instantiate were themselves comment-heavy -
  `changie.yaml` at 53% comment lines, `scripts/ci-changelog.sh` at 40%,
  `mise.toml` at 32% - so the first thing a managed repo saw was the density
  the rule tells it to avoid, and new code was written to match the file it
  landed in. The essays are gone; what they said is not lost, because nearly
  all of it was already in `templates/reference/CONVENTIONS.md`:

  - **`scripts/ci-changelog.sh`** carried a twenty-line header restating
    CONVENTIONS' "Changelog" section almost verbatim (what counts as shipping,
    what satisfies the gate, base resolution). Cut to the one-line header the
    rest of the scaffold already uses plus the one fact CONVENTIONS does not
    carry - that the gate is deliberately delivery-mode-blind.
  - **`changie.yaml`** lost the fragments/curation rationale and the
    release-cutting walkthrough, both duplicated in CONVENTIONS, and keeps the
    `%-m`-vs-`%m` and same-second slug-collision traps that nothing else
    records.
  - **`mise.toml`** lost a banner-divider block and a nine-line `pre-commit`
    essay, both covered by CONVENTIONS' "Standard mise tasks".
  - **`scripts/ci-lib.sh`** lost a "converge this the next time that gate is
    touched" note - task history, which rule 08 excludes by name.

  Deliberately **not** stripped: the commented-out opt-in stanzas
  (`replacements`, `[monorepo]`, the Ansible provider and `ansible:lint`), which
  `CAPABILITIES.md` and `POLYREPO.md` document as the consumer's to tune; the
  `# vX.Y.Z` SHA-pin comments the actions-security gate requires; and
  `policy/branch-protection.yml`, whose comments each name a non-obvious
  constraint (why `strict: false`, why the `solo` profile exists, why repo-wide
  auto-merge stays off) rather than prose to trim.
- **A freshly bootstrapped repo no longer fails its own required `ci` gate on
  the scripts steer just installed.** `mise run ci:hygiene` shellchecks every
  tracked `*.sh`, and two bundled scaffold scripts were not clean under the
  bare shellcheck a consumer repo runs: `scripts/ci-changelog.sh` sourced
  `ci-lib.sh` with a bare `. "$(dirname "$0")/ci-lib.sh"` and tripped SC1091
  (every sibling `ci-*.sh` already carried the `HERE=` resolution plus the
  `source-path=SCRIPTDIR` / `source=ci-lib.sh` directives), and the workspace
  profile's `scripts/ws.sh` tripped SC2016 ten times on single-quoted `printf`
  strings whose backticks are literal markdown in user-facing output. Both are
  now clean: `ci-changelog.sh` matches its siblings verbatim, and `ws.sh`
  carries a file-level `disable=SC2016` with the reason.
- **The gate that should have caught them now does.** `mise run shell` linted
  the shipped scaffold under this repo's own `.shellcheckrc`, whose SC1091 and
  SC2016 disables are scoped to the plugin's runtime hooks - so it masked
  exactly the findings that break a consumer, which has no `.shellcheckrc` at
  all. `shell` now makes a second `--norc` pass over the shipped scaffold
  scripts only, so a scaffold script that would fail a bootstrapped repo fails
  here first.
- **The comment-density notice now reaches the Copilot CLI, and stops counting
  lint directives as prose.** Two gaps that let comment-heavy writes through:

  - **Copilot CLI parity.** `copilot-hooks.json` carried no `PostToolUse` entry
    at all, so the density notice fired only on Claude Code and on Copilot in
    VS Code (which runs the Claude `hooks.json` directly). The Copilot CLI got
    nothing. `gen_copilot_hooks.py` now ports `check-comment-density.sh` under
    the **PascalCase** `PostToolUse` key, which is load-bearing twice over:
    Copilot applies Claude matcher semantics there, so `Write`/`Edit` resolve
    to its runtime `create`/`edit` tools (the camelCase form would match
    neither), and it feeds the snake_case `tool_name`/`tool_input` payload the
    script already parses. The hook emits a **top-level** `additionalContext`
    on that surface - the CLI documents only the flat key and never mentions
    Claude's nested `hookSpecificOutput`, so the notice would otherwise be
    dropped.
  - **Directives are not comments.** The counter matched any line whose first
    non-space character began a comment, which swept up the shebang and every
    `# shellcheck`, `# noqa`, `# type:`, `// eslint-disable` and
    `// @ts-expect-error` line. Short, directive-dense scripts therefore read
    as comment-bloated - `scripts/ci-deps.sh` scored 38%, above the notice
    threshold, on five lines of prose - which pointed the fix at the genuine
    why-comments sitting beside the directives. Directives and the shebang are
    machine-read instructions the file cannot work without; they still count
    toward the line total, just not as comments.
- **The comment-density notice now blocks above a third, advises above a fifth,
  and can be waived once per file.** A single advisory tier at one-third left
  the common case unaddressed: a file at 25-30% comment lines is far past
  why-only, and nothing said so. And a notice the model may skip is exactly what
  rule `08-code-comments` needed backing *against*.

  - **Two tiers.** 20-33% emits the advisory `additionalContext` as before, once
    per file per session. At or above a third the hook returns a `decision:
    "block"` with the reason. Be clear about what that buys: on `PostToolUse`
    the write has already landed, so `block` places the reason **beside the tool
    result** rather than undoing anything - materially more salient than ambient
    context, but not a gate. The PR review remains the wall.
  - **The block tier re-fires** while the file is still over, capped at three per
    file per session - one dismissable notice is the failure mode this tier
    exists to escape, and the cap stops a file that genuinely cannot be trimmed
    from nagging.
  - **`steer:allow-comments <reason>`** anywhere in the file silences both
    tiers. Deliberately file-level, unlike the per-line `# steer:allow-pin`,
    because density is a property of the whole file; the reason is **required**,
    so the hatch cannot be taken silently. It is not a `pin-ok`-style legacy
    alias and has none.
  - **Copilot CLI keeps parity.** `postToolUse` has no `decision` field there,
    so the block tier prefixes its text with `BLOCKED:` instead of being
    dropped - the surfaces read the same rather than one carrying a safety net
    the other lacks.

  Four shipped scaffold files whose density is deliberate - `changie.yaml`,
  `policy/branch-protection.yml`, and the `infra`/`workspace` profile
  `mise.toml`s, all triaged when the templates were stripped - now carry the
  marker with their reason, so a consumer editing them is not nudged about
  comments that were already judged to earn their place. No shipped scaffold
  file lands in the block tier.
- **The bundled Dependabot auto-merge workflow no longer fails on a repo's
  first Dependabot PR.** `dependabot-auto-merge.yml` declared only
  `contents: write` and `pull-requests: write`, and a Dependabot-triggered run
  gets **exactly** the permissions the workflow declares. Its wait step runs
  `gh pr checks`, which resolves the GraphQL `statusCheckRollup` field - that
  reads check runs (`checks`) and commit statuses (`statuses`), neither of
  which was granted. So the job approved the PR and then died with
  `Resource not accessible by integration
  (node.statusCheckRollup.nodes.0.commit.statusCheckRollup)`: every managed
  repo got a red Actions run on day one and the patch bump never merged. The
  workflow now declares `checks: read` and `statuses: read` alongside the two
  write scopes. `check_standards.py` gained the invariant - any bundled
  workflow whose `run:` reaches for `gh pr checks` must declare both read
  scopes - so the permissions map cannot drift away from the command it runs
  again, and a ledger entry carries the two lines into already-bootstrapped
  repos on the next `/steer:sync` (YAML workflows are reconciled by eye, not
  by the additive helpers). Reported as issue #566.
- **The ASCII gate above now covers prose too, and rule 85 drops its prose
  exemption.** As first shipped, the gate stripped comments and scanned only
  value positions, because rule 85 said typographic characters "belong in prose
  and docs" and the concrete failure was an AWS resource name rejected by its
  validator. That exemption was the real problem: em dashes, curly quotes,
  ellipsis and arrows kept spreading through comments, specs, docs and chat -
  the half that reads as machine-written - and prose is where values get copied
  from in the first place. Rule 85 is now **ASCII everywhere**: not in code,
  config, identifiers or strings bound for an external API, and not in
  comments, specs, docs, commit messages, PR text or chat either. Write `-`,
  `'`, `"`, `...`, `*`, `->`.

  `check-ascii-writes.sh` scans raw. The comment stripper and its
  per-extension comment-style map are **deleted** rather than bypassed: with
  prose in scope they were dead code, and leaving them in would invite the
  exemption back. Scope widens from `implementation` / `operations` to every
  authored text class (`documentation`, `spec`) plus `.hcl`; lockfiles,
  generated output and unrecognized file types stay out, and the plugin's own
  source repo is still exempt at the hook but now covered by its own
  committed-state gate, which reuses the same character table so the two
  cannot drift apart.

  **Nothing fails retroactively in an existing repo.** The gate only sees text
  a write *introduces*, so legacy prose is untouched until someone edits it, at
  which point that line converts; an edit that *removes* one of these
  characters is never denied, and `steer:allow-typographic` in the same content
  remains the escape hatch for a genuine exception. **Non-English copy is
  unaffected** - the matched set is unchanged, so accented letters, guillemets,
  CJK and emoji never trip the gate. The bundled templates and every other
  tracked file in the plugin repo were converted in the same change (14,392
  occurrences across 606 files), and the fixture that sweeps the bundled
  templates now covers Markdown as well.

## 6.3.0

- **Fixed: `/steer:init` no longer clobbers a repo's own `pre-commit` hook, and a
  legacy template fork now gets a commit gate at all.** 6.2.0 wired the gate from
  both setup skills, but only `/steer:adopt` carried the collision guard -
  `/steer:init`'s step 5 ran `mise generate git-pre-commit --write`
  unconditionally, and the generator does not refuse a collision - it renames the
  existing hook to `pre-commit.old` and takes its place, and it writes into
  `core.hooksPath` when one is set. So a repo that already owned a commit gate
  (husky, a hand-rolled hook) had it displaced by bootstrap, and one pointing
  `core.hooksPath` at a *tracked* directory had that swap land as a versioned
  change on top. Init now applies the same guard as adopt: report the
  collision and leave it alone, because a repo with its own commit gate is a
  decision, not a gap - the same reading `/steer:sync` already gives the
  `commit-gate` capability, where a foreign hook scans `n/a` rather than
  `mis-wired`. Both skills now name the detection command (`git rev-parse
  --git-path hooks`, which honours `core.hooksPath` and resolves a linked worktree
  to the primary checkout) instead of leaving it implied. Init **Path A** (a
  legacy fork of the old `repository-template`) wired no gate at all -
  `LEGACY-TEMPLATE-FORK.md` never mentioned it - so the fork path now wires it
  after the `mise` tasks are adapted, under the same guard; a fork predating the
  bundled scaffold is the repo most likely to carry a commit gate of its own.

- **Added: every managed repo gets an automated, curated `CHANGELOG.md`.** The
  standard already promised one - rule `45-commit-autonomy` says "commit
  messages are not the release changelog - that stays the curated
  `CHANGELOG.md`", `CONVENTIONS.md` says it is "not derived by parsing commit
  types", and the scaffold shipped a `CHANGELOG.md merge=union` driver for it -
  but nothing ever installed the file, so the promise was unkept in every
  consumer repo. The scaffold now carries `.changie.yaml` plus a `.changes/`
  tree, and entries are written as **one YAML fragment per change** under
  `.changes/unreleased/`; `changie merge` assembles `CHANGELOG.md` at release.
  Entries stay hand-written - changie automates assembly and the version bump,
  never the prose - so this *implements* the existing standard rather than
  reversing it to commit-derived generation. One file per change also means
  concurrent PRs never collide, which retires the scaffold's `merge=union` row:
  union is line-based and splices multi-line entries together wrongly, the same
  reason `spec/history/` is a directory. A new `ci:changelog` gate fails a PR
  that changes shipping code without a fragment, `/steer:sync` repairs the
  wiring in already-adopted repos, and `/steer:work` writes the fragment as part
  of finishing a unit of work. `library`/`cli` repos cut with `changie batch
  auto` (semver from each fragment's kind); `app`/`service` repos cut a CalVer
  date at the `prod` promotion.

- **Fixed: the `ci:changelog` task no longer describes itself as PR-scoped.** Its
  `mise` description read "PR-scoped", while rule `50-definition-of-done` calls the
  changelog-fragment gate "delivery-mode-blind and so fires on a trunk push too"
  and the script it runs says the same in its own why-comment - deliberately
  mode-blind, because in solo-trunk there is no PR at all and the gate is the only
  thing standing between a trunk push and an unrecorded shipped change. The code
  always matched the rule (`ci-lib.sh` resolves a base for `STEER_CI_EVENT=push`
  from `STEER_CI_BEFORE`, and the shipped `ci.yml` triggers on `push` to `main`),
  so only the description was wrong - but it was wrong in the direction that
  leaves a solo-trunk repo unprepared for a red trunk push.


## 6.2.0

- **Security: the five shipped workflow templates are hardened, and the zizmor
  tier over them is now a hard gate (closes #492).** They referenced actions by
  tag, declared no `permissions:` in `ci.yml`, persisted the checkout credential
  in every job, and gated Dependabot auto-merge on `github.actor` - which names
  the *last* actor to touch the context rather than the PR author, so a crafted
  HEAD commit can make it read `dependabot[bot]` while the rest of the branch is
  the attacker's. A tag is a moving pointer its owner can repoint at any commit,
  so every managed repo was running whatever that tag meant that day. All 25
  findings are resolved: every `uses:` is SHA-pinned with a `# vX.Y.Z` comment
  (resolved live via the API, cross-checked against this repo's own pins),
  `ci.yml` declares `permissions: contents: read`, read-only checkouts set
  `persist-credentials: false`, the auto-merge gate is
  `github.event.pull_request.user.login`, and `update-type` moves out of the
  `run:` body into `env:`. The two remaining `artipacked` findings carry
  `# zizmor: ignore[...]` with their reason: `claude-code-action` has no checkout
  of its own and writes through the workspace the step creates, so dropping the
  credential could break delivery in every managed repo. The `|| true` is gone
  from `mise run actions-security`, so a regression now fails the gate instead of
  being reported and scrolled past. A `MIGRATIONS.md` entry applies the same
  hardening to already-adopted repos - resolving SHAs live rather than copying
  them, and never moving a pin backwards past one Dependabot has already advanced.

- **Changed: CI skips draft PRs and cancels superseded runs; `/steer:work finish`
  marks the PR ready before watching.** The shipped `ci.yml` ran every job on every
  push to every PR, draft or not, and never cancelled a run its own next push had
  superseded - on an agent-driven branch that is where most of a repo's Actions
  minutes go, almost all of it on work still being written. `on.pull_request` now
  carries `types: [opened, synchronize, reopened, ready_for_review]`, every job
  (including the three advisory ones) carries a draft guard, and a `concurrency:`
  block cancels a PR's in-flight run on re-push - never on `main`, where each trunk
  commit keeps its own conclusive run. This is safe against branch protection
  because a *skipped* job satisfies a required check where an absent one does not,
  which is also why no `paths-ignore` is used. The trap it opens is on the skill
  side: a skipped check reads as green to `gh pr checks`, so `finish` could have
  reached `validate` with no test having run - it now runs `gh pr ready` **before**
  the watch, and treats a `skipped` check as a red flag rather than a pass.
  `/steer:work` gains the `gh pr ready` grant; a `MIGRATIONS.md` entry applies the
  four workflow edits to already-adopted repos, &&-ing the draft guard onto a job's
  existing condition rather than replacing it.

- **Added: a sub-second `mise run pre-commit` gate, wired to `.git/hooks/pre-commit`
  at bootstrap.** The scaffold had no commit-time gate at all, so the cheapest
  failures - a lint or format error - were only ever caught by a CI run. The new
  `pre-commit` task is `ci:hygiene` + `ci:lint` and deliberately nothing else: no
  typecheck (it needs an installed workspace) and no tests, because a tier that
  runs on every commit has to stay fast or it gets bypassed. `/steer:init` and
  `/steer:adopt` now run `mise generate git-pre-commit --task=pre-commit --write`,
  which needs no `.pre-commit-config.yaml` and no Python in a Node-only repo.
  `.git/hooks/` is not versioned, so the hook is per-clone state, not a committed
  file - a new `commit-gate` capability makes `/steer:sync` re-establish it for
  every teammate, and `/steer:adopt` reports-and-stops on a repo that already
  has its own `pre-commit` hook or sets `core.hooksPath`. Linked worktrees share the
  primary checkout's hooks, so `claude --worktree` needs nothing extra.

- **Added: the required `ci` check now runs as `mise run ci:*` tasks, so it runs
  on a laptop too.** The body of the shipped `.github/workflows/ci.yml` - stack
  detection, the "a detected stack with no test contract FAILS" rule, pytest's
  exit-5 handling, the changed-line coverage gate - lived only inside the YAML,
  reachable only by a GitHub runner. A contributor could not run the gate that
  decided their PR, and an org that exhausts its Actions minutes lost the ability
  to validate a managed repo at all. The logic moves to eight shipped
  `scripts/ci-*.sh` stage scripts (POSIX sh, shellcheck-gated, each self-detecting
  its stack and no-opping with a `::notice::` when absent), invoked by new `ci:*`
  tasks in the scaffold `mise.toml` and all sourcing a ninth, `scripts/ci-lib.sh`,
  that no task runs directly; the workflow's steps are now one `mise run`
  each. One definition, two entry points: `mise run check` (hygiene + lint +
  typecheck) is the fast local tier above the narrower `pre-commit` hook task, and
  `mise run ci` is the whole required check - a reproduction of CI rather than an
  approximation, which is what makes it a usable substitute when no runner is
  available. `build/SKILL.md` already
  allow-listed `mise run check` / `mise run ci`; the tasks behind that vocabulary
  now exist. Documented in `CONVENTIONS.md` -> "Standard mise tasks"; the
  `drift-gate` capability grows the scripts and the task wiring so `/steer:sync`
  repairs a half-installed gate; a `MIGRATIONS.md` entry re-takes the `ci` job's
  step region in already-adopted repos, carrying product-specific steps forward.

- **Fixed: a clean `/steer:questions` sweep no longer recommends busywork.**
  Its next-action table carried two rows that both matched a spine with nothing
  open - "All blocking questions resolved" (`Recommended`, re-run
  `/steer:spec validate`) and "Only non-blocking deferrals remain" (`Complete`).
  `Recommended` is level 6 in the shared safety precedence and `Complete` is
  level 7, so the follow-up won every time and `Complete` was unreachable: a
  sweep that found every question already resolved, nothing open, and wrote
  nothing still closed by prescribing a gate re-check over an untouched spine - a
  recommendation that contradicted the body directly above it. The two rows are
  now disjoint: the `/steer:spec validate` row fires only when the run actually
  wrote to the spine (and names the feature it touched, or `--all`), and a sweep
  that found no `open`/`investigating` question ends at `No action is currently
  required.` `/steer:doctor` had the same shape - "All green, repo already set
  up" prescribed `mise run dev:setup` unconditionally and buried its own
  `Complete` row; it is now conditioned on the run having installed or repaired
  something, with `dev:setup` kept as an optional continuation under `Complete`.
  `NEXT-ACTIONS.md` §3 states the underlying rule, so the next domain table
  doesn't reintroduce it: a `Recommended` row must name state observed as
  unfinished, never state that is also true when there is nothing to do.

- **Fixed: the scaffolded `ai-slop` CI job reports its findings instead of
  failing twice.** Both of its steps failed on a real consumer repo, neither
  because of the scanned code. The scan step: `aislop scan` applies the same
  exit rule as `aislop ci` - 1 on any error-severity finding or a score below
  `ci.failBelow` (default 70) - so under `bash -e` it died the moment the tool
  had something to report, which is the job's whole purpose. The upload step:
  code scanning is a **paid feature on private repos**, so `upload-sarif` ended
  at `Advanced Security must be enabled for this repository`. The job now writes
  `--json` and renders it as a step-summary table plus inline PR annotations -
  free on every repo, visible on the diff rather than in a Security tab, and
  working on fork PRs. The SARIF upload and the `security-events` /
  `actions` permissions it needed are gone; a repo with GitHub Code Security can
  swap them back in, per a comment on the job. The scan step tolerates exit 1
  and probes the report with `jq -e`, which is what separates findings from a
  crashed scan - both exit 1, only one writes a report. Annotations render one
  level below the severity aislop reports - its errors as `::warning`, everything
  else as `::notice` - because an advisory job has no business marking the diff
  red; the reported severity moves into the annotation title, and the step
  summary table keeps it verbatim. Output is capped at GitHub's 10-per-level
  limit (two levels, so 20 slots) and the table at 200 rows, with the summary
  named as the complete list. The per-level cap fills one annotation per rule
  before any rule takes a second slot, so a single noisy rule cannot spend the
  whole budget on itself - a first run on a real repo returned ten identical
  `swallowed-exception` lines.
- **Fixed: `.aislop/config.yml` and its `MANIFEST.md` row no longer claim the
  gate becomes blocking by switching to `aislop ci`.** `scan` gates identically;
  the job is advisory because the *workflow* tolerates the exit, so promoting it
  is a workflow edit (drop `continue-on-error` and the scan step's `|| true`),
  not a config one. `failBelow` tunes the threshold either way.

## 6.1.1

- **Fixed: rule `00-router` now says the `Skill` call is the act, and that the
  route does not depend on what the session can do.** "Announce, then act" was
  being read as announce-then-do-it-yourself: in the 2026-09-04 routing eval run,
  13 of 24 with-plugin runs never invoked a skill, and 12 of those named the
  correct one in prose first ("Routing to `/steer:spec`", "Route: `/steer:setup`
  -> `/steer:init`") before hand-rolling its job. The split was by skill kind -
  read-only skills (`next`, `audit`, `adopt`) were entered 9 times out of 9,
  write-capable ones (`work`, `init`, `build`, `spec`, `issues`) 2 out of 15 -
  and the runs said why: "that skill needs repo mutations, and this session has
  neither." A read-only or plan-mode session is exactly where the user still
  wants `/steer:work`'s diagnosis and plan rather than a freelance fix that skips
  the issue read; one such run never read issue #123 at all. The rule now states
  that naming a skill in prose is a misroute, that plan mode / restricted
  permissions / a smaller tool set never move the route (every skill has a
  read-only front), and that "ask one compact question" applies only when two
  skills are candidates - a question inside one skill's scope ("which
  feature?") is the skill's to ask, after entry; all three `spec` runs had asked
  it instead of entering.
- **Fixed: `/steer:audit code`'s handoff table now carries a category per row,
  so its `Current recommended action` is derivable.** The table listed actions
  with no category - unlike `audit spec`, `intake` and `roadmap`, which all carry
  one - and it had **no row at all** for the commonest audit outcome: a confirmed
  defect with a written rule to build against. So `/steer:issues publish-audit`
  was the closest matching row, and the pick came down to taste: across three
  v6.1.0 eval runs on the same repo with the same findings, two invented the
  missing `/steer:work` row and one recommended filing the backlog while
  demoting a confirmed money defect to a bullet. Rows now name their category,
  the `/steer:work` row exists at `Blocking now`, and the mode states plainly
  that filing is never the current action while a confirmed blocker is open -
  `publish-audit` tracks the remainder.
- **Fixed: rules `00-router` and `03-responses` no longer contradict each other
  about naming the skill that ran.** Rule 00 says "announce, then act"; rule 03
  said skill routing "is for you", so the announcement landed in the *first*
  message and the finished skill's report named only the skills that came *next*.
  A reader could not tell what had just run - which is what makes a misroute
  reportable under rule `97-self-report` at all. The handoff heading now carries
  it (`## Recommended next actions - /steer:audit code`, contract §5), rule 03
  carves that one attribution out of "never echo machinery", and
  `check_fixtures.py` pins the form so the two rules cannot drift apart again.
  Found by the v6.1.0 routing eval run, where 15 of 24 with-plugin runs looked
  unrouted for this reason alone.
- **Fixed: `/steer:next` and `/steer:help` no longer end every readout with a
  standing invitation to report a misroute.** Both skills mandated a closing line
  offering `/steer:report`, which rule `03-responses` already forbids ("no
  closing offer") - and in the eval run the one `/steer:next` response that
  failed its judge was the one that stacked that line plus "you don't need to
  know any skill names here" onto the tail. A user who wants to flag a misroute
  says so; rule 97 files it then. Rule 03 now states plainly that "no closing
  offer" binds a skill too.
- **Fixed: `/steer:adopt` reads the repo before it reads the plugin.** The
  procedure front-loaded `templates/**` - the migrations ledger at Phase 2, the
  scaffold `MANIFEST.md`, the spec templates - before Phase 3's survey, so the
  first thing a user saw was the skill reading its own bundle "so the artifacts
  match the bundled shapes". Nothing is written until Phase 4, so none of that
  had to happen yet, and it cost the turns and context the survey needs: in the
  v6.1.0 eval run all three adopt sessions exhausted their budget still reading
  templates, having said nothing about the repo, while the no-plugin baseline
  produced a full adoption plan (including a live SQL injection) in fewer turns.
  Phases 1 and 3 are now repo-only and each states its output; Phase 2 settles
  fresh-vs-resume with one existence check and skips the ledger entirely on a
  fresh adoption; the scaffold bundle is read at Phase 10 where it is used. A new
  guardrail states the rule so a future phase cannot quietly re-front-load.

## 6.1.0

- **Fixed: rule `10-stack` no longer tells sessions the version-pin `deny` is
  absent in VS Code.** It is not: Copilot Chat in VS Code runs the plugin's
  `hooks/hooks.json`, so `check-version-pins.sh` hard-denies there exactly as in
  Claude Code - the same finding that drove this release's Copilot work. The
  clause now names the one real exception (an `ask` on the Copilot CLI) and is
  shorter than what it replaced; `docs/reference/configuration.md`, which quoted
  it, follows.
- **Fixed: `CONVENTIONS.md` no longer contradicts the new comment rule.** Its
  "Comments carry weight" bullet still said to *match the file's existing comment
  density* - the exact clause rule `08-code-comments.md` was written to replace -
  so the always-on rule and the reference prose it points readers at gave
  opposite instructions in a comment-heavy file. It now carries rule 08's "a
  dense file is not a licence" test instead.
- **Fixed: the shipped `branch-protection.yml` no longer trips steer's own
  comment-noise gate.** The `solo` profile arrived with a six-line inline essay,
  putting the file at 41% comment lines - above the one-third threshold rule 08
  states and `check-comment-density.sh` enforces - so a consumer editing the
  policy steer had just installed got flagged by steer. Trimmed to 30% with no
  semantic change (the parsed YAML is identical); the plugin copy and the
  scaffold copy stay byte-for-byte.
- **Fixed: the installed cross-tool skill surface is client-agnostic again.**
  `/steer:doctor`'s Windows link put an `element-22` host into
  `templates/agents/skills/`, which the scaffold installs verbatim into consumer
  repos as `.agents/skills/` - the debranding gate (`check_standards.py` check
  11) covered `templates/{scaffold,spec,github,reference,docker}` but not
  `templates/agents`, so it shipped ungated. The link now points at the docs page
  in the marketplace repo, and `templates/agents` is in the gate's payload dirs
  so the whole generated surface can't leak a brand string again.
- **Added: `/steer:protect waive` - a recorded graduation waiver for repos that
  stay single-dev on trunk.** The solo-trunk graduation signals (an `infra/`
  tree, a deploy workflow, a `prod` branch) had no answer other than graduating:
  a solo dev whose repo legitimately carries infra got the "this repo has
  outgrown solo-trunk" notice on every session start and a permission prompt on
  every session's first `git push`, indefinitely. `waive`
  records the decision once - `<!-- steer:graduation=waived -->` under the
  delivery-mode marker plus a `/spec/history/` entry - and the hooks' shared
  detector (`lib/graduation.sh`, via `steer_graduation_waived` in
  `lib/repo-root.sh`) reports no signals for a waived repo, so the SessionStart
  nudge and the trunk-push ask fall silent together. It is a decision, not a
  third delivery mode: the repo stays solo-trunk, a second collaborator voids it
  (`verify` and `/steer:audit` say so), `apply` removes it at a real graduation,
  and it is inert in pr-flow. The nudge and the ask now name the waiver as the
  alternative to graduating; rule 45, rule 99's checklist, the gates reference,
  the scaffold `CLAUDE.md`, and the init / adopt / audit / sync next-action rows
  say when the waiver, not `/steer:protect apply`, is the right answer (adopt's
  "protect `main`" row previously fired in solo-trunk unconditionally, unlike
  init's). Hook tests cover the waived-silent path on both harness targets and
  the anchored matcher (a prose mention does not waive).
- **Added: a `solo` branch-protection profile, so a one-person repo can graduate
  off trunk and still merge.** `policy/branch-protection.yml` (schema 3, additive;
  v1/v2 files stay valid) gains `profile: team | solo` and a `profiles:` block of
  per-profile field overrides `/steer:protect` overlays on every branch in scope.
  `solo` changes one thing - `required_approving_review_count: 0` on the default
  branch and `prod` alike - and keeps the rest of the wall: a PR before anything
  lands, the required `ci` check, linear history, admins bound. The reason is
  mechanical: GitHub will not let a PR's author approve it, so with the default
  1-approval rule a sole dev who graduated could never merge, which made "stay on
  trunk forever" the only workable option. `/steer:protect apply --solo` / `apply
  --team` selects the profile in the repo's own policy copy (creating it from the
  plugin default when absent) and applies; `verify` treats a `solo` repo whose
  live protection requires 0 approvals as compliant, offers `solo` when a
  graduating solo-trunk repo has exactly one collaborator, and flags `solo` with
  a second collaborator as drift to tighten back to `team`. The graduation
  history entry names the profile, which is the record the policy's "tighten,
  don't loosen" note asks for. The graduation nudge, the trunk-push ask, and
  `WAIVE.md` now present the real choice for a solo dev - `apply --solo` (PR flow,
  merge alone) or `waive` (stay on trunk) - instead of a wall they could not use;
  rule 50's "a dev approved the PR" item, the scaffold README and `MANIFEST.md`
  carry the profile. The scaffold policy copy is updated byte-for-byte.
- **Added: a `Responses` rule, second in the payload, and the two contract
  blocks that padded every turn are now compact by definition.** Chat in a steer
  session ran long for four reasons: the "keep responses tight" bullet sat 30th
  of 35 in `87-output-discipline`; every workflow skill ends with a
  `## Recommended next actions` block whose format invited a paragraph per
  category; rule `99-end-of-session` said to *report the checklist's state*, so
  the seven items came back echoed with ticks; and hook notices were routinely
  repeated to the user. New always-on rule `03-responses.md` gives the shape
  (first line the outcome; a progress update is one or two sentences; a final
  report is what changed / what was verified / what is next; never echo hook
  notices, injected context or routing; formatting is not content). The
  next-actions contract (`NEXT-ACTIONS.md` §5) now mandates one line per item
  and shows the four-line common case; rule `99` reports open items only, a
  clean checklist being one sentence; `/steer:work --reviewed`'s report is one
  line per gate. `87` keeps a pointer; the router's opening line names all
  three concision rules.
- **Added: a `Code comments - why-only` rule, gated three ways.** Generated
  code in managed repos was comment-heavy, and the one bullet in
  `87-output-discipline` that forbade it sat near the end of the always-on
  payload with nothing enforcing it. New rule `08-code-comments.md`
  (code-project scope) states the test - delete the comment; keep it only if
  the next reader would otherwise make a wrong move - and names the noise
  classes (restating, banners, narration, dead code, doc comments on
  internals). Its "match the file's existing comment density" clause is gone:
  it told the model to reproduce the density of whatever it was handed. The
  rule is now enforced at write time by a new `PostToolUse` hook
  (`check-comment-density.sh`: a source or config file whose comment lines
  exceed a third of its non-blank lines gets an `additionalContext` notice with
  the ratio, once per file per session; prose, JSON, files under 20 lines and
  `dependabot.yml` - whose per-stack blocks are commented-out code by
  necessity - are exempt), in review by a new Definition of Done item, and in
  `/steer:audit code` by a tenth dimension, **comment noise**. `87` keeps a
  one-line pointer.
- **Changed: the scaffold and the consumer GitHub templates no longer ship as
  comment essays.** `mise.toml` was 71% comment lines, the workspace
  `compose.yaml` 100%, `Dockerfile.node` 63%, `env.example` 83%,
  `branch-protection.yml` 65%, `dependabot.yml` 78%; every managed repo starts
  from these files and Claude reproduces what it sees. Each file now carries
  one short header naming what it is and where the rationale lives
  (`/steer:reference conventions`, `POLYREPO.md`, the Docker README), plus
  one-line whys only where a non-obvious constraint needs one. No non-comment
  line changed; `steer:` markers, shellcheck directives, opt-in commented-out
  code and the `# vX.Y.Z` annotations on SHA-pinned actions are kept. The
  plugin-side copies of the policy files and version scripts changed in
  lockstep (the byte-identical gate holds). Rationale that lived only inline
  moved into `CONVENTIONS.md`.
- **Fixed: forked sessions now receive the ruleset.** Since Claude Code 2.1.214 a
  session created with `--fork-session`, `/fork` or `/branch` reports the
  SessionStart source `fork` (it used to report `resume`), and every one of
  steer's SessionStart matchers listed only `startup|resume|clear|compact` - so a
  fork skipped the always-on rules, the session checks and the orientation card,
  leaving it with whatever the parent's transcript happened to carry. All three
  matchers now include `fork`; the one-time knowledge-work greeting stays gated
  to `startup`, so a fork is not re-greeted. Verified against the current hooks
  reference (source table and the `fork` value's 2.1.214 note); the hook suite
  pins the matcher.
- **Changed: polyrepo boilerplate collapsed to the always-on rules that already
  carry it.** Twenty-one sites across eighteen files in seventeen skills
  re-stated invariants the injected rules already deliver - the member-repo
  history-entry fallback (`32-living-docs`), the spine-resolution ladder
  (`30-spec-workflow`), the workspace tracker (`35-issue-tracker`), the
  no-local-spine-dir rule (`22-housekeeping`) - each in its own paraphrase, so
  changing one rule meant hunting eighteen files and every paraphrase was a
  drift risk. Each site now
  keeps only its own skill-specific consequence and names the rule or the
  `/steer:reference polyrepo` section that owns the procedure. Rule
  `32-living-docs` absorbed the one clause the copies added that it lacked (say
  the workspace ledger still needs the entry), so nothing was dropped.

- **Changed: five oversized skill bodies moved their conditional procedure into
  just-in-time sibling files.** `sync`, `protect`, `next`, `init` and `work` all
  sat at 94-95% of the compaction re-attach cap, where any further edit silently
  drops the tail of the file exactly when a long run needs it. Following the
  pattern the cap documents: `/steer:protect`'s write path -> `protect/APPLY.md`
  (read only once the dev confirms), `/steer:next`'s Phase 2 tables ->
  `next/CLASSIFY.md`, `/steer:init`'s spine interview + first-ADR rule ->
  `init/INTERVIEW.md`, `/steer:work`'s next-action mapping ->
  `work/NEXT-ACTION.md`, and `/steer:sync`'s profile + polyrepo-role rules into
  the existing `sync/RECONCILE.md` (now read at step 3, not step 5). All five
  bodies came back inside the cap with headroom - `sync`, `next`, `init` and
  `work` at 81-86%, and `protect` at 93% after the `solo`-profile work later in
  this same release added to it again.

- **Changed: `/steer:tracker-sync`'s operation catalogue is split by domain, so a
  caller reads only the ops it performs.** `OPERATIONS.md` was a flat 13.5 KB
  read that every tracker-touching skill took in full before a single `get`. It
  now carries the API boundary plus the core lifecycle ops (7.4 KB), with
  `OPERATIONS-PLANNING.md` (types, milestones, issue fields) and
  `OPERATIONS-LINKS.md` (parent/related/blocked-by) read **only** when one of
  their ops is actually invoked. The boundary binds all three files.
- **One front door for bootstrap, everywhere.** `/steer:next`, `/steer:explain`
  and `/steer:roadmap` redirected an unmanaged repo straight to `/steer:init` or
  `/steer:adopt`, asking the user to pick, while the router, `intake`, `status`
  and `adr` sent them to `/steer:setup`, which detects the state itself. All
  no-spine redirects now name `/steer:setup`; the unmanaged-repo SessionStart
  card leads with it too instead of mentioning it as an afterthought.
  `init`'s and `adopt`'s `when_to_use` say they are normally reached via
  `setup`, so auto-routing no longer bypasses the front door on "set up this
  repo". `/steer:doctor` links the Windows setup page it told users to find.
- **The live ruleset now reaches GitHub Copilot - CLI and VS Code - through the
  SessionStart hook, so `/steer:sync` is no longer what keeps Copilot teammates
  on current rules.** The plugin, its docs and the scaffold manifest all said
  Copilot "has no context-injecting SessionStart hook" and VS Code "no hook
  mechanism at all". Both are stale: verified 2026-09-02 against the current
  GitHub and VS Code docs and by spike (Copilot CLI 1.0.82, VS Code 1.135),
  Copilot's SessionStart injects context from a **JSON object** on stdout - the
  CLI reads a top-level `additionalContext`, Copilot Chat in VS Code reads
  `hookSpecificOutput.additionalContext`, and both discard raw text as
  "non-JSON output". There is no practical size cap there (120 K characters
  arrived whole; 10 MiB documented), but the **last** hook returning context
  wins, so the parted Claude delivery must not be mirrored. `inject-standards.sh`
  is now host-aware (`steer_hook_host` in `lib/json.sh`): under
  `STEER_HOOK_TARGET=copilot`, or on the payload shape VS Code Copilot Chat sends
  (snake_case SessionStart with `model` and `timestamp` and no
  `permission_mode`), part 1 emits the **whole eligible ruleset as one JSON
  object carrying both keys** (`steer_json_string`, a lossless POSIX-awk
  encoder) and every other part stays silent; a Claude Code payload
  (`permission_mode`) and any unknown shape keep today's raw parted output, so
  a mis-read can only ever fall back to current behaviour. Scope (`inject-when`),
  knowledge-work mode and the missing-rules fallback banner all ride inside the
  envelope. `gen_copilot_hooks.py` ports the injector into `copilot-hooks.json`
  once, under the camelCase `sessionStart` event the CLI honours a top-level
  `additionalContext` for, with no matcher and no part arguments; VS Code needs
  nothing in that manifest because it detects steer as a Claude-format plugin
  and already runs `hooks/hooks.json` - which also means the `PreToolUse` gates
  have been live in VS Code all along. `.github/copilot-instructions.md` stays,
  as the fallback for the Copilot cloud agent and code review, which load no
  plugins. Docs, the scaffold `MANIFEST.md`, the Copilot plugin and marketplace
  descriptions and the generator docstring say the same. (#513)
- **Fixed: the always-on ruleset was never reaching sessions.** Claude Code caps
  one hook command's stdout at **10,000 characters** and silently replaces a
  longer payload with an "Output too large ... saved to" pointer while the hook
  still exits 0. `inject-standards.sh` emitted the whole ruleset (some 60 K
  characters) in one command, so every session received a fraction of it - the
  knowledge-work (Cowork PO) payload was over the cap too - and no gate noticed,
  because the context-budget ceilings were 6-20× above the real limit and counted
  bytes on disk. Measured on Claude Code 2.1.258 against synthetic hooks and
  confirmed against the shipped one.
- **The ruleset is now delivered in parts, each under the cap.** The cap is per
  hook **command**, not per event (seven 9,500-character SessionStart commands
  arrived whole, about 66 K in total, while one 12,000-character command was
  replaced by the pointer). `hooks.json` registers `inject-standards.sh` nine
  times as `<k> <N>`; every invocation computes the same deterministic partition
  of the eligible rules - lexical order, greedy fill, whole rules only, each part
  filled to 9,500 characters - and emits only its part. Parts land as separate
  SessionStart blocks in any order; each carries a header saying so, and the
  numeric rule prefixes give the sequence. An unused part emits nothing, so spare
  parts cost no context. Scope (`inject-when`), knowledge-work mode and the
  missing-rules fallback behave exactly as before; the rules stay
  **plugin-owned**, so `/plugin update` remains the whole upgrade path and no
  product repo changes. Sizes are counted in characters, locale-independently
  (`LC_ALL=C tr -d '\200-\277' | wc -c`), so a GUI-launched session with no
  `LANG` budgets the same as a terminal one.
- **The hook can no longer overrun silently.** If the eligible rules do not fit
  the registered parts, whole rules are dropped from the tail and the last part
  appends an in-band `RULESET INCOMPLETE` notice naming them, with the full list
  on stderr (which costs a session nothing). The notice is sized from the data -
  rules are popped off the last part until header + rules + notice fit - so the
  guard itself can never bust the cap.
- **`check_context_budget.py` now gates the real ceiling.** It runs every
  registered part of the real hook for three fixture profiles (`knowledge`,
  `code`, `code-max` - all gated, `code` previously was not), in characters, and
  fails when any rule is dropped or any part exceeds the cap; it reads the part
  count from `hooks.json` and fails closed on a non-contiguous registration. A
  test pins the hook's and the gate's cap constants equal. `mise run
  rules:preview` runs every part, shows the part each rule lands in, the capacity
  of the registered parts and anything that did not fit.
- **`00-router` trimmed.** Its intent->skill table restated the skill listing
  Claude Code already loads for routing and is gone; the routing rules, the
  `work` vs `issues` split, the `--hotfix` door, the front-door hand-offs and the
  chat-surface fallback stay. `/steer:help` now builds its menu from the live
  `skills/*/SKILL.md` frontmatter - the same source the router routes from -
  instead of that table.
- **`20-layout` folded into reference prose.** A description of where directories
  live is not an imperative that has to be in context every session; it now
  lives in `templates/reference/CONVENTIONS.md` § Where things live
  (`/steer:reference conventions`). The rules that cited it point there.

## 6.0.0

- **Fixed: the retracted "fresh invocation" framing survived in the one reference
  with the widest reach.** `templates/reference/NEXT-ACTIONS.md` - which
  `/steer:next` names canonical ("Read it first") and many skills defer to, and
  which the portable tree links out to for off-Claude agents - still said a bounded
  auto-continue runs as "a fresh invocation of the skill that owns it, never
  executed inside the emitting skill, whose tier may forbid the writes involved".
  A `disallowed-tools` boundary is turn-scoped, so a continuation *inside the
  emitting turn* keeps that restriction and hands over at its first writing step.
  The reference now says so, matching the skill. Two smaller residues of the same
  correction went with it: `/steer:next`'s opening blockquote no longer implies the
  human triggers the continuation, and `/steer:sync`'s cross-reference now names a
  heading that exists (`Guardrails`, not "Operating rules").

- **Fixed: `/steer:sync` cited the commit-autonomy rule as its authority for
  "never commit to `main`".** That rule says the opposite for a declared
  **solo-trunk** repo - straight to trunk, no branch, no PR - so the citation
  argued against itself on exactly the repos it was meant to govern. The
  `feat/sync` branch is a **deliberate exception**: plugin maintenance is
  structural, not feature work (rule `36-issue-first`, the same carve-out both
  issue-first hooks already exempt `feat/sync` under). The skill now names it as
  an exception that holds in *both* delivery modes, instead of resting on a rule
  that contradicts it.

- **Fixed: `/steer:next` claimed a same-turn auto-continue escapes its own
  read-only boundary.** It said the work "then happens under the owning skill's
  tier and autonomy rules rather than a navigator's" - but `disallowed-tools` is
  turn-scoped and clears only when the user sends their next message, so a skill
  continued into *within the same turn* still has no `Edit`/`Write`/
  `NotebookEdit`/`EnterWorktree`. It now says the continuation reaches the first
  writing step and hands over there.

- **Fixed: rules `24-worktrees` and `99-end-of-session` described the two Docker
  teardowns as the same act.** `WorktreeRemove` runs `docker:clean` - containers,
  **volumes** and orphans - while `SessionEnd` runs the lesser `docker:down`,
  which keeps volumes. The always-on rules both overstated what `SessionEnd`
  does and hid that `WorktreeRemove` destroys the worktree's data, which is the
  half a dev needs to know before removing one.

- **Fixed: rule `05-roles` made the mere existence of `spec/BUILD-STATUS.md` the
  trigger to auto-start `/steer:build`.** The SessionStart hook it credits keys
  on an **open handoff gate** and deliberately goes quiet once every box is
  checked, so a handed-off build - whose status file stays committed forever -
  read as one to resume.

- **Fixed: `hooks/lib/worktree-lifecycle.sh`'s gating contract listed four
  conditions where the code enforces five** - `docker` on `PATH` was absent from
  the list its own header calls exhaustive.

- **Fixed: `hooks/lib/json.sh` scoped `steer_field` to "the exact `PreToolUse`
  hook-input shapes"** while it also serves the lifecycle events - a stale
  enumeration in the file every hook sources, now stated without one.

- **Fixed: the spec-framework reference credited `template-reconcile.sh` with
  diffing table rows.** Its extractor emits `##`/`###` headings and checklist items
  only, so a bundled template that gained a **table row** produced an empty diff -
  read as "already current", the exact staleness the reconciliation convention
  exists to catch. The helper's documented failure mode was over-reporting; this
  silent under-report was undocumented. Now stated wherever the helper's output is
  interpreted, with table rows called out as diff-by-eye.

- **Fixed: `scripts/scan-capabilities.sh` documented one fingerprint line while
  emitting two** (`stack` and `profile` - which its consumer already expected).

- **Fixed: `/steer:protect` defined the delivery mode from observed protection.**
  Its framing sentence said a protected `main` *is* pr-flow and an unprotected one
  *is* solo-trunk, "there is no third mode" - which rule `45-commit-autonomy`
  denies ("declared-but-unprotected PR flow is a gap, not a mode"), which
  `hooks/lib/repo-root.sh` denies (it derives `solo-trunk` only from the
  `CLAUDE.md` marker, never from live protection), and which the skill's own later
  steps denied twice. The marker declares the mode; protection enforces it. Rule
  `45-commit-autonomy`, which is injected every session and carried the same
  protection-keyed framing in its lead and both mode labels, now says so too, as do
  `check-bash-actions.sh`'s header (its code already read the marker) and the
  authorization-model concept page. Two more surfaces carried it where it did the
  most damage: `check-graduation.sh`, whose stdout is injected into every
  solo-trunk SessionStart, and the scaffold `CLAUDE.md` comment sitting directly
  under the marker - the prose a consumer reads when deciding what the marker
  means, and which `/steer:sync` splices into any repo missing it.

- **Fixed: `/steer:issues`' `argument-hint` omitted the optional arguments of five
  modes it defines** (`triage`, `epic`, `board`, `publish-audit`, `publish-drift`);
  its own next-actions table recommends two of them.

- **Fixed: `/steer:doctor`'s description said only GUI steps are handed over.**
  `git` is handed over too, as a `sudo`/host command - which the body and the docs
  page both already said.

- **Fixed: the scaffold `MANIFEST.md` stated its no-leading-dot rule without the
  two `.gitkeep` directory markers that are its only exceptions.**

- **Fixed: `agent-surface-current` had a `mis-wired` state its own repair could
  not clear.** The capability is `mis-wired` while a retired
  `.github/prompts/steer-*.prompt.md` lingers, but the documented repair on both
  `CAPABILITIES.md` and `/steer:sync`'s `RECONCILE.md` was a verbatim re-copy -
  and copying files in never removes one. A repo carrying a leftover prompt file
  therefore reported `mis-wired` after every repair, the exact unrepairable state
  the check was rewritten to avoid. Both surfaces now say the repair must also
  delete steer's own `steer-`-prefixed prompt files (and the directory only if
  nothing else remains), leaving any the team wrote themselves.

- **Fixed: 13 links in the cross-tool `.agents/skills/` tree pointed at nothing.**
  `gen_agent_skills.py` rewrote `${CLAUDE_PLUGIN_ROOT}` references but copied
  plain relative links verbatim, so a `../../templates/reference/...` link that
  resolves in the authored skill dangled in the portable tree - and dangled again,
  differently, once installed into a consumer repo. Those links now get the same
  `blob/main` rewrite the plugin-root form already got.

- **Fixed: the portable skill tree carried fork-premised instructions to surfaces
  with no fork.** `context: fork` is dropped on the way out, but the bodies of
  `/steer:explain` and `/steer:status` argue *from* forked execution - including
  "don't ask, `AskUserQuestion` is removed from every subagent", which forbids a
  correct action on Copilot, Cursor, Gemini CLI and Codex, where asking is
  available. The generated copies of those two skills now carry a note saying the
  fork premises describe Claude Code and not the reader's surface. The existing
  note covering `allowed-tools`/`disallowed-tools` was only ever the tool-pool
  half of this.

- **Fixed: the shared Artifact reference promised same-session redeploy without
  the fork caveat the skills that cite it were already applying.**
  `ARTIFACTS.md`'s step 6 and its "Updating a previously shared page" section
  stated it flatly, while `/steer:explain` and `/steer:status` told the reader not
  to promise it and pointed at that very section as the full rule. The caveat now
  lives in the shared reference, and `/steer:explain`'s own earlier line is
  hedged to match the one `/steer:status` already had.

- **Changed: the `spec/.version` header names `/steer:build`.** `build` becomes a
  fourth stamping path in this release, so the stamp comment names it alongside
  `init`, `adopt` and `sync`. All five surfaces that author that
  two-line form now name it, and so do the spine-framework reference's
  stamp-writer list and the three helpers that read the stamp back
  (`hooks/lib/spine.sh`, `scripts/workspace-snapshot.sh`, the workspace `ws.sh`).

- **Fixed: rule `24-worktrees` could send the agent to create first-time `mise`
  trust.** Its carve-out handed the decision to the user when "the repo itself was
  never trusted", which does not cover the case the trust hook guards hardest - a
  primary checkout with no `mise` config at all, where creating trust is the one
  thing the hook must never do. The carve-out now covers both, and names the remedy
  the hook itself names for each - `mise trust && mise install` where the repo was
  never trusted, `mise trust` alone where there is no config.

- **Fixed: `/steer:build` never stamped the spine, so a PO-bootstrapped repo stayed
  `foreign` forever.** `/steer:build` is a bootstrap front door in its own right -
  it re-implements the `init` flow rather than calling it, because the PO never runs
  `/steer:init` directly - but it was the one bootstrap path that never wrote
  `spec/.version`. The spine it produces is complete, so the repo *looked* managed
  and behaved as though it were not: `/steer:setup` kept routing it to
  `/steer:adopt`, the unmanaged-repo hook warned every session, the write-nudge hook
  kept suggesting adoption, and `/steer:sync` refused it outright - `foreign` is not
  a sync case. It now stamps
  once the spine files are in place, in the same two-line form `/steer:init` and
  `/steer:adopt` write.

- **Added: `validate_docs.py` fails on a duplicated section heading.** A bad edit
  can re-emit a whole block of a page; nothing caught it, because the copy is
  valid Markdown, every link still resolves and the build is happy - so a page
  could ship two versions of a section that contradict each other the moment one
  is updated. Fenced code is skipped so a `##` comment inside a shell block is not
  mistaken for a heading. (Docs tooling - it ships nothing to consumers.)

- **Fixed: `/steer:init` Path A never stamped the spine.** The legacy-template-fork
  path back-fills every spine artifact but never wrote `spec/.version`, so a
  completed Path A run could not reach init's own stated end state: the repo stayed
  `foreign`, `/steer:setup` kept routing it to `/steer:adopt`, and the procedure's
  own "already ran" guard - which tests that stamp - could never fire. Path A now
  walks the migration ledger and then stamps, in the same two-line form the
  plugin-driven path writes. The ledger walk comes first on purpose: a fork of the
  old template predates the version-keyed entries, and stamping before applying
  them would make `/steer:sync` skip them permanently - retiring those transforms
  on exactly the repos furthest behind.
- **Fixed: a `.github/prompts/` the migration deliberately preserves no longer
  reports permanent drift.** `scan-capabilities.sh` flagged the *directory*, while
  the ledger entry retiring that surface tells the applier to delete only
  `steer-*.prompt.md` and "leave the directory standing around" a prompt file the
  team wrote themselves. A repo that followed the migration exactly was then wedged
  at `agent-surface-current: mis-wired`, and the capability's repair - a verbatim
  re-copy - can delete nothing, so nothing could clear it. The check now keys on
  steer's own retired artifacts, matching both the scanner's own comment and the
  ledger.

- **Fixed: worktree `mise` trust inheritance never fired for a repo under `$HOME`.**
  `mise trust --show` abbreviates the home directory to `~` in the
  `<dir>: trusted|untrusted` lines it prints, but `check-worktree-trust.sh` matched
  them against the absolute path it resolves with `pwd -P`. Neither arm matched, the
  helper returned empty, and the caller read that as "no mise config here" and exited
  silently - so in a repo under `$HOME` the hook inherited **nothing**, on both its
  `SessionStart` and `CwdChanged` registrations. It now matches the abbreviated form
  as well. The hook suite passed over this because its `mise` stub printed the
  un-abbreviated path and its fixtures live outside `$HOME`; the stub now abbreviates
  the way mise does, and a regression case pins the home-relative path.
- **Documented: the cross-tool `.agents/skills/` tree's shared-bundle links are not
  fetchable, and some command lines in it cannot run.** The rewrite that turns shared
  references into URLs points at GitHub's HTML `blob/` view rather than
  `raw.githubusercontent.com`, and it is applied unconditionally - including inside
  runnable command lines, which therefore ship as `sh "https://..."`. Both were known
  and deliberately left unpatched (fixing the second is a design question), but they
  were recorded only in `gen_agent_skills.py`'s own docstring, where no consumer
  would find them. `docs/reference/known-limitations.md` now carries them, with what
  it does and does not affect - including that for some skills the failing fetch
  *is* the procedure - and Claude Code is unaffected because it reads the
  installed plugin. No behaviour change.

- **Fixed: `/steer:next` compared a comment against the plugin version.**
  `workspace-snapshot.sh` read `spec/.version` with `head -1`, but `/steer:init`,
  `/steer:adopt` and `/steer:sync` all write that stamp as two lines with the
  managed-by comment first - so every managed repo's snapshot reported the
  comment where the version belongs, and the version-drift check never compared
  two versions. It now extracts the version exactly as `/steer:sync` reads the
  same file. The hook-test fixture wrote a bare version, which is why the suite
  passed over it; it now writes the real two-line stamp.

- **Changed: `/steer:explain` and `/steer:status` now run in a forked subagent
  (`context: fork`, `background: false`).** Both are pure renderers - the whole input is the argument
  (`[feature-id]`, `[this-week | since <date> | milestone]`) and the whole output
  is a shareable page - so each was reading a dozen spine files and a tracker
  query into the *main* session's context to emit one summary. Forked, that read
  happens in a subagent and only the page comes back. Nothing is lost by cutting
  them off from the conversation: neither reads it, and neither asks the user
  anything - `/steer:explain`'s ambiguous-id step now lists the candidates and
  stops rather than asking, because `AskUserQuestion` is removed from every
  subagent. **`background: false`** is set deliberately: a *backgrounded* fork
  runs with the narrower background-subagent tool set, and that set re-admits
  `Bash`/`Edit`/`NotebookEdit`/`EnterWorktree` - the tools these two declare
  disallowed - so backgrounding would have quietly widened a pair of read-only
  renderers. Waiting does *not* put the heads-up ahead of the publish - the
  heads-up is written inside the fork and only a fork's final result reaches the
  main session, so the Artifact permission prompt is the gate that holds.
  The key needs **Claude Code v2.1.218+**; before that release a forked skill
  always blocked the invoking turn, which is the behaviour `background: false`
  asks for, so an older CLI lands on the intended side. Both skills' prose now states the read-only boundary as
  one they keep rather than one the runtime guarantees - upstream documents
  `disallowed-tools` against the invoking turn and is silent on whether it
  reaches a fork. `explain` and `status` are the only two skills that fork; every
  other read-only renderer stays in the main session deliberately - `/steer:report`
  files a bug about what just happened in *this* conversation, and `/steer:roadmap`
  opens issues and drives `/steer:issues`.
- **Documented: `disable-model-invocation` is off-limits on a steer skill**
  (`AUTHORING.md`). It looks like a free way to reclaim skill-listing budget -
  it drops a skill's description from the listing entirely - but it also makes
  the skill **user-only**, so Claude cannot invoke it through the Skill tool at
  all. Every skill in rule `00-router`'s intent table is a model-invocation
  target, the ones that look manual (`setup`, `protect`, `help`) included, and
  `/steer:standards` is worse still: it exists for the surfaces where no hook
  injects the rules, so its listing description is the only thing that tells the
  model to load it there. The listing budget gets trimmed at the source instead.
- **Added: `lspServers` in `plugin.json` - real compiler diagnostics on the edit
  path.** Two language servers matching the stack defaults in rule `10-stack`:
  `typescript-language-server` (`.ts` `.tsx` `.mts` `.cts` `.js` `.jsx` `.mjs`
  `.cjs`) and `pyright-langserver` (`.py` `.pyi`). Claude Code now sees what an
  edit actually broke instead of inferring it from surrounding text, and gets
  jump-to-definition / find-references. This is the supported successor to a
  code-intelligence MCP server: declared in the manifest, nothing for the plugin
  to pin or spawn. **Known overlap, unresolved:** a scaffolded repo also enables
  `typescript-lsp@claude-plugins-official`, whose server declares the same name,
  command and extensions - and when two enabled servers claim an extension "the
  first server registered handles files with that extension and the others never
  start", with a `/plugin` warning. So on a scaffolded repo one of the two is
  inert and which one is not steer's to control. Which side gives way is a
  decision still open at the time of this entry. A server needs its binary on `PATH`: Claude Code skips one it
  cannot launch and reports `Executable not found in $PATH` in the `/plugin`
  **Errors** tab - visible, not silent. `restartOnCrash: false` governs a
  different case, leaving a server that *crashes* stopped instead of restarting
  it. That key needs **Claude Code v2.1.205+**; an older CLI skips a server that
  declares it. steer does not install the binaries and does not gate on them.
- **Added: `$schema` on both manifests** (`.claude-plugin/marketplace.json`,
  `plugins/steer/.claude-plugin/plugin.json`), pointing at the published
  SchemaStore definitions. One line each: editor validation now, and a future
  schema addition shows up as a visible diff instead of something the strict
  validator happens to catch later.
- **Added: `repository` on `plugin.json`** - a documented manifest field the
  plugin was not filling in.
- **Added: end-of-session and worktree-removal teardown are now hooks, not a
  request.** Rules `24-worktrees` and `99-end-of-session` asked the agent to tear
  down the services a worktree started; asking is all a rule can do, it costs
  always-on bytes every session, and the moment it matters is the moment nobody
  is reading a checklist. Two new registrations do it instead. `SessionEnd`
  (`on-session-end.sh`, matcher `logout|prompt_input_exit|other`) stops a **linked
  worktree's** containers and frees its ports, **keeping volumes** - a session
  ending is not the worktree ending, and `clear`/`resume` are excluded outright
  because they continue the same working session. This half is **best-effort**:
  `SessionEnd` shares a 1.5s budget a plugin cannot raise, so the teardown is
  often cancelled mid-run - see the entry below. `WorktreeRemove`
  (`on-worktree-remove.sh`) runs the full `docker:clean` (down + volumes +
  orphans), because the checkout is being deleted and its per-worktree volumes
  become unreachable regardless; it acts on the payload's `worktree_path`, not on
  `cwd`, and always exits `0` - `WorktreeRemove` carries no decision control, so
  the hook can neither report a problem nor stop the removal. Both are scoped
  to a linked worktree with a compose file and
  a defined `docker:*` (or workspace `ws:docker:*`) task, and both are disabled by
  `STEER_NO_WORKTREE_TEARDOWN=1`. A plain checkout's stack is never touched.
- **Added: `check-worktree-trust.sh` also runs on `CwdChanged`.** At
  `SessionStart` it could only cover a session that *started* in a worktree - a
  session that **moves into** a worktree mid-run fires no `SessionStart`, so the
  trust step was silently skipped for exactly the worktrees an agent creates for
  itself, and every `mise run ...` there failed on trust. Not `WorktreeCreate`,
  which looks like the precise event and cannot do the job: it runs *before* the
  worktree exists on disk, and `mise trust -C <dir>` refuses a directory that is
  not there yet. Re-running is free - the first `cd` in inherits the trust and
  every later one exits before changing anything; a plain checkout never reaches
  `mise` at all.
- **Changed: rules `24-worktrees` and `99-end-of-session` now state the hook
  boundary** instead of carrying the teardown command as an instruction - what
  stays the agent's job is stopping the dev servers and watchers it started, plus
  running `mise run docker:clean` by hand for a worktree removed outside a
  session, or on a surface where no hook fires. Both rules scope the claim to
  Claude Code and describe the `SessionEnd` half as best-effort - see the hook
  budget entry below. `check_context_budget.py` is where the payload number lives.

- **Changed: the GitHub MCP server's token is now plugin user config, not a shell
  export.** `.mcp.json` authenticated with `Bearer ${GITHUB_PAT}`, resolved from
  whatever shell launched Claude Code - so every teammate had to edit a `~/.zshrc`
  or `~/.bashrc`, on every machine, and the token sat in the environment of every
  process the session spawned. The plugin manifest now declares a `userConfig`
  field `github_pat` (`sensitive: true`) and `.mcp.json` reads
  `${user_config.github_pat}`: Claude Code prompts for it once at install and
  stores it in the **macOS Keychain**, or `~/.claude/.credentials.json` where no supported keychain exists. The field is deliberately **not** `required`,
  so the degraded path is unchanged - leave it blank and `github` reports
  disconnected, and `/steer:tracker-sync` falls back to the `gh` CLI and then to
  its manual floor, exactly as before. **Breaking for anyone who already had it
  working:** the shell export stops being read on update, so `github` goes
  disconnected until the token is supplied to the plugin once per machine. A
  migration ledger entry rewrites the stale "export it from your shell rc"
  instruction in an already-materialized repo's `README.md`, but no file edit can
  restore access - that half is the human's. Set or rotate it later with
  `claude plugin install steer@e22-plugins --config github_pat=...`. The VS Code mirror
  (`scaffold/vscode/mcp.json`) mirrors the same servers and URLs, with
  authentication as the one sanctioned difference - Copilot has no notion of
  Claude's plugin user config, so `gen_copilot_mcp.py` maps the new placeholder
  onto the `${input:github_pat}` prompted input it always emitted.
- **Changed: the non-Claude skill surface moves from Copilot prompt files to the
  cross-tool `.agents/skills/` tree.** steer shipped skills to Copilot as
  `.github/prompts/steer-<skill>.prompt.md` - **intent capsules** carrying a
  purpose, a when-to-use and an argument list, then deferring: "the fully authored
  procedure lives in the steer plugin's `skills/<name>/SKILL.md`", a file the
  reader could not open. That indirection existed because `SKILL.md` was assumed to
  be Claude-Code-only. It is not: [Agent Skills](https://agentskills.io) is an open
  standard, and GitHub Copilot (CLI, VS Code, JetBrains, cloud coding agent, code
  review), Cursor, Gemini CLI and Codex all discover project skills in
  **`.agents/skills/`**. The surface now ships the **real skill bodies** - all 26,
  including the two `user-invocable: false` gateways that previously got no artifact
  at all - with their mode and supporting files, to one tree every agent reads.
  `gen_agent_skills.py` rewrites the three things that don't travel: intra-skill
  asset paths become relative (the files travel alongside, per the spec's
  colocation convention), shared-bundle paths become URLs into this public repo
  (vendoring the whole shared reference bundle into every consumer repo isn't
  worth it),
  and `/steer:<skill>` becomes `/steer-<skill>` - the same names the prompt files
  exposed, so nothing a teammate types changes. Claude tool grants
  (`allowed-tools` / `disallowed-tools`) are **dropped** rather than mistranslated;
  a skill that was frontmatter-restricted upstream now opens with an explicit note
  that the restriction is enforced **by instruction, not by tooling**, so a body
  reading "the edit tools are unavailable" is not mistaken for a guarantee it
  cannot make. `gen_copilot_prompts.py` / `check_copilot_prompts.py` and the 24
  capsule artifacts are retired; `check_agent_skills.py` gates the new tree for
  drift the same way.
- **Changed: the `copilot-surface-current` capability is now
  `agent-surface-current`.** It governs a tree Cursor, Gemini CLI and Codex read as
  much as Copilot does, so `/steer:sync` telling a Cursor user their "copilot
  surface" is stale was misleading. It also now flags leftover `steer-*.prompt.md`
  files as drift, so the retired surface can't linger beside the new one. `MIGRATIONS.md`
  carries the consumer-side migration: install `.agents/skills/`, delete only the
  `steer-*` prompt files, leave any the team wrote themselves.

- **Fixed: `/steer:init` installs the cross-tool skill surface, and `/steer:sync`
  refreshes the right file set.** Two shipped skills still described the retired
  `.github/prompts/` surface after `.agents/skills/` replaced it. `/steer:init`
  enumerated only the `.github/` Copilot artifacts, so a fresh bootstrap installed
  **no** cross-tool skill surface at all - even though `/steer:adopt` already
  installed it and `templates/scaffold/MANIFEST.md` says init does too.
  `/steer:sync`'s `agent-surface-current` repair named `prompts/` and omitted
  `.agents/skills/`, so the one capability that refreshes that surface described
  the wrong files; it now matches what `scan-capabilities.sh` actually compares
  (`copilot-instructions.md`, `.agents/skills/`, `agents/`, `instructions/`). The
  generated Copilot standards surface also still told VS Code users the skills
  ship as prompt files; it now names the `.agents/skills/` tree.

- **Fixed: the `SessionEnd` teardown is documented as best-effort, because a
  plugin cannot raise that event's 1.5s budget.** Several surfaces described the new
  worktree teardown as something that happens. `SessionEnd` hooks share a
  1.5-second budget, and - verbatim from the upstream hooks reference -
  "Timeouts set on plugin-provided hooks don't raise the budget", so the
  `"timeout": 60` steer declares on that registration is **inert** and a
  `mise run ... docker:down` will often be cancelled mid-run. `WorktreeRemove` is
  unaffected and remains the dependable half. `rules/24-worktrees`,
  `rules/99-end-of-session`, `on-session-end.sh`, the shared lifecycle helper,
  `CROSS-SURFACE.md` and the two docs reference pages now say so;
  `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` is named as the user-side lever where
  a reader would look for it.
- **Fixed: "`SessionEnd` output and exit code are discarded" was wrong on five
  surfaces.** Only the *JSON output fields* are discarded; an `exit 2` shows
  stderr to the user ("SessionEnd | No | Shows stderr to user only"). The
  "cannot block" half was always right, and `WorktreeRemove` genuinely has no
  user-facing channel ("Failures are logged in debug mode only") - so the two
  events are no longer described as if they were the same. steer still exits `0`
  from both; that is now stated as a choice rather than a constraint.
- **Fixed: rules `24-worktrees` and `99-end-of-session` promised a safety net
  that does not exist off Claude Code.** Both asserted the teardown hooks
  unscoped, and `gen_copilot_instructions.py` ships rule prose verbatim - so the
  Copilot standards surface claimed hooks that `copilot-hooks.json` does not
  register. Both now scope the claim to Claude Code, the same way rule 24 already
  qualified its trust-inheritance sentence.
- **Fixed: rule `24-worktrees` still said trust inheritance covered only a
  session *started* in a worktree.** The `CwdChanged` registration added this
  cycle covers a worktree entered mid-session too.
- **Fixed: `ws.sh` printed the spec-spine stamp's comment line instead of its
  version** - the same two-line-stamp bug fixed in `workspace-snapshot.sh` this
  cycle, in the one remaining reader that still used a bare `cat`. `mise run
  ws:status` showed `spine=# Spec-spine version - managed by ...` for every member.
  Extraction now goes through one `ws_spine_version` helper.
- **Documented: the `CwdChanged` trust notices do not reach the user.**
  `check-worktree-trust.sh` claimed its stdout becomes `additionalContext`; that
  holds on the `SessionStart` path only. `CwdChanged` is not one of the four
  events whose stdout the harness surfaces, so mid-session the two
  human-facing notices land in the debug log. The `mise trust` side effect - the
  reason the registration exists - is unaffected. Recorded in the script and in
  `known-limitations`; routing them to stderr is a separate, open change.
- **Added: a migration-ledger entry for the `GITHUB_PAT` -> `github_pat` break.**
  An already-bootstrapped repo's `README.md` still instructs the reader to export
  the token from a shell rc, which stops working on update. The entry rewrites
  that section and tells the human the out-of-repo half no file edit can do:
  supply the token to the plugin once per machine.

- **Fixed: `templates/reference/INVOCATION.md` still framed
  `disable-model-invocation` as "not set **yet**"** and named `tracker-sync` and
  `spec-scaffold` as "the safe first candidates" - contradicting the standing rule
  recorded this cycle, and backwards on the substance. Those two are already
  `user-invocable: false`, so they are hidden from the slash menu and reached only
  when another skill routes to them; adding the flag would close the one remaining
  door and strand them - invisible to the user *and* unreachable by the model.
  Upstream is explicit that the flag means "Only you can invoke the skill."
- **Fixed: `CwdChanged` does not discard its JSON output fields.** A surface
  described the three lifecycle events as uniformly discarding JSON output; that
  holds for `SessionEnd` and `WorktreeRemove` but not `CwdChanged`, which discards
  only `continue` and honours `systemMessage`, showing it as a brief terminal
  notification. `hooks.md` and `CROSS-SURFACE.md` now scope the claim, and the
  trust hook's header records both channels available for surfacing its
  mid-session notices rather than naming one.
- **Fixed: `on-worktree-remove.sh` still said the harness discards its "output and
  exit code."** Only its JSON output fields are discarded, and failures are logged
  in debug mode only - which is what genuinely leaves it no user-facing channel,
  unlike `SessionEnd`. Its `CONSTRAINTS` note and `check-worktree-trust.sh`'s stale
  "cwd comes from the SessionStart payload" (it now has two registrations) are
  corrected too.
- **Fixed: the `GITHUB_PAT` migration entry's precondition is now executable and
  case-sensitive**, so it cannot re-fire against the post-migration `github_pat`
  spelling.
- **Fixed: `/steer:status` was missing from the Artifact-rendering skills** in
  `skills/reference/COVERAGE.md`, which `templates/reference/ARTIFACTS.md` and the
  skill's own frontmatter both list.
- **Fixed: the `CwdChanged` registration claimed coverage it cannot have.** The
  hook header and `docs/reference/hooks.md` both said a worktree entered
  mid-session via `EnterWorktree`, a subagent's `isolation: worktree`, or a
  background session "fires no `SessionStart`" and is therefore covered. Only the
  first is supported: upstream says a subagent "starts in the main conversation's
  current working directory" and merely runs its Bash commands inside the
  worktree, so the session's cwd never moves and `CwdChanged` has no reason to
  fire. The claim is scoped to the move that is real, with a note not to re-add
  the others without a verbatim quote.
- **Fixed: `AUTHORING.md` said a forked skill's "tools come from the agent type
  rather than the caller's turn."** That conflates two upstream columns - "From
  agent type" describes the **system prompt** - and it put `AUTHORING.md`,
  `skills/status/SKILL.md` and `docs/concepts/authorization-model.md` in a
  three-way disagreement. Upstream's own `context: fork` example declares `agent:`
  and `allowed-tools:` together, so the grant still applies; the note now says so,
  and records that a fork runs in the background unless it sets
  `background: false`.
- **Fixed: `/steer:adr` wrote into a spine it never checked for.** Rule
  `31-decision-capture` requires a bootstrap first on a repo with no `/spec`; every
  neighbouring spine skill enforced that and `adr` did not, so it would
  `mkdir -p spec/decisions` into an unmanaged repo. Step 1 now requires the
  `spec/.version` stamp - not a bare `spec/`, which can be an empty folder or a
  foreign OpenAPI directory, which is why `hooks/lib/spine.sh` keys ownership on
  the stamp - and routes a **direct** invocation to `/steer:setup`, whose routing
  table resolves greenfield-vs-adopt rather than leaving that call to the agent.
  A bootstrap calling *in* is carved out: `/steer:init`, `/steer:adopt` and
  `/steer:build` all invoke `/steer:adr` while bootstrapping, so gating on the
  stamp would abort the very callers the step exists to route to.
- **Fixed: `POLYREPO.md` said the system model belongs in the workspace
  `ARCHITECTURE.md` "not any member's"**, contradicting its own artifact split
  and rules `30`/`32`, which keep `ARCHITECTURE.md` per member. Each member
  describes its own repo; the workspace holds the cross-member model.
- **Fixed: the GitHub PAT is not stored "in the OS keychain, not to a file"** on
  every platform - upstream stores sensitive values in the macOS Keychain "or to
  `~/.claude/.credentials.json` on platforms where no supported keychain is
  available", which includes the WSL2 setup the same scaffold README mandates for
  Windows. Corrected on the three surfaces that overstated it; the migration
  entry already said it correctly.
- **Fixed: `claude plugin install steer --config ...` now carries the
  `@e22-plugins` marketplace qualifier** everywhere the repo spells it, matching
  every other plugin-management invocation.
- **Fixed: `SPEC-FRAMEWORK.md` said "no CI enforces" spec<->code coupling** - the
  scaffold ships an advisory `spec-drift` job (rule `55-drift-gates`), and in
  solo trunk it is the only backstop there is.
- **Fixed: assorted enumeration drift** - `AUTHORING.md`'s `hooks/lib` roster
  omitted `worktree-lifecycle.sh`; `CLAUDE.md`'s layout omitted the three
  lifecycle hook registrations; `INVOCATION.md`'s `tracker-sync` driver list
  omitted `build` and `intake`; `docs/reference/skills.md`'s "not forked" list
  omitted `/steer:audit` and `/steer:help`; `HOUSEKEEPING.md` dropped the
  condition on the solo-trunk push gate; `sync/RECONCILE.md`'s permission-tier
  example used a pattern the template ships in `allow`, not `ask`.

- **Fixed: the `CwdChanged` trigger was described too narrowly.** It fires on any
  move of the session's working directory - upstream's example is Claude running
  `cd`; `EnterWorktree` is the worktree-specific form. The carve-out that a
  subagent's `isolation: worktree` does **not** move the session's cwd is correct
  and stays.
- **Fixed: `AUTHORING.md` attached the background-subagent tool-set narrowing to
  `background: false`,** inverting it. A fork runs in the background *by default*,
  which is what narrows the tool set; `background: false` keeps the full set.
- **Fixed: `templates/scaffold/worktreeinclude` had dropped a real uncovered
  case** - a worktree created with `git worktree add` that the session has not
  moved into gets no `CwdChanged`, so it still needs one `mise trust`.
- **Fixed: the `github_pat` migration entry told the applier to prefer re-taking
  one README section,** but two of its three transform rows target text outside
  that section - following the advice left the precondition firing forever.
- **Fixed: the `tracker-sync` gateway header and `INVOCATION.md` listed different
  drivers** for the same routing.
- **Fixed: assorted counts and enumerations deleted rather than re-derived** -
  `CROSS-SURFACE.md`'s "only three things are rewritten" (the generator does
  more), `docs/reference/skills.md`'s "the two user-invocable skills" (nine
  qualify) and its not-forked list, which named a skill that renders no Artifact
  and omitted one that does. The fork claim is now stated as the frontmatter fact
  it can be checked against.
- **Fixed: the GitHub PAT storage wording is now consistent on every surface.**
  The previous cycle corrected three shipped files and left the docs site - the
  page that mandates WSL2, the platform with no keychain - still saying "OS
  keychain" flat.

- **Fixed: shipped surfaces described a skill's frontmatter tool fields as a
  boundary those fields do not provide.** `allowed-tools` grants without
  restricting - upstream: "It does not restrict which tools are available: every
  tool remains callable, and your permission settings still govern tools that are
  not listed" - so `/steer:audit`'s claim that it "cannot branch or commit" was
  half wrong: `EnterWorktree` is genuinely disallowed, but no frontmatter field
  withholds the git verbs, and the bundled scaffold pre-approves `git add`,
  `git commit` and `git push origin`. Leaving the branch and the commit to the dev
  is a boundary the skill keeps, and now says it keeps. Separately,
  `disallowed-tools` is scoped to the invoking turn and "clears when you send your
  next message", so `ARTIFACTS.md`'s rule against dropping `Write` rested on a
  restriction that "applies for the whole invocation" with "no post-run step in
  which the restriction has cleared" - both false, and load-bearing because
  `/steer:audit` renders only *after* the user confirms in a fresh message, by
  which point the restriction is gone. The tier definition carried the same error:
  `disallowed-tools` was said to mean a Tier-1 skill "cannot mutate an existing repo
  file, branch, or worktree", when it withholds the in-place edit tools and worktree
  creation for the invoking turn and says nothing about the git verbs, which are
  Bash and which the bundled scaffold pre-approves. Corrected on `/steer:audit`'s,
  `/steer:status`'s and `/steer:report`'s frontmatter rationale - on `report` it also
  contradicted that comment's own note that it deletes its git-ignored scratch files -
  and on the plugin README's and `AUTHORING.md`'s tier definitions.
  `/steer:audit`'s read-only contract, `/steer:next`'s read-only note,
  `/steer:report`'s temp-file rationale, the plugin README's convention entry, and
  the `.agents/skills` restriction banner - which called the same limit
  "mechanical" - now agree.

- **Fixed: `/steer:doctor` warned about a `template-reconcile.sh` failure mode the
  script normalizes away.** It said a CRLF checkout could make the helper report
  every anchor of a bundled template as a missing gap; the helper strips CR from
  both sides before diffing and "never manufactures a phantom gap".

- **Fixed: `ISSUE-SCHEMA.md` gave two opposite rules for an issue body with no
  managed block.** The fail-closed rule listed it alongside malformed and
  duplicate blocks (leave the body unchanged), while the human-created-issues
  section and the normative `human-form-normalization` fixture both require the
  block to be appended below the preserved body. A body with no block is the
  first-touch case, not a fail-closed one.

## 5.3.0

- **Fixed: the bundled repo README told consumers a confirmation prompt was the
  merge gate.** `templates/scaffold/README.md` read "`gh pr merge` stays behind a
  confirmation prompt", which invites a reader to approve that prompt as if it
  authorized the merge - while rule `45-commit-autonomy` forbids `gh pr merge`
  outright and `GATES.md` -> "Never promptable" states that asking is not
  authorization. The mechanism it described was accurate (`Bash(gh pr merge:*)` is
  deliberately in `permissions.ask`); the framing was not. It now says Claude never merges and the `ask` entry is a backstop to
  decline.
- **Added: rule `92-user-facing-copy` - internal identifiers stay out of end-user
  surfaces.** The standards had a register split for *documents* (PO-facing prose vs
  dev-facing contracts, `TRACEABILITY.md` -> "Two audiences, two registers") but nothing covering the
  product's own end-user surfaces, so ADR numbers, tracker refs, `Q-NNN` ids and spec
  slugs leaked into app UI copy - titles, labels, badges, tooltips, empty and error
  states - and into `/spec/app/` guide copy and release notes, which are read by app
  users, not devs. The new rule names those two surfaces, points naming at
  `spec/glossary.md`, and names where refs do belong (intent, contracts, ADRs,
  `/spec/history/`, the `/spec/app/` runbook, PRs, commits) - `intent.md` included,
  since rule `35-issue-tracker` puts the canonical tracker ref on its `> Tracker:`
  line. The ban is scoped to the guide's *copy*, so the cross-link to
  `spec/glossary.md` that `app-docs.md` ships stays exactly where `TRACEABILITY.md`
  puts it. Its full prose lives in the `traceability` reference, which the
  `reference` skill's topic table and its `COVERAGE.md` index both name. An identifier a user must genuinely quote back - a support code,
  an audit reference - is a product feature with its own contract, not a passed-through
  internal id.
- **Fixed: rule `92-user-facing-copy`'s `spec/**` clause read as a ban on the
  `spec/glossary.md` cross-link the bundled app guide itself ships.** The rule
  listed `spec/**` paths among the internal ids that must never reach
  "`/spec/app/` guide copy", while `templates/spec/app-docs.md` ships
  `See [spec/glossary.md](...)` under its `## Glossary` heading - so a session
  applying the always-on text literally could strip a link the standards
  mandate. The carve-out existed only in the on-demand `traceability` reference
  ("linked from the app guide rather than copied into it"), which an injected
  session never sees. The rule now says the glossary is "linked not copied" in
  the always-on text itself. Wording only - the ban, its two surfaces, and the
  dev-facing runbook exception are unchanged.

## 5.2.0

- **The onboarding front door prompted on its very first action, and had since
  `v3.0.0`.** `/steer:setup`'s detection step was a five-line snippet that
  `.`-sourced three `hooks/lib/*.sh` helpers and then called their functions - and
  a permission rule matches a *single* command string, so a compound snippet
  matches no rule even when its parts are allowlisted (the "Chained commands defeat
  the allowlist" rule this repo already documents). No skill grants a dot-source in
  any form, so there was no established grant to write either. The skill granted
  `git status` / `git rev-parse` / `gh auth status` and then prompted anyway, on the
  one surface where a first-run prompt costs most. Detection now
  runs the new bundled **`scripts/scan-spine-state.sh`** - one read-only call
  printing the repo root, spine state, polyrepo role and declared tracker
  repository - granted with the established `Bash(sh *scripts/<name>.sh*)` form.
  `/steer:sync` (step 1) and `/steer:work`'s cross-repo closing-ref check
  (`CLOSING-REF.md`) had the same ungrantable snippet and move to the same helper;
  `/steer:work` also gains the `Bash(gh repo view *)` grant that snippet always
  needed. `/steer:status`, `/steer:audit` and `/steer:next` named the helper
  functions in prose with nothing granted that could reach them - the first two now
  point at the bundled script, and `/steer:next` reads the polyrepo role from
  `workspace-snapshot.sh`, which now reports it alongside the spine state. As a side
  effect `/steer:setup` no longer fails silently outside a git work tree: the old
  snippet printed nothing at all when `steer_repo_root` found no `.git`, which is a
  real greenfield case it must route.
- **`check_standards.py` now fails on a dot-sourced hook helper in any skill body.**
  `check_skill_script_grants` could not catch the above: it only inspects
  `${CLAUDE_PLUGIN_ROOT}/scripts/*` invocations, so the one gap it exists to prevent
  was invisible to it precisely because the command form was ungrantable. The new
  sibling check scans every `*.md` under each skill directory and points authors at
  the bundled-script pattern.
- **Rule 00 said auto-continue; `/steer:next` said the human triggers it. Rule 00
  wins.** `rules/00-router.md` has told every session to "continue into its single
  best next action only if non-gated", while `skills/next/SKILL.md` ended its routing
  section with "say so as a `Suggested command` - but the human still triggers it",
  and `NEXT-ACTIONS.md` said the block "never auto-executes the recommendation".
  Both cannot hold for the same moment, and the skill that exists to answer "what
  now?" was the one refusing to act on its own answer. `/steer:next` now announces
  and continues into the recommended action when it is **unambiguous and
  non-gated**, and stops at a `Suggested command` when the arbitration was genuinely
  close, the step is gated, or no real command performs it. The mechanism is stated
  where it was previously ambiguous: the continuation is a **fresh invocation of the
  owning skill**, so a Tier 1 navigator never performs Tier 2 writes inside its own
  run and `/steer:next` stays read-only in the sense its frontmatter enforces. The
  same clarification lands in `NEXT-ACTIONS.md`, which is canonical for the block
  and shared by `/steer:init`, `/steer:adopt` and `/steer:build` - so the rule now
  reads the same way whoever emits it.
- **Four cross-references pointed at content that isn't where they said, one of them
  describing a workflow that no longer exists.** Each sends a reader (or an agent
  following the instruction literally) somewhere it will find nothing:
  `SPEC-FRAMEWORK.md` resolved a question's `owner:` via a `## Owners` map in
  `spec/tracker.md` - there is no such heading; the map is `owners:` **frontmatter**,
  which is what `ISSUE-WORKFLOW.md` already calls it. `work/modes/subcommands.md`
  twice said "below" for the marker format and the session list, both of which live
  in `WORK-MARKER.md`; they now name that file and its section. `REVIEW-LOOP.md` §5
  cited "step 4" of `/steer:work --reviewed`, whose mode file has no numbered steps
  at all - it names the **Implement** phase now. And `/steer:build`'s step 5 said to
  "replace the starter `apps/web` ... per `/steer:init` step 5": the bundled scaffold
  deliberately ships **no** starter app (`MANIFEST.md` -> "Deliberately not bundled"),
  so there was nothing to replace, and init's step 5 is toolchain pinning, not app
  scaffolding. That step now says it *creates* the first app, points at
  `LEGACY-TEMPLATE-FORK.md` for the fork case that genuinely has a starter app, and
  cites init step 5 only for the lockfile and `packageManager` pin it really owns.

- **`spec-drift` was instructed as a *label* on four surfaces; it is a kind, and no
  such label exists.** `LABELS.md` states that `bootstrap-labels` creates exactly
  the `source:*` / `needs:*` / `risk:*` set and that kind is carried by the
  `steer:kind` marker plus the GitHub Issue Type, never a label - and GitHub
  **silently drops** a label that doesn't exist. So `/steer:tracker-sync push` (the
  writing gateway), `/steer:audit spec`, `/steer:roadmap` and `SPEC-FRAMEWORK.md`
  were each instructing a create call with a label that would vanish, and
  `/steer:roadmap`'s "that label is reserved for actual drift" distinction was
  unenforceable because a label filter returns nothing. All four now say **kind**.
- **`steer-reviewer`'s evidence rule suppressed the very verdicts
  `/steer:audit spec` fans it out to produce.** The agent's charter said "if you
  cannot cite the line, you do not have a finding", but in a spec-conformance run an
  *absence* is the finding - a criterion with no implementation has no as-built line,
  and `audit/modes/spec.md` says outright "do not require a `path:line` pointer ...
  demanding one would make every verdict unevidenceable". A fanned-out reviewer
  following its charter would drop every `Missing` / `Ambiguous` verdict, which that
  mode calls its priority signal. The agent now carries a scoped exception: cite the
  criterion's spec `path:line` and what you searched to conclude absence. Code-review
  runs are unchanged.
- **`ARTIFACTS.md` told `/steer:audit` it had only one permitted write; its own
  frontmatter documents two.** The temp-only rule ("an Artifact's **only**
  filesystem write is its HTML source ... never a path under the repo working tree")
  is correct about the *Artifact*, but the read-only-skills bullet generalised it to
  every write those skills make - so an agent that loaded
  `/steer:reference artifacts` mid-audit could refuse the `/spec/AUDIT-REPORT.md`
  write its own mode instructs. The bullet now names `/steer:audit` as the
  exception and scopes the temp-only rule to the Artifact's write.
- **`check-unmanaged-repo.sh` claimed it goes silent "once `/spec` exists"; it goes
  silent once the spine is *managed*.** Both the hook header and the user-facing
  card said the notice "clears itself once `/spec` exists", while the code exits
  early only on `managed` and deliberately speaks on `foreign` (a bare `spec/` with
  no `.version`) and `damaged` - the load-bearing rule its own comment states 30
  lines lower. Creating `/spec` *swaps* the message, it does not clear it. Header,
  card, and the `docs/` state table now all say so.
- **`CAPABILITIES.md`'s "two step-6 `absent` exceptions" read as a wider exception
  than it is.** (The count of two was always right; the word "exception" was
  ambiguous about *what* was being excepted.) Several other capability entries say "propose" in their `Repair:` line -
  meaning the read-then-propose discipline every repair follows on `feat/sync`, or
  a human follow-up like `/steer:protect` - so the sentence invited the reading
  that `sync` creates everything else unasked *and* that those entries contradict
  it. Both it and `sync/RECONCILE.md` now say what is actually distinctive: these
  two do not write the file at all until asked. (This wording cost two audit rounds
  to pin down; it is a terminology fix, not a behaviour change.)
- **`INVOCATION.md` and `AUTHORING.md` each cited something that isn't there.**
  `INVOCATION.md` pointed at a section called "Why not disabled yet" - the real
  heading is "Why `disable-model-invocation` is not set yet", so the quoted title
  was unsearchable. `AUTHORING.md`'s `hooks/lib/*.sh` roster listed eight helpers
  where nine exist, omitting `graduation.sh` - a genuinely shared detector
  (`check-graduation.sh` and `check-bash-actions.sh` both source it), so an author
  following the list would not know to reuse it.
- **`SPEC-FRAMEWORK.md` stated the intent-approval gate one status too narrowly.**
  It said an approval "cannot proceed while a blocking question ... is open", but the
  gate `/steer:spec approve` actually enforces (`spec/MODES.md`) is the full
  unresolved set - `open` / `investigating` / `deferred` - and the same file already
  wrote it that way for `contract-approval` two paragraphs later. A blocking
  question parked as `deferred` would have read as passing the gate in the very
  reference the bundle defers to for spec structure. It now names the triple and
  states that deferral is not resolution.
- **Three cross-references named sections that did not exist.** `ISSUE-WORKFLOW.md`'s
  "Completion rules" was a plain-text lead-in cited four times (twice intra-file,
  plus `ENUMS.md` and `ISSUE-SCHEMA.md`) - it is now a real `### Completion rules`
  heading inside the State model, so all four resolve by name. `ISSUE-SCHEMA.md`
  pointed at a "*GitHub Projects v2 - compatibility boundary*" that no heading
  matched; the heading is now "Native issue fields & the Projects v2 compatibility
  boundary", matching the "compatibility boundary" wording `/steer:roadmap` and
  `/steer:tracker-sync` were already using loosely. The two citers that quote the
  title as a `-> *X*` pointer - `ISSUE-SCHEMA.md` itself and `/steer:issues
  backlog`, plus `/steer:issues delegating`, which cited a truncated variant - now
  quote it exactly; the remaining prose mentions name it loosely, which is fine.
  Rule 36's pointer stopped
  implying "Host gating" is a heading (it is a bold label inside Operating model) -
  a `-> "X"` in this repo means a real heading.
- **`/steer:standards` claimed parity it cannot have in a non-code folder.** It said
  the rules it reads carry "the same status they would have if they had been
  injected at startup", but it reads all 35 while the SessionStart hook in
  knowledge-work mode injects 13 and skips the 22 `inject-when`-marked
  code/infra/tracker rules - and `CROSS-SURFACE.md` names this skill as the Cowork
  fallback for exactly that surface. It now claims the same *authority*, says the
  *set* is deliberately wider, and tells the agent to ignore rules that don't fit
  the work rather than treat them as contradictions.
- **`REVIEW-LOOP.md` §1 sent the plan gate to the one reviewer §3 says returns
  nothing.** Under a heading marked non-negotiable it said "the gate is a
  `steer-reviewer` subagent (or `/code-review`)", while §3 and §5 both state the
  plan gate uses a fresh general subagent and explicitly *not* `steer-reviewer`,
  which needs `path:line` evidence in existing code a prospective plan can't
  supply. §1 now names which reviewer belongs to which gate.
- **`CONVENTIONS.md` asserted a task vocabulary the workspace profile deliberately
  lacks.** "Every product repo exposes the same task vocabulary" and "`mise run
  dev:setup` must always produce a working local environment" carried no profile
  scoping, while rule 15 and `POLYREPO.md` make "no `dev:setup`, no linters,
  `ws:`-prefixed tasks only" a stated workspace invariant. Both statements are now
  scoped to the code-bearing profiles, with the workspace exception named.
- **The scaffold's `ARCHITECTURE.md` told every consumer repo that
  `/steer:audit spec` compares that file against `/spec`; it compares neither.**
  The "why this lives at the root" rationale credited the split with enabling a
  comparison `audit spec` does not perform - that mode diffs the as-built `/spec`
  spine against the tracker spec export and reads no code and no
  `ARCHITECTURE.md`. Staleness of this file is `/steer:audit code`'s DX & docs
  dimension. The drift-class rationale is unchanged; only the false attribution
  is gone. `spec/SKILL.md` named "the code" / "the as-built code" as the operand
  in the same way, in the two places it routes to `audit spec`; both now say the
  as-built `/spec` spine, which is what stands in for the code.
- **Two surfaces named `/steer:audit spec` as a caller of `/steer:spec validate`;
  it has never been one.** `SPEC-FRAMEWORK.md` - the reference the rest of the
  bundle defers to for spec structure and `validate` - and `spec/MODES.md` both
  listed it alongside the three real
  `/steer:issues` callers, but `validate` appears nowhere in the audit skill tree:
  `audit spec` is a spec-vs-spec conformance diff with exactly two inputs (the
  as-built `/spec` spine and the tracker export) and no such precondition. A
  phantom gate in the authoritative place reads as a guarantee that no code
  provides. Both now list only the callers that exist; whether `audit spec`
  *should* gate on `validate` is a separate question, not settled here.

- **`HOUSEKEEPING.md`'s own three-action summary still forbade the delete rule 22
  now permits.** The absorbed-source deletion case landed in the taxonomy
  carve-out and the junk section, but not in the definitional list at the top of
  the file that states the contract - which still read "**Delete** - only true
  junk". So the reference `/steer:tidy` is sent to "for the full detail"
  contradicted both the always-on rule and its own later sections, and an agent
  honouring it would have moved an already-absorbed source into
  `/spec/reference/` - the second copy the carve-out exists to prevent. The
  summary now names both cases and keeps the `.gitignore` step scoped to true
  junk.
- **Rule 36 pointed at a "full tiering" its target never carried.** The rule's
  trim replaced the inline `allow`/`ask` enumeration with a pointer offering "the
  full tiering and rationale" in `ISSUE-WORKFLOW.md`'s "Host gating", but that
  block documented
  only the `gh issue create`/`edit`/`comment` -> `allow` tier and the blocked-create
  fallback. The tiering survived nowhere in the shipped reference bundle an agent
  can load - only in the docs site and as machine-readable config - so the
  pointer, which also reaches the Copilot surface verbatim, promised more than the
  reference held. "Host gating" now carries the three tiers it is cited for: the
  `allow` verbs, the two MCP write tools under `ask`, and the per-skill
  `allowed-tools` re-grants (`/steer:tracker-sync` both, `/steer:report` only
  `issue_write`) - including the caveat that a grant fires only on a direct
  invocation, so the gateway's, reached transitively, does not - explicitly
  scoped as Claude Code's.

- **Resolved a contradiction between `/steer:tidy` and rule 22 on deleting an
  absorbed spec source.** `tidy/SKILL.md` proposed deleting a spec/requirements
  doc whose bytes match a committed `spec/sources/**/original.*` - correct, since
  `/steer:intake` has already absorbed it and moving the stray would just
  duplicate the source - while rule `22-housekeeping`, tidy's own later bullets,
  and `HOUSEKEEPING.md`'s junk section all said only true junk is ever a deletion
  candidate. Two shipped surfaces permitted what four forbade, and the rule text
  also reaches the Copilot surface. Rule 22 now carries both cases, and the
  `.gitignore`-pattern requirement is scoped to **true junk only** - a
  `.gitignore` pattern makes no sense for an absorbed spec doc whose next version
  is expected. Deletion stays **never automatic** and always waits for a yes, on
  every surface. (#446)

- **Reclaimed always-on context budget, and turned the rules ratchet down for the
  first time.** `rules/*.md` sat at 68,222 B of a 68,400 B ceiling - 178 bytes -
  so the next rule edit that added prose would trip the gate even when the
  wording was right. 1,632 B came out across nine rules - 00, 10, 24, 30, 36, 45,
  50, 62, 99 - mostly by removing prose a `templates/reference/` file already
  carried or by compressing wording in place; no rule lost an imperative it was
  the only home for. **One imperative did leave the always-on surface:** rule 45's
  "don't retry a declined push - graduate instead" is no longer in any rule. It
  survives in `GATES.md` §5 and in the trunk-push hook's own repeat reminder - so a
  Claude session still meets it at the moment it matters, but the Copilot CLI,
  where that repeat is a silent allow, now reads it on demand rather than every
  session. The ceiling drops 68,400 -> 67,500 - less than was reclaimed, so headroom
  grew roughly 5x at that point in the change; rule 22's absorbed-source correction
  below then spent 360 B of it. For current figures run
  `uv run python scripts/check_context_budget.py --report` - a byte total pinned in
  prose goes stale on the next rule edit. (Per-rule attribution of the 1,632 B is
  deliberately not restated here; `scripts/check_context_budget.py`'s ratchet note
  is the one place that records it.) (#443)
- **Trimmed the skill-listing routing surface by 232 chars.** `reference` stopped
  parenthesising each topic that its own `when_to_use` already explains in
  question form; `spec` and `intake` dropped restatement, and `work` additionally
  dropped "from local Claude Code" - correct, since the same description is
  mirrored into the shipped Copilot prompt, which is not local Claude Code. Seven
  literal
  subtopic tokens went with it (`commit style`, `spec routing`, `audit evidence`,
  `subagents`, `durable state`, `Mermaid`, `LikeC4`) - the topics stay reachable
  through `reference`'s eight doc-name arguments and its `when_to_use` phrasing,
  but those exact words are no longer anywhere in the routing surface. The
  12,400-char ceiling is deliberately held - lowering it from the resulting
  11,978 would leave less than the ~521 chars that ceiling was chosen to buy.
  (#443)
- **`/steer:questions` factored its legacy-format handling into a just-in-time
  sibling.** `SKILL.md` was 16,985 B - 97% of the 17,500 B compaction cap, past
  which auto-compaction silently drops the tail of an invoked skill mid-run. The
  legacy `SPEC-QUESTIONS.md` heal and the legacy `- [ ]` checkbox sweep are a
  conditional migration path, so they now live in `skills/questions/LEGACY.md`,
  read only when a sweep actually meets one. The triggers and the "a `- [ ]`
  outside `## Open questions` is a PO gate" warning stay in `SKILL.md`; the body
  drops to 15,665 B (90%). (#443)
- **`/steer:doctor` now names the plugin by its qualified id when telling you to
  reinstall.** It said `/plugin uninstall steer` while every install instruction -
  `README.md`, the installation page, and the launch checklist's uninstall
  block - uses `steer@e22-plugins`. Now symmetric. (#448)

- **`/steer:doctor`'s CRLF repair command now carries handover framing, and its
  §0 stop-state has a next-action.** The in-place
  `find ... -exec sed -i 's/\r$//'` unblock was printed with no instruction about
  who runs it, even though the skill declares `disallowed-tools: Edit, Write`
  and its own shell-rc guidance is explicit ("Print this for the dev to run -
  never edit their shell rc yourself"). It now says the same thing, for the same
  reason. Separately, §0 (plugin integrity) can halt the run - a CRLF-mangled
  install means no bundled script can execute - but `## Recommended next
  actions` had no row for it, leaving the one stop-state that isn't about the
  host machine with no prescribed action; it is now the highest-precedence row.
  (#445)
- **Fixed: the SessionStart hook no longer describes itself as running "once per
  session".** `inject-standards.sh`'s header claimed `startup | resume | clear`,
  but `hooks.json` registers `startup|resume|clear|compact` and there is no
  once-per-session guard - `compact` can fire repeatedly within one session.
  Re-injecting after a compaction is the *correct* behaviour (a compaction can
  drop the injected rules), so the defect was the description, not the hook. The
  hook header, `/steer:standards`, and the root README now all name the four
  matchers and say why `compact` is among them. (#444)
- **`/steer:sync` can now create a missing `.gitattributes`, with consent.** A
  managed repo with **no** `.gitattributes` at all never got one: step 5
  reconciles additively *into files that already exist*, and no capability
  covered this file - so a repo adopted before the scaffold carried one (< 3.12.0),
  or one that lost it, stayed exposed through every steady-state sync. That is
  the exact exposure that produced the v5.0.0 CRLF release, where a CRLF shell
  script did not warn but failed to **parse**. New `line-ending-normalization`
  capability: `scan-capabilities.sh` reports the file present or absent, and on
  absent `/steer:sync` **proposes** creating it from
  `templates/scaffold/gitattributes` and waits for a yes - one of only two
  step-6 `absent` cases (with `compose.yaml`) that does not create unasked,
  because the file changes how git treats every subsequent write. It affects
  future writes only and **never** runs `git add --renormalize .`; converting
  content already committed as CRLF stays a deliberate human one-shot. The probe
  is presence-only by design - content pins remain step 5's additive reconcile.
  (#447)

## 5.1.0

- **Fixed: bundled scripts no longer ship with CRLF line endings on a Windows
  install.** With no line-ending attributes set - the repo's `.gitattributes`
  covered only `CHANGELOG.md merge=union` - a checkout under `core.autocrlf=true` (the
  Git for Windows default - a WSL session reading a Windows-side plugin directory
  hits it too) rewrote every bundled script to CRLF, and a CRLF shell script does
  not warn, it fails to **parse**: `hooks/lib/{repo-root,spine,scope}.sh`,
  `scripts/scan-{capabilities,invocations}.sh` and `scripts/template-reconcile.sh`
  all died with `syntax error near unexpected token $'{\r'`, so `/steer:sync`
  broke on its opening move. The repo now pins `* text=auto eol=lf` plus
  per-extension `eol=lf` (and marks binaries `binary`), which normalizes both the
  index and the checkout regardless of the consumer's `core.autocrlf`. (#438)
- **Fixed: `template-reconcile.sh` can no longer manufacture phantom gaps from a
  line-ending mismatch.** It now strips CR from **both** files before extracting
  anchors. Previously a CRLF bundled template gave every anchor an invisible
  trailing `\r`, so nothing matched the consumer's LF file and the template's
  *entire* anchor set was reported as missing - the dangerous half of the bug
  above, because it exits 0 and looks like a normal result. A caller acting on it
  would have spliced ~100 duplicate sections into files that already had them, in
  the one step whose contract is "additive, never clobber". (#438)
- **`/steer:adopt` and `/steer:init` now scaffold consumer repos with a
  line-ending policy.** The bundled `gitattributes` gained the same
  `* text=auto eol=lf` normalization (plus `binary` for images/fonts and `-diff`
  for lockfiles), so a Windows contributor can't commit CRLF into a managed repo's
  `scripts/*.sh`, Docker entrypoints, or the `.github/` Copilot surface that
  `/steer:sync` re-copies verbatim. (#438)
- **`/steer:sync`, `/steer:init` and `/steer:adopt` now name `.gitattributes` and
  `.worktreeinclude` in the set they reconcile additively.** `scaffold_reconcile.py`
  has always handled both as the same line-based kind, and the scaffold
  `MANIFEST.md`'s `gitattributes` row already directed the reader to that helper -
  but all three skills
  enumerated only `.gitignore` plus the JSON configs, so the behavior for an
  existing `.gitattributes` was indeterminate: one shipped instruction said merge
  it, another implied it wasn't in scope. This makes the enumerations match the
  helper and the manifest. It widens **reconciliation** only: `/steer:init` and
  `/steer:adopt` already install `.gitattributes` outright from the install map,
  and `/steer:sync` still splices solely into files that already exist - so a
  steady-state repo with no `.gitattributes` at all is the one case still needing
  a manual copy. (#438) *(Superseded: the create-missing gap named in that last
  sentence was closed by the `line-ending-normalization` capability - see
  `[Unreleased]`, #447.)*
- **Fixed: `/steer:sync` no longer prompts mid-run on its own template
  reconciliation.** Its `allowed-tools` granted `scan-capabilities.sh`,
  `scan-invocations.sh` and `scaffold_reconcile.py` but not
  `template-reconcile.sh`, which step 5 reaches indirectly through the Template
  reconciliation convention - so the heaviest step of the skill stopped for a
  permission prompt. Every sibling that runs the script (`adopt`, `build`,
  `spec-scaffold`) already granted it. (#438)
- **`/steer:doctor` gained a §0 plugin-integrity check.** It greps the installed
  `hooks/` and `scripts/` for CR before running anything else and reports a
  CRLF install as a plugin fault rather than a missing prerequisite. This check
  is deliberately a plain `grep` run by the skill, not a bundled script: under
  the fault it detects, no bundled script can execute - a shell-based detector
  would share the failure it is meant to diagnose. (#438)
- **Fixed: `/steer:explain` now reads a product's design tokens from
  `DESIGN.md`.** It sourced them from the product `CLAUDE.md`, which no other
  surface names as a token source - `rules/88-artifacts.md`,
  `reference/ARTIFACTS.md` and `reference/COVERAGE.md` all specify `DESIGN.md`
  (repo root or `apps/<app>/DESIGN.md`). A repo that had populated a `DESIGN.md`
  therefore got the `artifact-design`/`dataviz` house default on its stakeholder
  pages, silently, with nothing to indicate the declared tokens had been ignored.
  The trailing claim that `artifact-design` "already reads them" is also dropped:
  that skill supplies the house default, it does not read a product's token file.

## 5.0.0

- **Changed:** the ADR threshold is now **reversal cost, not novelty**, and a first-time
  pattern no longer triggers one. Rule `30` asked for an ADR on "a new cross-cutting
  **pattern**", rule `80` classed "new pattern" as Large, and rule `50`'s Definition of
  Done said "architectural choices captured as an ADR" with no threshold at all - so in a
  young codebase, where nearly every pattern is new, ordinary work kept producing decision
  records nobody reads. An ADR is now for a choice whose undoing would mean changing work
  built on top of it; a pattern used in **one** place is a `contract.md` line and earns an
  ADR on its **third** use, the same 3+ threshold `DESIGN.md` already uses for design
  tokens. The practical test, stated in `/steer:adr`: if you cannot name the work a
  reversal would force you to redo, it is not an ADR yet. **`hard-to-reverse` and
  `cross-cutting` remain triggers** - only novelty is dropped; a cross-cutting choice is
  costly to reverse by construction. Rules `30`, `50`, `80`, the `adr` skill, and
  `docs/decisions/` move together.
- **Changed (breaking):** `feature_status` narrows to **`draft · approved · live`** - the spec stops
  mirroring delivery progress. `implemented` and `validated` are **retired**. Both were
  pure restatements of the issue's `validate`/`done`: `ISSUE-WORKFLOW.md` declared the
  spec `Status:` *derived* from the issue `steer:state`, but it was stored in `intent.md`
  and hand-edited, so it was a derived value nobody recomputed - seven of the crosswalk's
  nine rows carried no information the issue did not already hold, while every merge,
  close and reopen had to be replayed by hand into a second file. `reconcile` existed
  largely to repair what that missed. The spec now holds only the two facts no issue state
  implies: the PO approved this scope (`approved`) and users can see it (`live`, which an
  accepted close does **not** imply). `Status:` therefore moves at exactly two human
  events - `/steer:spec approve` and the release - so a merged PR, a close, or a reopen
  can no longer leave it stale. **A feature reading `approved` whose issue reads `done` is
  now the intended pairing, not drift.** Reading rule: "is it built?" is an issue
  question; "was this scope approved?" and "can users see it?" are spec questions.
  `reconcile --all` drops the *merged PRs that left a stale `Status`* sweep entirely and
  narrows the closed-feature sweep to a `live` intent whose issue never went terminal;
  `/steer:work status|resume|finish` and `/steer:tracker-sync transition` no longer touch
  the spec. Moves together: `enums.registry`, `ENUMS.md`, the `ISSUE-WORKFLOW.md`
  crosswalk (kept, now a statement of independence), `feature-intent.md`,
  `NEXT-ACTIONS.md`, `TRACEABILITY.md`, the `all-clean-no-action` fixture, and the
  `spec`, `work`, `tracker-sync`, `issues`, `audit`, `status`, `explain`, `roadmap`,
  `next` and `build` skills. A ledger entry migrates adopted repos: `implemented` ->
  `approved`, `validated` -> `approved` (or `live` only where the repo shows a real
  release), touching no issue, and the *PO validated the working demo* checkbox now
  carries the acceptance record that `Status: validated` used to imply.
- **Changed:** the action history (`/spec/history/`) is now a log of **notable events**,
  not one entry per merged change. An entry is written when the *why* is something the
  commit history and the reviewed PR cannot reconstruct - a ratified decision (ADR
  `Accepted`, intent approved), a scope change to an approved intent, a repo-level event
  (bootstrap, adoption, plugin sync, solo-trunk graduation), an absorbed PO source
  document, or a production incident and its follow-up. An ordinary change writes none:
  its record is the commit plus the PR, which already carry what changed, when, by whom,
  and the tracker ref, so the hand-written entry duplicated version control for no added
  information - and a log padded with routine entries is one nobody reads, which costs the
  decisions worth finding. Rules `30`, `32`, `50`, `55`, `75`, `99`, the consumer PR
  template, `TRACEABILITY.md`, `GATES.md`, and the installed `spec/history/README.md` all
  move together. Every skill that writes an entry today (`adr`, `spec approve`, `protect`
  graduation, `init`, `adopt`, `sync`, `intake` (one entry per absorb - see below),
  `build`'s v0 handoff, the hotfix
  follow-up) already fires on a
  notable event, so none of them change. The advisory `spec-drift` CI job keeps its
  existing path filter - a repo mid-migration is still not flagged - but rule `55` no
  longer advertises a history entry as a way to clear it, since updating the owning
  `contract.md` / `intent.md` is now the only routine path for a behavior change.
- **Changed:** the **Change-size model** (rule `80`) is now authoritative for per-change
  ceremony, and the **Tiny** class is a real exemption instead of advisory prose. Rule `80`
  said Tiny (≈<20 lines, no logic change) could "just open a PR", but Issue-first (`36`)
  required an issue before the first mutation with size-blind exemptions, and Definition of
  Done (`50`) applied unconditionally - so a typo fix still cost an issue, a branch, a spec
  check, and the full DoD sweep. Tiny now needs **no issue, no spec update, no ADR, no
  plan**: the PR is the record and the audit-evidence anchor. `36` carries the carve-out in
  its out-of-scope list, `50` marks the size-gated items and states that rule `80` sets the
  thresholds. Guarded on both sides: Tiny requires *zero* behavior change (any behavior
  difference is Small at minimum, however few the lines), anything under High-risk areas is
  **Risky** at any line count, and an arguable class takes the larger one.
- **Fixed:** the ADR reversal-cost reframe reached the two surfaces it had missed.
  `SPEC-FRAMEWORK.md` still listed "you are introducing a new pattern that other
  features will follow" as a write-an-ADR trigger - the exact novelty bar the reframe
  removed - and it is the document `/steer:adr` names as "Full guidance" and rule `30`
  declares canonical, so an agent that followed the pointer read the retired rule.
  Rule `99`'s end-of-session checklist likewise still asked "architectural choice made
  -> ADR written?", the same un-thresholded formulation the reframe set out to delete,
  injected into every session alongside rule `50`'s corrected wording. Both now state
  reversal cost as the bar and that a first-time pattern is not an ADR.
- **Fixed:** the **Tiny** exemption reached the three consumer-facing surfaces that
  still stated issue-first as an absolute. `ISSUE-WORKFLOW.md` - which rule `36` names
  for "Full rationale" - enumerated an exempt set that read as complete and omitted
  Tiny; the scaffold's `CLAUDE.md`, installed as durable context in every consumer
  repo, said solo-trunk keeps an issue for "every change"; and the `setup` skill said a
  GitHub-adopted repo "keeps the issue per change". All three now defer to the
  Change-size model, so a ≤20-line typo fix is no longer told to file an issue rule
  `36` says it does not need.
- **Fixed:** `hooks/lib/lifecycle.sh` no longer presents the retired five-value
  `feature_status` ladder as the current vocabulary. Its docstring published
  `implemented` and `validated` as canonical while naming `enums.registry` - now
  `draft|approved|live` - as its single source of truth. The two case arms **stay** as
  tolerance for an adopted repo that has not yet run the migration ledger entry, but
  are labelled as retired, and the docstring now states the intended consequence of the
  spec/delivery split: `approved` is what a built-but-unreleased feature reads, so a
  question gated past `intent-approval` ranks as a later transition rather than
  blocking now. No gate could have caught this - `check_standards.py`'s enum sweep
  reads `.md` under `rules/`, `skills/`, `templates/` only, never shell.
- **Fixed:** rule `55`'s "Mechanics" pointer routed to `/steer:reference gates`, which
  loads `GATES.md` - in-session human decision prompts, containing no drift-gate
  content at all. The drift-gate mechanics live in `TRACEABILITY.md`, so the pointer is
  now `/steer:reference traceability`.
- **Fixed:** `TRACEABILITY.md` - the canonical drift/living-docs reference - no longer
  contradicts the notable-event narrowing inside its own pages. Its "the log serves"
  list still promised **auditability for any change**, and both worked examples still
  had Claude write a history entry for an ordinary merged change (shipping an approved
  CSV export; an N+1 perf refactor) - the exact per-merged-change shape the narrowing
  retired, in the document that teaches the pattern by example. The examples now write
  none and say why, and the audit claim is scoped to notable events with the commit and
  reviewed PR named as an ordinary change's record. The stale "**eight** review-sensitive
  classes" count in the same file and in the `reference` skill's `COVERAGE.md` is now
  **nine**, matching rule `55` and the shipped PR template's nine checkboxes.
- **Fixed:** rule `30`'s prototype paragraph still stated issue-first as an absolute
  ("a GitHub-adopted repo still keeps the issue"), and it is the rule the `setup` skill
  names as canonical for exactly that prose - so the deferring surface knew about the
  **Tiny** exemption while the surface it defers to did not. Rule `30` now reads "for
  any change above Tiny".
- **Fixed:** the two issue-first **hooks** now state the **Tiny** carve-out. Rounds of
  doc fixes cleared `ISSUE-WORKFLOW.md`, the scaffold `CLAUDE.md`, the `setup` skill and
  rule `30`, but `check-write-nudges.sh` and `reconcile-issue-first.sh` are the surfaces
  that quote the rule *directly into a live session*, and both still enumerated the
  exempt set as "not spec, docs, or lockfiles" - asserting a complete list and getting
  it wrong, so a ≤20-line typo fix was nudged to file an issue rule `36` says it does
  not need. Both remain advisory and fire once per session; only the text changed.
- **Fixed:** `TRACEABILITY.md` now documents the advisory `spec-drift` CI job. Rule `55`
  shed those mechanics to reference prose and points at this file - but the mechanics
  were **deleted, not relocated**, so the pointer led to a document that never described
  the job, and the recorded byte-budget rationale for a ceiling raise claimed a move that
  had not happened. §5 now carries the job: warns-never-blocks, what clears it
  (`contract.md`/`intent.md` routinely; a dated history entry or a mid-migration
  `spec/HISTORY.md` also match the filter, the directory README does not), and that it
  runs on push to `main`, making it the only spec-drift signal in solo-trunk.
- **Fixed:** the action-history **worked examples** no longer teach the shape the
  notable-event narrowing retired. Both `TRACEABILITY.md` §2 and the installed
  `spec/history/README.md` illustrated an entry with "CSV export added to vendor list" -
  an ordinary shipped feature - the first sitting beside prose that now says that
  exact scenario writes no entry, the second 49 lines below its own "**An ordinary
  merged change writes no entry.**" The one example a consumer reads contradicted the
  rule directly above it. Both now show an ADR ratification, and the slug examples in
  `history-entry.md` and `history-readme.md` follow.
- **Fixed:** `/steer:intake` writes **one** `/spec/history/` entry per absorbed source
  version, not one per absorbed change. Its record step said "for every absorbed change
  ... write **one** entry file", and step 3 of the same pipeline splits a source diff into
  many per-heading units - so a single document absorb could emit a dozen entries, the
  padding the notable-event narrowing exists to prevent. Rule `32` and
  `history-readme.md` both make "a PO source document absorbed" a single event, and
  intake's own edge-case row already wrote one per absorb; only the pipeline disagreed.
- **Fixed:** `/steer:work`'s find-or-create step and the SDLC deck both stated
  issue-first as an absolute ("no change without an issue"). Both now carry the **Tiny**
  qualifier, matching rule `36`. The onboarding deck's matching line follows.
- **Fixed:** the v4.0.0 action-history migration no longer *installs* the retired
  per-change obligation into the repos it migrates. Its action table told the migration
  to rewrite the consumer PR template's living-docs checkbox to "a `/spec/history/`
  entry exists **for this change**" - the shipped template now reads "only if this PR is
  a notable event; an ordinary change needs none", and the template is `Verbatim: no`,
  so nothing re-copies over the stale wording a mid-migration repo would receive. The
  ledger now takes that checkbox verbatim from the plugin. Its step 4 also justified the
  migration's own history entry as "the PR applying this is itself a merged change" -
  true, but the retired rationale; the entry is earned because a spine migration is a
  repo-level event.
- **Fixed:** the shipped `spec-question` issue template said to write an ADR "when the
  decision is **architectural or** hard to reverse" - the `or` left un-thresholded
  "architectural" as a sufficient trigger, the same formulation the reversal-cost
  reframe deleted from rule `99`.

## 4.0.0

- **Fixed:** the action-history migration's second precondition can now detect every
  surface its own action table rewrites. It grepped a single pattern, `/?spec/HISTORY\.md`,
  across all seven files - but three of them never carried that token: `CLAUDE.md` and
  `spec/PRODUCT.md` name a bare `` `HISTORY.md` `` and `spec/sources/*/source.md` carries
  `[HISTORY entry · ...]`. Once step 1 created the directory the shape check went quiet, so a
  step 3 that missed any of those three converged to "already migrated" and the stale prose
  was never re-detected. Worst for a **polyrepo member**, which has no local
  `spec/HISTORY.md` at all, leaving the grep as the only detector. The precondition is now
  split into two file-scoped greps, keeping `ci.yml` on the original unescaped pattern so
  the idempotency invariant above is untouched.
- **Fixed:** `/steer:sync` no longer tells an `infra` repo to skip `compose.yaml`. Its
  profile note read "an `infra` repo reconciles the root infra `mise.toml` + infra CI,
  never `package.json`/`compose.yaml`", but `compose.yaml` is **core for every profile** -
  an `infra` repo with no local services *may* delete it, which is permission, not
  exclusion. So sync was instructed to skip a Layer 0 file on an `infra` repo that
  legitimately runs backing services. The `package.json` half was correct and stays.
- **Fixed:** `/steer:init` and `/steer:sync` now carry the same polyrepo action-history
  branch the other history-writing skills do - in a member, write the entry to the
  **workspace** when `workspace.path` resolves, and fall back to the PR description only
  when it does not. Both previously skipped straight to the PR-description fallback, so a
  member with a resolvable local workspace checkout never got a durable entry. Also drops
  a stale `(step 4)` cross-reference in `/steer:sync` that pointed at the migrations step.
- **Fixed:** `scan-version-pins.sh` now prunes `.claude/worktrees`. Linked worktrees are
  full checkouts of the same repo, so every scanned file was reported once per live
  worktree and a violation on another branch was reported against the branch you are on.
- **Changed (breaking):** the action history is now a **directory of immutable per-entry files**
  (`spec/history/YYYY-MM-DD-HHMM-<slug>.md`) instead of the single append-only
  `spec/HISTORY.md`. The old file put every PR's entry at the same anchor - the top of
  `## Entries` - so **every pair of concurrent PRs conflicted there**. The conflict is
  positional, not content-based, so finer date/time granularity in the heading does not
  help; and git's `union` merge driver, the obvious cheap fix, is actively unsafe for
  this file: union is *line*-based, so when two entries share a trailing line
  (`- **Areas:** apps/web` is the common case, `Areas` being the template's last field)
  it splices the two blocks together and **silently drops a field**, producing a clean
  merge with no conflict markers that no reviewer ever sees - verified against the
  shipped template's exact field order. One file per entry means two PRs write different
  paths, so there is nothing to resolve, and it suits an append-only audit log better:
  entries are immutable, a correction is a new entry carrying `- **Corrects:**`.
  New templates `templates/spec/history-readme.md` (the format doc, installed as
  `spec/history/README.md`) and `templates/spec/history-entry.md` (per-entry, on demand)
  replace `templates/spec/history.md`. The spec-drift CI gate now clears on any
  **date-named** `spec/history/` entry (the directory's own `README.md` format doc does
  not clear it - editing the format doc is not writing an entry) and still accepts the
  legacy single-file path, so a repo mid-migration is not flagged; `hooks/lib/spine.sh`
  accepts **either** shape as a present action
  history so an unmigrated repo is not reported `damaged`. Rules `20`, `26`, `30`, `32`,
  `35`, `50`, `53`, `55`, `61`, `62`, `75`, `99`, the `/steer:reference traceability`
  prose, the PR template, and every skill that records an entry (`init`, `adopt`, `sync`,
  `spec`, `adr`, `intake`, `protect`, `build`, `work --hotfix`) - plus `next`, which only
  reads them to orient - now name the
  directory. Existing repos are carried forward by a **`MIGRATIONS.md` ledger entry**,
  which creates `spec/history/`, **freezes** `spec/HISTORY.md` as the
  pre-migration archive (deliberately *not* split - those entries are immutable
  evidence), rewrites the path in the live instruction surfaces `/steer:sync` can reach,
  and logs the migration as the directory's first entry. That entry is idempotent by
  construction: its precondition greps only for an **unescaped** mention of the legacy
  path, so the bundled `ci.yml` may carry `spec/HISTORY.md` only as the escaped regex
  literal `^spec/HISTORY\.md$` and never as a bare token in a comment or operator
  message - otherwise the block the entry copies **verbatim** would satisfy the
  precondition forever and mint a duplicate history entry on every `/steer:sync`.
  `check_standards.py` enforces that invariant on the bundled template so it cannot
  regress.
- **Changed:** a `MIGRATIONS.md` ledger entry is now authored as `### [Unreleased] - <what>`
  and renamed to `### vX.Y.Z` by the release, instead of being keyed to a guessed version.
  An entry lands in an implementation PR, which merges *before* the release that names it,
  so the introducing version is not knowable at authoring time - and a guess is not a
  cosmetic error: a key **below** the version the entry actually shipped in is read as "at
  or below the stamp" by every repo stamped in between, so `/steer:sync` **silently skips
  the migration** and nothing ever reports it. `[Unreleased]` is never at or below any
  stamp, so a forgotten rename is safe and self-correcting - the entry is always walked and
  applied by its own precondition. What ships is the convention itself - the ledger's
  authoring prose and its entry template; the pending entry's own heading is renamed to a
  real version by the release PR, so a consumer never receives an `[Unreleased]` key.
  `/steer:sync`'s ledger walk now says so explicitly: a non-version heading is always
  walked by precondition rather than compared against the repo's stamp.
- **Fixed:** `/steer:tracker-sync`'s idempotent-push guardrail searched only **open**
  issues before creating one, contradicting both its own `search` operation and the
  normative dedup contract in `ISSUE-SCHEMA.md`, which require **all** states. The
  guardrail governs *every* create, so the narrow version won in practice: a finding
  closed as a false positive is invisible to an open-only search, so the next
  `/steer:audit` + `publish-audit` re-filed it - defeating the reconcile-not-accumulate
  guarantee. Both sites now say open *and* closed - the guardrail and the numbered
  `push`-from-drift procedure, which carried the same narrow instruction - and a closed
  exact match routes through the reopen-or-link-follow-up protocol.
- **Fixed:** `/steer:sync` step 3 short-circuited the whole migration walk - "if `FROM`
  already equals `TARGET`, there are no pending migrations; skip to step 5" - which
  stranded an `### [Unreleased]` ledger entry on exactly the repos already stamped at
  that version, the failure the `[Unreleased]` keying convention exists to prevent. The
  stamp is an optimization; the precondition is the safety mechanism. Step 4 now always
  walks version-less entries.
- **Fixed:** the two solo-trunk issue-first advisories offered `'(#N)' in the subject` as
  an alternative to a `Closes #N` trailer. GitHub does not close an issue on a bare
  `(#N)` cross-reference, so an agent taking that option left the issue open and failed
  rule 50's Definition of Done - and in solo-trunk, where there is no PR, the closed
  issue *is* the completion record, so the work ended with no terminal evidence at all.
  Both hooks now name the trailer as the only closing mechanism.
- **Fixed:** the sticky scaffold nudge misstated the profile install map - "only app repos
  get `package.json` / `compose.yaml`". `compose.yaml` is core for **every** profile and
  `package.json` ships with any Node-stack profile (`app`, `service`, `library`, `cli`).
  The nudge re-fires on every write until a repo is bootstrapped, so it was the most-read
  wrong sentence in the hook set, and a `service` or `library` bootstrap driven off it
  skipped files it should have had.

## 3.24.0

- **Fixed:** the commit-approval clause survived a second time, in the file `/steer:tidy`
  actually executes. `templates/reference/HOUSEKEEPING.md` said "**Don't commit** until the
  user approves the result" - semantically identical to the `/steer:sync` clause fixed
  above, and live behavioral prose (`tidy/SKILL.md` sends the model to read that file).
  It escaped `check_standards.py`'s `_NO_COMMIT_RE` purely on orthography: the pattern has
  no contraction branch, so `Don't commit` cannot match at any path. The earlier fix
  addressed the one instance the gate's canned verdict named without sweeping the class;
  this one swept it (the remaining hits - rule 50's DoD item and `init`'s "don't commit to
  `main`" - both carry correct solo-trunk carve-outs). Approval belongs on each
  rename/move/delete, not on the commit that records them.
- **Fixed:** rule `05-roles` stated the PO delivery gate as an absolute ("a PO-built app is
  normal `feat/*` work that merges to `main` as v0 only after a dev approves the PR") while
  `/steer:build` **offers and recommends** solo trunk, which commits straight to `main` with
  no PR. Rules 30 and 45 both carry the carve-out; rule 05 - always-on session context -
  did not, so a model holding it would resist the path `build` is instructed to recommend.
  Rule 05 now names both modes and points at Commit autonomy.
- **Fixed:** a `/steer-<skill>` reference could point at a prompt file that is never
  generated. `gen_copilot_prompts.py` skips the `user-invocable: false` gateways (correct)
  but its `/steer:` -> `/steer-` rewrite ran blindly, so `prompts/steer-work.prompt.md`
  shipped `/steer-tracker-sync` in both its body and the `description` Copilot's picker
  displays - a VS Code slash-command that will never exist. The rewrite is now scoped to
  the names actually emitted, in **both** generators (`gen_copilot_prompts.py` and
  `gen_copilot_agents.py` - the agents one was latent, since the shipped reviewer happens
  to reference no gateway, and the `check_copilot_*` drift gates cannot catch a regression
  here because they compare the artifact against the generator's own output). A reference
  to a gateway keeps the colon form, which reads as the Claude-Code-side gateway it is, and
  a test now pins both halves.
- **Fixed:** the shipped PR template told the author "these are review aids, not CI gates"
  above a checklist whose changed-line-coverage item **can become** a blocking gate - once
  the repo wires coverage tooling, `ci` runs `diff-cover --fail-under` on touched lines and
  fails the PR; until a coverage provider is added (deliberately not pinned by the scaffold)
  the step fail-opens and that box is advisory like the rest. Both files install into the
  same consumer `.github/` from the same PR. The heading now names the one conditionally
  enforced item and keeps the (accurate) no-global-threshold / no-naming-gate statement.
- **Fixed:** `/steer:audit code`'s DX dimension reported a false finding on every compliant
  repo. `templates/reference/AUDIT-DIMENSIONS.md` told it to flag a `mise.toml` "missing the
  tasks a contributor needs (`setup`, `dev`, `test`, `lint`)" - but the scaffold's task is
  `dev:setup`, not `setup`, and per the Stack rule `test`/`lint` deliberately live in
  `package.json` with `mise` only delegating one-way. So a freshly scaffolded, fully
  rule-compliant repo tripped the dimension. Now names the scaffold's real entry points and
  says explicitly not to flag `test`/`lint`.
- **Fixed:** `/steer:sync` shipped the one sentence this repo's own gate hard-fails as a
  rule-45 contradiction. `skills/sync/SKILL.md` said "Nothing is committed until the dev
  approves" while `rules/45-commit-autonomy.md` says "Never pause work to ask 'should I
  commit / push / open the PR?'" - and `check_standards.py`'s `_NO_COMMIT_RE` matches that
  wording verbatim, with a canned verdict ("commit, push, and the PR are autonomous, only
  the merge waits for the dev"). It never fired because `check_authorization` applies the
  regex to exactly three paths (`init/SKILL.md`, `adopt/SKILL.md`,
  `adopt/PROCEDURE.md`). The skill also contradicted **itself** two screens earlier
  ("push the branch and open the PR yourself, announced"). Clause replaced with the
  autonomous-commit/merge-waits statement. **Not fixed here, deliberately:** widening the
  gate's file list to `skills/**/*.md` would have caught this - that is a gate-scope change
  and belongs in its own PR.
- **Fixed:** the `markitdown` ledger entry told consumers that after editing
  `.vscode/mcp.json`, "additive reconciliation keeps it current afterwards" - nothing does
  that. `sync/RECONCILE.md` says "Don't reconcile `.mcp.json` here", and neither
  `scan-capabilities.sh` nor `scaffold_reconcile.py` mentions `.vscode/` at all. Same
  false-refresh-path class as the header fixed above, surviving in the ledger - which is
  the surface a consumer actually follows during `/steer:sync`. The entry now says the
  file is theirs once installed, sits outside `copilot-surface-current`, and is amended
  only by a one-shot ledger entry like that one.
- **Fixed:** the shipped `ci.yml` header said "Before any app exists, the stack steps
  simply don't run" - the exact claim the scaffold README retracted earlier in this cycle.
  Node detection is `[ -f package.json ]` and `profiles/_node/package.json` is a Layer-1
  install, so on any profile that ships a root `package.json` the guard fails from the
  first commit (a Python-only product ships none, and is unaffected). Two files a consumer installs together contradicted each other; the header now
  states when the guard bites and that only a wholly undetected stack skips the phase.
- **Fixed:** the generated Copilot **agent** artifact shipped both invocation forms.
  `gen_copilot_agents.py` applied the `/steer:` -> `/steer-` rewrite to the body but not to
  `description` - the field Copilot's agent picker displays, in a file that carries no
  mapping preamble - so `steer-reviewer.agent.md` named `/steer:audit` in frontmatter and
  `/steer-audit` in its body. `gen_copilot_prompts.py` already rewrote its descriptions;
  the two generators now agree.
- **Fixed: the generated Copilot artifacts named the one refresh path that cannot
  refresh.** All 27 steer-managed artifacts - `copilot-instructions.md`, the 24
  `prompts/*.prompt.md`, `agents/steer-reviewer.agent.md` and
  `instructions/infra.instructions.md` - carried a
  generated header telling the reader to "re-run `/steer:init`'s Copilot step". That is
  the exact path the `copilot-surface-current` capability was added to replace, because
  `/steer:init` **stops on an already-initialized repo** and so can never refresh
  anything: a Copilot teammate who followed the header would conclude no refresh path
  existed, which is the silent-staleness failure the capability closes. The capability,
  `MANIFEST.md`, and the consumer-facing Copilot marketplace description were all
  corrected in this cycle - the artifacts a consumer actually *reads* were not, leaving
  the defect alive in the highest-visibility place. Headers now name **`/steer:sync`**
  for a managed repo and `mise run gen:copilot` for the plugin repo, so the maintainer-only
  task is no longer shipped as a consumer instruction. Fixed in the three generators
  (`gen_copilot_{instructions,prompts,agents}.py`) and regenerated - the artifacts are
  byte-gated by `check_copilot_*`, so they are never hand-edited. The
  `gen_copilot_instructions.py` comment that justified the old path as deliberate is
  replaced with the reason it is wrong. Every artifact names **`/steer:sync` from Claude
  Code** - the colon form, with the surface stated. The header ref is deliberately kept out
  of the generators' `/steer:` -> `/steer-` rewrite: the repair is a verbatim re-copy from
  `${CLAUDE_PLUGIN_ROOT}`, which VS Code does not have, so it points at an action taken on
  the other surface rather than a command its reader types.
  `docs/concepts/copilot-support.md` and the `steer-sync` prompt capsule both already said
  exactly this. (It is not the only un-rewritten colon ref: the prompt capsules' two
  generator boilerplate lines name the Claude-Code skill explicitly for the same reason,
  and the flat `copilot-instructions.md` is colon-form throughout by design, resolved by
  its own mapping preamble.) Cross-links to **sibling prompt files** do take the hyphen
  rewrite, since those resolve in VS Code.
- **Fixed:** `scaffold/vscode/mcp.json`'s generated header claimed a refresh path that
  nothing performs. `/steer:sync`'s `copilot-surface-current` capability covers only
  `.github/copilot-instructions.md`, `prompts/`, `agents/` and `instructions/` -
  `scan-capabilities.sh` never looks at `.vscode/`, and `sync/RECONCILE.md` exempts MCP
  config from reconciliation outright. The file is also the one Copilot artifact the
  consumer **owns**: `MANIFEST.md` tells them to "merge additively... remove servers the
  repo doesn't use", which its own "do not edit by hand" line forbade. The header now
  says what is true - a starting point you own, outside the `copilot-surface-current`
  capability so nothing re-copies it over your edits (a one-shot ledger migration may
  still amend it), regenerated with `mise run gen:copilot` in the plugin repo. The
  `MANIFEST.md` row and `docs/concepts/copilot-support.md` now say the same.
- **Added: `/steer:sync` now refreshes the generated Copilot surface.** New
  `copilot-surface-current` capability (15th) - `.github/copilot-instructions.md`,
  `prompts/`, `agents/`, `instructions/` - wired-when every file is **byte-identical**
  to its plugin source, repaired by verbatim re-copy. Closes a real hole: Copilot has
  no context-injecting SessionStart hook, so that static set *is* its whole standards
  surface, yet `MANIFEST.md` and the consumer-facing Copilot marketplace manifest both
  named "re-run `/steer:init`" as the refresh path while `init` **stops** on an
  already-initialized repo, and `/steer:sync` had zero Copilot references. The surface
  therefore froze at whatever plugin version bootstrapped the repo - a Copilot
  teammate silently worked against retired rules while their Claude Code colleagues
  were current. Byte-equality is the right test because these are generated artifacts;
  repo-specific Copilot guidance lives in a *separate* `*.instructions.md` the consumer
  owns, which the re-copy never touches. Copilot support stays **opt-in**: a repo with
  no `copilot-instructions.md` reports `n/a`, never `absent`, so sync never installs a
  surface nobody asked for. This also self-heals the drift found in
  `copilot-instructions.md` (an agent-executed end-of-session item still naming the
  pre-rename `docker:clean`) with no ledger entry - the artifact is regenerated from
  `rules/`, so a plugin-sourced re-copy is the transform.
- **Fixed:** `/steer:tracker-sync` withheld `gh api` on the rationale that it is "the
  delivery surface", but **GraphQL is the transport to reach for** on `field-get` /
  `field-set` / `link-blocked-by` / `bootstrap-fields` - four ops `OPERATIONS.md` places
  *inside* the gateway's own tracker-metadata boundary. The fallbacks those ops document
  are real but neither substitutes cleanly: the REST endpoints sit outside every granted
  prefix and so prompt, and the MCP github tools are granted but expose issue fields only
  where the org enabled them. So a documented **read**
  prompted on a direct invocation, contradicting the skill's "Reads never confirm."
  Granted `Bash(gh api graphql:*)` as a scoped carve-out; delivery-surface mutation
  (PR merge, branch protection, repo settings) stays withheld. **The grant is broader
  than the boundary and the limit is prose-enforced:** allowed-tools matches a
  command-string prefix, so it cannot distinguish a Projects field query from
  `mergePullRequest` or `createBranchProtectionRule`, which GraphQL can also express.
  Both `SKILL.md` and `OPERATIONS.md` now state that the gateway issues only the
  enumerated operations and that nothing checks this mechanically. Never widen to
  `Bash(gh api:*)` - a review obligation, not a gated one: `check_standards.py` bans that
  form only in the scaffold's `.claude/settings.json`, and nothing constrains *what* a
  skill's own `allowed-tools` may grant (the one per-skill assertion checks only that
  helper scripts the body invokes are covered), so widening the grant would pass every
  check.
- **Fixed:** `/steer:audit spec` made a `contract.md` `path:line` pointer the
  **mandatory** evidence for every verdict ("never assert a match from the tracker spec
  alone"), but `## Implementation pointers` is declared *optional*, "not a maintained
  index", and file-level at best - and **no skill ever writes a `path:line` there**, so
  the required evidence could never exist and every verdict was formally
  unevidenceable. Relaxed to the evidence that does exist: cite the `contract.md`
  **section** that captures the behavior (named or quoted); treat a pointer as
  corroboration when present, never a requirement; and where code-level confirmation is
  genuinely needed and no pointer exists, search the repo and cite what you find. The
  real guarantee - never assert a match from the tracker spec alone - is unchanged.

- **Fixed:** `/steer:status` detected in-flight work from "an **in-progress label**", a
  label that does not exist and that the taxonomy forbids: `LABELS.md` states lifecycle
  state is the `steer:state` marker "(never a label)" and "Do not encode status... as
  labels", and `bootstrap-labels` creates no lifecycle label - so the filter silently
  matched nothing and the report's "In progress" section under-counted with no error.
  `/steer:next` already did this correctly by reading the marker. Now reads `steer:state`
  (`in-progress` or `validate`) from the issue body, with the label trap called out. This
  also grounds the acceptance row corrected earlier in this cycle, whose trigger keys on
  the issue being in `validate` - a marker value the skill was nowhere instructed to read.
- **Fixed:** the `v3.24.0` infra ledger entry and its docs-site description both
  mis-stated **which repos carry the file**. Both said or implied the `infra` *profile*,
  but `MANIFEST.md` installs `infra/README.md` conditionally on **a nested `/infra` dir
  inside a monorepo** - and such a repo stays profile `app`, explicitly "distinct from the
  `infra` *profile*". A root-level infra repo keeps these conventions in its **own README**
  (rule `12-stack-infra`: "Detail in `/infra/README.md` (monorepo) or the repo README"),
  which the entry does not rewrite. So the most common carrier of the stale prose - an
  app-profile monorepo with `/infra` - would have read both surfaces and concluded the
  migration didn't apply to it, while an infra-profile reader would have looked for a file
  they don't have. All **four** surfaces now name the real carrier and say the root-level
  case needs a hand check: the ledger entry's body, its scannable **heading** (which the
  first pass left saying "infra profile", so the entry contradicted itself at the one line
  a consumer skims during `/steer:sync`), the docs-site description, and the release-PR
  re-key note above.
- **Fixed:** `docs/concepts/authorization-model.md` claimed "`gh api`/`gh:*` stay prompted
  by omission" as a plugin-wide property. `/steer:protect` carries `Bash(gh api repos/*)` -
  one of the plugin's two `gh api` grants, alongside `/steer:tracker-sync`'s
  `Bash(gh api graphql:*)` carve-out - so `gh api repos/...` reads are silent in a
  `protect` session, and the page's own enumeration of every skill with scoped frontmatter
  grants omitted `/steer:protect` entirely. The omission claim is now scoped to the
  scaffold allowlist, `protect`'s re-grant is named in both places, and the page carries
  the argument-order invariant that is the *actual* reason its writes still prompt -
  previously documented only inside the skill, with no docs surface at all.
- **Fixed:** the migration-coverage note undercounted the owed entries again - **four**,
  not three. The fourth is the scaffold root `mise.toml`'s prune instruction ("products
  without a database delete the `db:*` tasks **and `compose.yaml`**", replaced with a
  conditioned version): a procedural line a human executes, inside `templates/scaffold/`,
  so in scope on exactly the grounds the `infra/README.md` entry was written on. The note
  now also splits the four by *whether they need the convention call* - (1) and (2) do,
  because they live in `templates/github/`; (3) and (4) do not - instead of implying one
  decision gates all of them, and states why the two in-scope ones were still left for a
  human.
- **Fixed:** `/steer:status`'s acceptance row was split earlier in this cycle on a **"PR
  merged" precondition the skill cannot observe.** `status` grants only issue/search read
  verbs (no `gh pr` verb, no PR-read MCP tool), and its own sourcing rule says *not* to
  source from merged PRs because commit/PR detail is dev-facing noise for a client
  audience - so both halves of the split were undecidable in its domain. Collapsed back to
  one row keyed on what the report actually reads (the issue in `validate` / spec
  `Status: implemented`), which names the PO's decision and explicitly hands the merge
  precondition to `/steer:work`, the skill that *can* see it. Third correction to this one
  table in this cycle: the original defect was a command that couldn't perform the action,
  the second was a mis-categorization plus a missing precondition, and this is the
  precondition being unobservable - worth a human eye on the final shape.
- **Fixed:** `/steer:next`'s row for "PR merged but issue still `validate`" was the only
  row in a table headed "Category (safety level)" carrying no `(L#)` marker, and this
  cycle's golden fixture now asserts "level 3" for exactly that state - leaving the fixture
  with nothing in the table to be walked against. Added `(L3)`.
- **Fixed:** adding the sixth `### v3.24.0` ledger entry earlier in this cycle left three
  surfaces counting five. `docs/reference/repository-contract.md` said "**Five** further
  entries are accumulating" and described only five, so the sixth had no description
  anywhere on the docs site - a consumer reading that page to learn what `/steer:sync`
  will propose was told nothing about the `infra/README.md` rewrite or its
  never-touch-a-live-backend guard. Worse, this changelog's own release note said "FIVE"
  and instructed the release PR to "re-key **all five** if this release is not 3.24.0" -
  and that instruction is the *only* compensating control for the hard-coded headings, so
  the under-count would have orphaned the sixth entry at a version that never ships,
  permanently skipped by every consumer's stamp comparison. A third count in the same
  paragraph still said "all three", stale from an earlier round. All corrected to six.
- **Fixed:** the `v3.24.0` infra `use_lockfile` ledger entry added earlier in this cycle
  shipped a **self-satisfying precondition**. Its grep was `grep -n 'DynamoDB'
  infra/README.md`, but the replacement text the entry itself mandates ends "No
  **DynamoDB** lock table is needed" - so the precondition fires forever, "once applied,
  re-running is a no-op" was false, and `/steer:sync` would re-propose the same transform
  on every run. This is exactly what the ledger's own rule forbids ("its precondition must
  be a grep that fires only while a stale token is still present"). Now greps the two
  genuinely stale tokens (`S3 + DynamoDB`, `bucket and lock table`), both verified absent
  from the migrated text, with a note saying why the obvious grep is wrong.
- **Fixed:** `/steer:issues triage` told the reader to infer a missing kind as "feature /
  bug / **product-question** / **improvement**" and write it to the `steer:kind` marker.
  `issue_kind` is a **closed** enum (`epic` · `feature` · `bug` · `task` · `finding` ·
  `spec-question` · `spec-drift` · `audit-run`) containing neither: `product-question` is
  the Issue *Form*'s name for what the marker calls `spec-question`, and `improvement` is
  a Form with deliberately **no kind of its own** - its own template comment says an
  improvement "is classified at triage into Feature, Task, or Bug - it is not a permanent
  kind." Triage was being instructed to write two out-of-enum marker values, and `task`
  was missing from the list entirely. Now names only enum members and states the
  Improvement Form's classify-into-three rule.
- **Fixed:** `/steer:protect` asserts that writing repo settings is "**NOT**
  pre-authorized", but its read grant `Bash(gh api repos/*)` matches on the *endpoint
  path* and cannot express "reads only" - so `gh api repos/O/R/vulnerability-alerts -X
  PUT` prefix-matches it and would apply a privileged write with **no** prompt. Whether
  the gate the skill promises actually fires depended on argument order, which no prose
  stated. All three writes in the procedure already put `-X PUT`/`-X PATCH` first (so they
  correctly prompt); the invariant is now documented as load-bearing, with the reason, so
  a later reorder can't silently disarm the gate.
- **Fixed:** three golden fixtures cited the wrong precedence level for the category they
  pin. `adopt-awaiting-po-approval.md` and `adopt-pr-awaiting-review.md` called publishing
  findings "level 5" - level 5 is the *release-timing* band; publishing is `Recommended`,
  i.e. optional follow-up at level 6. `spec-blocking-question.md` called intent approval
  "the approval transition (level 4)" - it is `Human decision required`, level 3.
  `adopt-awaiting-po-approval.md` additionally pinned the expected command as "none - no
  plugin command performs it", contradicting both the `adopt` table row it exists to pin
  (which names `/steer:spec approve`) and `NEXT-ACTIONS.md`'s explicit carve-out that an
  **in-session** PO approval *is* promptable and does carry a command. Third round running
  that this fixture class has drifted from the skill tables it pins; nothing gates fixture
  content against those tables, which is why it keeps recurring.
- **Fixed:** the two golden fixtures pinning "PR merged but issue still `validate`" -
  `next-actions-fixtures/work-pr-merged-tracker-stale.md` and
  `next-fixtures/merged-stale-vs-new-work.md` - still expected **`Blocking now`** and the
  action "*Reconcile* the stale tracker state for #123 to `done`", the exact text this
  cycle replaced in `/steer:work` and `/steer:next` when that transition was corrected to
  propose-only. Their READMEs instruct a reviewer to walk a skill's table against each
  `Given` and confirm the outcome matches, so the shipped fixtures were vetting the
  corrected skills as **wrong** - and a reviewer trusting them would have an agent
  *perform* a `validate -> done` transition `ISSUE-WORKFLOW.md` reserves for the PO. Both
  now expect `Human decision required` with a propose-only action, and both name
  performing the transition as a `Must not`. (The prior round's claim that `/steer:status`
  was "the last surviving outlier" was wrong: these two were.)
- **Fixed:** `fixtures/managed-block/README.md` asserted its transform fixtures "**all**
  model the **same** operation" - the canonical whole-block rewrite to `## Outcome` /
  `Updated by agent.` - which is true of only **two** of the five pairs on disk.
  `epic-link-child-feature` appends a child ref *inside* the block and keeps the existing
  `## Outcome`; `human-form-normalization` appends the block *below* a preserved human
  body; `schema-migration` rewrites frontmatter markers *outside* it. Applying the
  documented operation to those three cannot reproduce their `.expected.md`, so a reviewer
  following the README reads three conformance fixtures as broken. The index table also
  carried four rows for five pairs - `epic-link-child-feature` was listed nowhere and
  referenced by no file in the repo. Each row now names the operation it models, and the
  missing pair is listed.
- **Fixed:** `/steer:status`'s next-actions block had two further defects, both exposed by
  this cycle's correction to its acceptance row. (1) Open `owner: product` **blocking**
  questions were categorized `Recommended`, which `NEXT-ACTIONS.md` reserves for work that
  is "neither blocking nor release-mandatory"; every peer surface (`/steer:next`,
  `/steer:questions`, `/steer:issues`) calls that state `Blocking now`. The
  mis-categorization was inert while both rows sat at the same level - raising the
  acceptance row to `Human decision required` made it load-bearing, so a client report
  with unanswered blocking product questions would have headlined "the PO confirms
  acceptance" instead of "hand the client the questionnaire". Now `Blocking now`. (2) The
  acceptance row inherited `/steer:work`'s remedy without its **"PR merged"**
  precondition, while its own trigger (`implemented`, i.e. issue `validate`) also covers
  the PR-still-open half that `work` and `next` route to "a reviewer reviews". Split into
  two rows on that precondition.
- **Fixed:** `/steer:status`'s next-actions row for a feature `implemented` but not
  `validated`/`live` named **`/steer:spec validate <id>`** as the command that "confirms
  acceptance". `validate` is a read-only, GitHub-independent lint over the open-question
  contract (`spec/MODES.md`) - it advances no state, and no `/steer:spec` mode writes
  `implemented -> validated`; `ENUMS.md` derives those from the issue's `steer:state` and
  `ISSUE-WORKFLOW.md` marks `validate -> done` propose-only, PO-owned. So the row forced a
  command that cannot perform the action it was named for - exactly what
  `NEXT-ACTIONS.md`'s "Never force a command" clause forbids, in a block `/steer:status`
  itself declares it emits *per* that contract. Recategorized to **Human decision
  required** with the PO named as the actor and `/steer:work resume #N` offered as the
  genuine follow-up, matching the identical correction already made to `/steer:next`'s row
  earlier in this cycle. `/steer:status` was the last surviving outlier.
- **Fixed:** the PO hand-off was documented as *always* ending in a PR on two surfaces -
  `docs/getting-started/team-onboarding.md` ("opens a PR for a developer to review", "your
  build ends at a **PR for dev review** by design") and the launch checklist's PO dry-run
  item ("idea -> preview -> PR for dev review"). `/steer:build` **offers and recommends solo
  trunk** when the PO is the sole contributor (no `feat/*` branch, no v0 PR; hand-off is
  graduation via `/steer:protect`), and `docs/workflows/build.md` already carried the dual
  account - so a solo-PO dry run walked the checklist to an outcome the checklist called
  wrong. Both surfaces now state both shapes. Also corrected the root `README.md`, the last
  place still annotating `/steer:doctor` as "*usually via setup*" - rule `00-router`, the
  `setup` skill, and `docs/reference/skills.md` all say the opposite (reached from
  init/build; `setup` only *surfaces* the gap).
- **Fixed:** `spec/PRODUCTIONIZATION.md`'s `## Open questions` seed was restructured from a
  bracketed bullet to a `### Q-NNN` field block earlier in this cycle with **no ledger
  entry**, and reconciliation *provably* cannot carry it: the diff helper extracts anchors
  with `grep -hE '^(#{2,3} |- \[)'` and then drops every `steer:placeholder` line, so the
  new `### Q-001` anchor is stripped from the bundled side, the new prose is not an anchor,
  and the old bullet already exists on the consumer's side - the comparison output is
  empty. Every already-materialized `PRODUCTIONIZATION.md` therefore keeps a seed
  modelling the one shape neither the SessionStart hook nor `/steer:questions` counts,
  which is the exact defect the restructure was for. Added as a fifth `### v3.24.0` entry.
- **Fixed:** the CI "no test contract -> fail" guard was **self-satisfying**. It grepped
  every `package.json` for a `"test"` script, and the scaffold's own root `package.json`
  ships `"test": "pnpm --recursive --if-present run test"` - a fan-out, not a contract. So
  a freshly bootstrapped Node repo passed the guard with zero real tests and
  `pnpm run test --if-present` no-opped to green - in a solo-trunk repo, where rule
  `50-definition-of-done` leans on CI as the **only** automated backstop (it names the
  changed-line coverage gate and the spec-drift warning; this guard sits alongside them in
  the same `ci` run). The guard now requires at least
  one `test` script that is not a pass-through fan-out. **Consumer-visible:** because the
  Node phase activates as soon as a root `package.json` exists, a freshly bootstrapped repo
  now has a red `ci` until some package defines a real `test` script. That is the guard
  working as documented; the scaffold README said the opposite ("before any app exists,
  only the hygiene phase runs") and has been corrected.
- **Fixed:** the always-on infra rule mandates S3 remote state with the native
  `use_lockfile` lock, while `infra/README.md` - installed on a nested `/infra` dir inside
  a monorepo, which is **distinct from** the `infra` profile - told the reader to bootstrap
  an S3 **+ DynamoDB** lock table. Corrected in both places it appeared.
- **Fixed:** `/steer:next`'s next-actions table still categorized "PR merged but issue
  still `validate`" as *Blocking now* with a bare reconcile, after `/steer:work`'s
  identical row was corrected to propose-only - and `/steer:next` is the surface that
  *arbitrates* across workflows, so the two shipped opposite categories for one state.
- **Fixed:** the `spec/sources/` member exclusion reached `adopt/PROCEDURE.md`, `init` and
  `MANIFEST.md` but not `adopt/SKILL.md` - whose topology section is read *before* the
  phase map and whose "everything else in the phase map is unchanged" clause turned the
  omission into an affirmative licence - nor `/steer:sync`'s "absent by design" list.
- **Fixed:** the scaffold `mise.toml` told any "product without a database" to delete
  `compose.yaml`, two ways wrong: the licensing condition is *no local backing services*
  (an app running Redis but no DB was being told to delete it), there was no profile gate,
  and it contradicted its own file seven lines later. It now states the condition, the
  profiles, and the `docker:*`-prune coupling.
- **Fixed:** `ISSUE-WORKFLOW.md` told the reader to promote a spec question to a
  `source:spec-question`-labelled issue. `spec-question` is a `steer:kind`, `spec` is the
  source, and kind is never a label - so GitHub silently dropped it. Same class as the
  `source:po` fix earlier in this cycle.
- **Fixed:** the round-4 grant letting a `library`/`cli` delete `scripts/worktree-env.sh`
  was **unreachable for exactly those profiles**: `worktree-port-isolation` falls to `n/a`
  only when the stack is `none`, which a Node/Python package never is, so the scanner
  reports `absent` and `/steer:sync` re-creates the file every run, forever. Scoped that
  half of the permission back to `infra` (whose stack *can* be `none`) and said why, in
  the manifest and on the docs site. The `compose.yaml` half stands for all three.
- **Fixed:** `AUTHORING.md` - the surface an author consults when scoping a gateway -
  understated **both** gateways' caller sets, and `docs/concepts/authorization-model.md`'s
  helper-grant list omitted three real grants (`template-reconcile.sh` in
  `/steer:spec-scaffold`, `scan-capabilities.sh` + `scan-invocations.sh` in `/steer:sync`)
  while reading as exhaustive.
- **Migration coverage - one entry written, four still owed and deliberately NOT written
  here.** The one written is the scaffold `infra/README.md`'s **S3 + DynamoDB -> native
  `use_lockfile`**
  prose rewrite: it is a *procedural* replacement in `templates/scaffold/infra/README.md`,
  squarely inside the ledger's own stated scope ("a documented command in a profile
  `README.md`"), so it needed no convention call and is now a `### v3.24.0` entry - with a
  guard that keeps the transform to the prose and hands any *live* backend migration off
  a DynamoDB lock table to the dev as separate, reviewed infrastructure work. The four
  still owed are non-additive changes to *materialized* files that this cycle shipped
  greenfield-only: (1) `ci.yml`'s `branches: [main]` -> `[main, prod]`, (2) `ci.yml`'s
  test-contract guard rewrite, (3) the infra profile's three `docker:*` task tables, and
  (4) the scaffold root `mise.toml`'s prune instruction - "products without a database
  delete the `db:*` tasks **and `compose.yaml`**" replaced with a conditioned version.
  **(1) and (2) need a convention call the release PR should make, not this branch:** the
  ledger's scope sentence covers `templates/spec/` and `templates/scaffold/` -
  **`templates/github/` is neither**, yet every file in it is materialized in a consumer
  repo, which is precisely how `ci.yml` slipped through twice. Decide whether the
  mandate's scope becomes "any materialized template", then write both. **(3) and (4) do
  *not* need that call** - both are inside `templates/scaffold/`, and (4) is a procedural
  instruction a human executes, so by the same grounds the `infra/README.md` entry was
  written on it is already in scope; (3)'s open question is narrower (does a TOML
  task-table addition need an entry at all, given nothing deterministic carries one).
  Both were left for a human because this branch's threshold was blockers + high and each
  new ledger entry this loop wrote produced follow-on defects in the next round. Until all
  four land, an already-adopted repo keeps the `main`-only CI trigger while
  `/steer:protect` requires `ci` on `prod` - the "blocked forever" state, still live for
  existing repos - keeps the self-satisfying test contract, so its `ci` can stay green
  having run no tests, and keeps a licence to delete `compose.yaml` while rules
  `24-worktrees` / `99-end-of-session` still mandate `mise run docker:clean`. Note that the
  "**Consumer-visible:**" note on the test-contract bullet above describes only the
  greenfield effect; unlike its two sibling bullets it carries no "greenfield only"
  caveat, and adopted repos do not receive the guard at all.
- **Fixed:** the spine-resolution ladder in `spec/PRODUCT.md` was rewritten earlier in
  this cycle with **no ledger entry**, and nothing could carry it:
  `template-reconcile.sh` anchors on headings and checklist items, so a rewritten
  numbered item under an unchanged `## Resolving the spine` heading offers no anchor at
  all. Every already-materialized member therefore kept the directory-only test - and
  from a linked worktree the recommended relative `..` resolves to a real but **empty**
  directory, so the test passed, the spine read as present, and every skill resolving
  it saw an empty tree and reported the product's specs as absent. Added as a
  fourth `### v3.24.0` in-file token rewrite.
- **Fixed:** `/steer:init` still installed `spec/sources/README.md` into a polyrepo
  member, which rule `22-housekeeping` forbids - the round that fixed this for
  `/steer:adopt` swept only one of the two bootstrap doors, and `MANIFEST.md`'s member
  "minus" list did not subtract it either. All three surfaces now agree.
- **Fixed:** `SPEC-FRAMEWORK.md` - the reference that *defines* the additive-vs-non-
  additive split, and so the place an author decides whether an entry is owed - still
  stated the superseded "rename, move, or deletion" mandate. It now names all the
  non-additive classes and carries the same "can additive reconciliation carry it?"
  test as the ledger. `CAPABILITIES.md`'s three-axis ownership row had the same stale
  parenthetical, and `/steer:sync`'s **Guardrails** authorized only three classes -
  which mattered more than it looks: Guardrails are front-loaded to survive
  compaction, so under compaction the surviving instruction forbade the re-take the
  skill's own step 4 must perform.
- **Fixed:** the promoted-question ledger entry pointed the applier at a
  `## Traceability` section of `spec/tracker.md` that does not exist (the text lives
  under `## Conventions (summary)`) - the same "named region absent from the file"
  defect that made the `COMPOSE_PROJECT_NAME` entry a no-op. The ledger mandate also
  now states explicitly that a comment or prose line **only describing** behaviour is
  below the bar, closing an ambiguity that would otherwise be re-litigated every
  audit.
- **Fixed:** the `ws:` entry's README step named only the quickstart, leaving two of
  the three `mise run dev` occurrences stale in a migrated workspace repo, and no step
  carried the `ws:dev` task **description** - whose old text claimed it boots "every
  member's dev server", one of the seven surfaces that overclaim was corrected on.
- **Fixed:** `MANIFEST.md` disclosure gaps around the compose/worktree pair: the
  `scripts/worktree-env.sh` row still called it "core for every profile" while three
  shipped surfaces grant an `infra` repo permission to delete it, and the new
  `library`/`cli` prune coupling presupposed a `compose.yaml` deletion that both the
  compose row and the Layer-0 heading restricted to `infra`.
- **Fixed:** the `ISSUE-WORKFLOW.md` Status<->state crosswalk - which declares itself
  the single authority and is what spec `Status:` is *derived* from - said `validate`
  means "PR merged" while the transition table in the same file reaches `validate` on
  PR **opened**. Every feature with an open PR was therefore deriving the wrong
  `Status:`. Relatedly, `/steer:work`'s next-actions table made "reconcile to `done`"
  a *blocking* agent action off a merged PR alone, contradicting both the propose-only
  `validate -> done` transition and the same file 80 lines earlier.
- **Fixed:** `NEXT-ACTIONS.md` forbade a `Suggested command` for "a PO approving an
  intent" while its own category table 170 lines earlier declares that gate promptable
  and "a real command" - `/steer:spec approve` exists. Only an out-of-session approval
  is command-less.
- **Fixed:** `/steer:audit`, `/steer:help` and `/steer:roadmap` descriptions asserted
  "Renders an Artifact ..." as an accomplished capability while all three bodies make it
  an explicit **offer** that is never auto-published - and the description is the
  routing surface. Now "Optionally renders".
- **Fixed:** both internal gateways' declared caller sets understated their blast
  radius: `/steer:spec-scaffold` omitted `/steer:intake` (which routes to it directly,
  before `/steer:spec`), and `/steer:tracker-sync` omitted `/steer:init` and
  `/steer:adopt`, which invoke `bootstrap-fields` by name - both **write**-path
  callers. Corrected on all three surfaces each.
- **Fixed:** `/steer:doctor`'s manual floor omitted `git`, so the floor did not
  actually support the claim made for it - installing git is a `sudo`/host command the
  skill presents rather than runs. Also corrected "the steer marketplace" (the plugin
  is `steer`; the marketplace is `e22-plugins`) and `/steer:build`'s matching
  hand-over sentence.
- **Fixed:** the scaffold's `.gitignore` ignored `.vscode/mcp.json` - the very file the
  install map ships so **Copilot/VS Code teammates get the plugin's MCP servers**
  (Copilot does not read the Claude-only `.mcp.json`). It was installed and then made
  uncommittable, so no teammate ever received it, and the markitdown migration greps a
  consumer's committed copy that could not exist. Now un-ignored alongside
  `extensions.json` and `settings.json`.
- **Fixed:** `MANIFEST.md` told a `library`/`cli` repo to prune `docker:*`/`db:*` while
  `compose.yaml` stays core for every profile - so a repo that pruned but kept the
  compose file lost the `mise run docker:clean` that rules `24-worktrees` and
  `99-end-of-session` mandate. The prune is now coupled to deleting `compose.yaml`,
  the same coupling the `infra` profile already states.
- **Fixed:** `/steer:issues capture` applied a `source:po` label that the canonical
  taxonomy does not define, `bootstrap-labels` never creates, and `issue_source` has no
  value for - GitHub silently drops an unknown label, so agent-captured issues landed
  unsourced. It now applies `source:human`, matching the same file's own `triage` step
  and every shipped Issue Form.
- **Fixed:** `/steer:adopt` gave a polyrepo member a `spec/sources/` home that rule
  `22-housekeeping` forbids creating locally (it is the workspace's, like
  `spec/reference/`) - the skip list named only three artifacts.
- **Fixed:** the `COMPOSE_PROJECT_NAME` ledger entry added earlier in this cycle was a
  **silent no-op on every repo it targeted**. Its region ran from the `# ---  Compose
  project name` banner to the export, but the new naming logic branches on
  `_wt_linked` - a variable *this same change introduced*, sitting **above** that
  region, which the entry then forbade touching. Applying it left `_wt_linked` unset,
  so the linked-worktree branch could never fire and the repo kept the colliding bare
  basename; worse, the precondition (`_wt_owner`, which *is* inside the region) then
  reported the migration as applied, so it never re-fired. The banner it named as the
  start anchor also does not exist in the file being transformed - it arrived with the
  same change. The region now spans the whole worktree-identity plumbing block, bounded
  by two lines byte-identical in both versions (the `_wt_root=$(git rev-parse
  --show-toplevel ...)` assignment and the `export COMPOSE_PROJECT_NAME=` line), and
  carries the `_wt_linked` derivation and the port-offset block with it.
- **Fixed:** the ledger's **normative mandate** still required an entry only for "a
  rename/move/deletion", naming neither in-file token rewrites nor the re-take classes -
  while its scope sentence listed all five. That gap is the mechanism behind two real
  coverage misses this cycle. The mandate now covers any non-additive transform and
  states the actual test: **not "did a file move" but "can additive reconciliation
  carry it?"** - reconciliation splices in what is missing and never rewrites, so
  replacing an existing line in a materialized file needs an entry just as much as
  moving the file does, and a procedural instruction a skill or human then follows is
  squarely in scope.
- **Fixed:** the promoted-question rule reversal never got a ledger entry, so an
  already-adopted repo kept `spec/tracker.md` telling it to **replace the question with
  the ref** - the opposite of the current mechanism, and a guaranteed
  `/steer:spec validate` failure, since validate fails a promoted question with no
  `tracker:` ref back. `spec/tracker.md` is materialized at bootstrap and is the file
  `/steer:tracker-sync` reads first every run, and reconciliation is additive-only, so
  nothing could have replaced the sentence. Added as an in-file token rewrite, with a
  step for the repo that already deleted blocks under the old rule (report the orphaned
  `steer:question-id` issues; never invent the blocks back).
- **Fixed:** the `ws:` rename entry rewrote the far less consequential `mise.toml`
  `[env]` comment but not the workspace **README's quickstart command**, so a migrated
  workspace repo documented `mise run dev` - a task its `mise.toml` no longer defines.
  The entry now also covers `README.md`, `compose.yaml` and `.worktreeinclude` (same
  pairs, same profile gate), and skips any a consumer has visibly reworded.
- **Fixed:** the `steer-reviewer` caller-list fix reached the agent body but not two
  further surfaces: `MANIFEST.md`'s agent row named two callers, and the **generator's
  own hardcoded preamble** named one - so the generated Copilot agent contradicted
  itself nine lines apart. Both now name the delegating set, and the preamble no longer
  hardcodes a single prompt.
- **Fixed:** the `COMPOSE_PROJECT_NAME` change earlier in this cycle
  (`<worktree>` -> `<repo>-<worktree>` for a linked worktree) shipped with **no ledger
  entry**, so it could never reach an already-scaffolded repo: additive
  reconciliation never rewrites an existing assignment, and
  `worktree-port-isolation` is `Verbatim: no` with a *create*-only repair - meaning
  the cross-repo `docker:clean` bug it fixes stayed live everywhere the fix was most
  needed, and its destructive precondition ("tear the stack down first, or the old
  containers and volumes are orphaned") reached nobody. `MIGRATIONS.md` now carries
  the entry, as a **whole-section** re-take rather than a whole-*file* one: the
  host-port baseline below the region is explicitly the product's to adapt, so
  replacing the file would have discarded real customization. Step 1 of the action is
  the tear-down. **The region this bullet first described was wrong and was rebounded
  later in this same cycle** - read the shipped ledger, not this bullet, for the
  current boundaries.
- **Fixed:** `/steer:protect`'s `apply` step emitted
  `"required_status_checks":{"strict":true,...}` while `policy/branch-protection.yml` -
  the file the skill exists to diff and apply - declares `strict: false` for both
  the default branch and the `prod` entry. Since `apply` then re-runs the verify
  diff, every application ended by reporting `strict` as drifted on the branch it had
  just "fixed". The example body now matches the policy, and the step says plainly
  that every **policy** value comes from the policy file rather than from the
  illustration, the way the `ci` context name is already resolved from the workflow
  (`restrictions: null` is the one exception - the API requires the field and the
  policy does not carry it). The policy's
  own prose was the other half: two comments claimed the branch must be "up to date
  before merge", which is exactly what `strict: false` disables - corrected in both
  the plugin copy and the byte-identical scaffold copy.
- **Fixed:** the fourth migration action class added earlier in this cycle covered a
  whole-*file* re-take, but the same entry's step 5 replaces a whole commented
  **section** of `mise.toml` - so the procedure still had no authorized shape for a
  step it must run. The class is now **whole-file or whole-section re-take** in both
  `MIGRATIONS.md` and `/steer:sync`, and a section re-take must state its region
  boundaries so the replacement is bounded and re-runnable. The ledger's own scope
  sentence and its copy-me new-entry template now name the class too, so an author
  writing the next entry can find it.
- **Fixed:** `steer-reviewer`'s body told the spawned reviewer it was invoked by
  three callers while its own `description` - and every mirror repaired earlier in
  this cycle - names four. The `/steer:loop` caller was missing from the one surface
  the agent actually reads at runtime, and it is the caller whose fan-out is
  *unconditional*, so it is the one a reviewer cannot infer.
- **Fixed:** the shipped CI workflow never triggered on a PR targeting `prod`, while
  `policy/branch-protection.yml` makes `ci` a **required status check** on that
  branch - so the promotion PR that rule 52 calls *the* production gate blocked
  forever on a check that could never report. `ci.yml`'s `pull_request.branches` now
  includes `prod`. `/steer:protect`'s existing guard only covered the
  absent-*workflow* case ("must match the check-run GitHub actually reports"), not a
  present workflow whose triggers exclude the branch. Fixed by making the workflow
  match the declared policy, not by dropping the requirement: rule 52 names the
  `prod` approval as the production gate, and the policy additionally requires `ci`
  there - so removing the required check to unblock the PR would have quietly
  narrowed the gate instead of repairing it. **Greenfield only:** changing
  `branches: [main]` to `[main, prod]` is a value *replacement*, which additive
  reconciliation cannot express, and `drift-gate`'s wired-when only checks that
  `ci.yml` invokes the pin scanner - so an already-adopted repo keeps the `main`-only
  trigger and still hits the deadlock. A ledger entry is owed but not yet written:
  see the "migration coverage" note below.
- **Fixed:** the **infra** profile's root `mise.toml` replaces the core one but
  defined no `docker:up` / `docker:down` / `docker:clean`, while still shipping the
  core `compose.yaml` and sourcing `scripts/worktree-env.sh` - so rules `24-worktrees`
  and `99-end-of-session`, which inject in any code project and mandate
  `mise run docker:clean` before removing a worktree, named a task an infra repo did
  not have. (Rule 24 carves out only the **workspace** profile's `ws:` prefix.) The
  three tasks are now defined in the infra profile too, identical to the core
  definitions. This is the same rule-vs-scaffold mismatch already closed for the
  workspace profile; the infra profile was not swept at the time. **Greenfield only for
  now:** an earlier draft of this entry claimed reconciliation would splice the tables
  into an already-adopted infra repo - that is wrong. The diff helper anchors on `##`
  headings and `- [` checklist items, and the structured merger handles only
  `.gitignore`-shaped and JSON files, so **nothing deterministic carries a TOML task
  table**. `/steer:sync`'s step-5 file list does name `mise.toml` tasks, so a model may
  splice them by judgment, but that is unbacked by an anchor or a forcing command.
  Whether this needs a ledger entry is an open call for the release PR - see the
  "migration coverage" note below.
- **Fixed:** `MIGRATIONS.md` and `/steer:sync` authorized exactly three migration
  action shapes - `git mv`, `git rm`, and an in-file token rewrite enumerating
  old->new pairs - but the `ws:` entry's `scripts/ws.sh` step is none of them: it
  re-takes a whole file whose content moved past any enumerable pair set. Both files
  now name a fourth class, **whole-file re-take** - *later widened in this same cycle to
  "whole-file **or whole-section** re-take"; read the shipped ledger, not this bullet* -
  in the same vocabulary: the
  current template replaces the file wholesale, still read-then-propose (show the
  diff, never a blind overwrite), carrying the consumer's own edits forward, and
  reserved for files additive reconciliation cannot reach and that are not
  `verbatim` capability files. Without the named class the step was unauthorized by
  the very procedure that has to apply it.
- **Fixed:** the qualification added to `MANIFEST.md`'s Layer-0 heading was itself
  incomplete - it named two Layer-2 substitutions when there are **three**: the
  `workspace` profile also **replaces the core `README.md`**, disclosed only 145 lines
  later in its own row, with the Layer-0 row silent (unlike the `mise.toml` and
  `compose.yaml` rows, which do carry the override note). So the heading's own "read
  the row" escape clause did not rescue that case. It also read as a cross-product
  attributing a `compose.yaml` substitution to `infra`, which only *deletes* it.
- **Fixed:** the `ws:` migration entry's `monorepo_root` step scoped its move to the
  commented **block** when the defect spans the whole commented **section**. Baseline
  repos carry ~15 lines of explanatory prose directly above that block which say to
  "UNCOMMENT both blocks" and to set `[monorepo].lockfile` "EXPLICITLY ... `false`" -
  both reversed by the current template, which leaves the key unset because the pinned
  mise release rejects it outright. Moving the block alone left that prose sitting
  below `[settings]`, re-introducing the exact advice the step drops one line earlier,
  and additive reconciliation can never rewrite a comment. The step now replaces the
  whole section. Its stated failure mode was also wrong in the safe direction: a
  moved-but-unreshaped block declares `[settings]` **twice**, so mise fails to parse
  the config at all rather than silently ignoring an unknown field - corrected, along
  with a branch for a repo that already enabled monorepo mode by hand.
- **Fixed:** `/steer:standards`' corrected description created a fresh contradiction
  in the other direction. "All `rules/*.md`, including the scope-gated ones a session
  may not carry" only has content on Claude Code - the one surface whose `when_to_use`
  and body both say the hook injects automatically and *you don't need this skill*.
  The withheld rules are withheld deliberately (`inject-standards.sh`: dead weight
  where they can't apply), so the description is the side that was wrong; it now leads
  with the surface the skill is actually for and states the all-rules read as fact.
- **Fixed:** the retired `/steer:doctor` over-claim survived in `INVOCATION.md`, the
  one **shipped** surface among its mirrors - "with a yes, installs what's missing"
  after naming git/mise/Docker, when the skill installs only mise and the runtimes it
  manages (git is a sudo command handed over, Docker a GUI app). That file is read via
  `RECONCILE.md`'s invocation-hygiene step, so the claim was reaching consumer repos.
  The same string also stood in the README's public inventory, `docs/reference/skills.md`,
  and `docs/concepts/authorization-model.md`, which additionally cited
  `xcode-select --install` - the *git* handover - as an example of what doctor installs.
- **Fixed:** `steer-reviewer`'s fourth caller reached the agent but not its mirrors:
  `docs/reference/agents.md` (twice), `docs/workflows/index.md`'s loop step list,
  `docs/concepts/copilot-support.md`, `CLAUDE.md`'s layout comment, and the shipped
  `templates/reference/CONTEXT-HYGIENE.md` - whose subagent list is explicitly "(all
  reviewer delegations)" yet named only the two `--reviewed` paths - all still named
  two or three callers, omitting the `/steer:loop` workflow rule 53 **mandates** routes
  through it.
- **Fixed:** the `ws:` migration entry listed its steps with a dependency **after**
  its dependent - the `run[0]` swap points a task at `ws.sh preflight`, a subcommand
  a 3.23.0 `ws.sh` does not have until the re-take step runs. Harmless in practice
  (a migration lands as one atomic PR, so the intermediate state is never exercised)
  but wrong to read; the re-take now comes first. Also, `MANIFEST.md` opened Layer 0
  with the flat claim "Core is profile-agnostic: every profile installs all of it",
  which its own table contradicts three rows later - the `infra/*` rows are
  `Conditional:`, and `infra`/`workspace` substitute their own `mise.toml` /
  `compose.yaml`.
- **Fixed:** the `ws:` migration entry's `monorepo_root` step said to move the
  commented block "contents unchanged", which would have **reproduced the very bug the
  step exists to fix**. The pre-change block is headed by its own commented
  `# [settings]` line, so moving it intact above the real `[settings]` still leaves
  `# monorepo_root` nested under a commented `[settings]` - and the file's own
  instruction is "uncomment in place", so the dev ends up with
  `settings.monorepo_root`, which mise rejects as an unknown field, leaving monorepo
  mode permanently off. It also dragged along `# lockfile = false`, which current
  guidance says to leave unset because the pinned mise release rejects the key. The
  step now spells out exactly which lines to re-insert and which two to drop.
  Relatedly, the entry claimed `ws:dev`'s `depends` was "the one" intra-file reference
  to a renamed task; there are **three**, and the two commented ones matter - the
  copy-paste `depends` template the dev extends when enabling monorepo mode, and an
  `[env]` reference to `mise run dev` - while the accompanying "change nothing else
  inside any task body" actively forbade fixing the first. Additive reconciliation
  cannot rewrite an existing comment, so the migration was the only thing that could.
- **Fixed:** the `ws:` migration entry's `run` step was wrong in **both** directions
  before this, because the ledger is **release**-relative and the two earlier attempts
  reasoned **commit**-relative. A repo scaffolded at 3.23.0 has a two-element
  `docker:up` `run` whose `run[0]` is an inline `docker compose config ... || { printf
  ... }` guard - and that guard's own message names the **unprefixed** `docker:*` / `dev`
  tasks, so it is exactly the stale vocabulary this rename exists to remove.
  `sh scripts/ws.sh preflight` did not predate the rename for that consumer; it
  arrived inside this same unreleased cycle. So the first attempt ("repoint the
  `run`") would have replaced the whole array and dropped the
  `docker compose up -d --wait` that starts the stack, while the second ("leave every
  `run` alone") left the stale guard in place and made step 5's stated reason -
  re-take `ws.sh` *for the `preflight` subcommand `ws:docker:up` calls* - unmet by
  step 3. Neither additive reconciliation nor anything else could recover it: the
  migration is the only mechanism allowed to replace an existing string. The entry now
  enumerates `run[0]` as the one old->new pair and says explicitly to leave `run[1]`
  alone.
- **Fixed:** three skill `description`s that understated or misstated their own
  behavior - the always-on routing surface - landed as a **length-neutral set** (+1
  char across the three), so the ratchet did not move to accommodate them. The listing
  stood at **11,882 of the then-current 11,900** - the other +16 is the
  `@github-handle` trigger restored to `init` (below), not these three. (That margin
  is what later prompted the re-arm to 12,400 recorded below.) `questions` claimed
  only "folding decisions back into the spec" while its step 1 **unconditionally
  deletes** a legacy `spec/SPEC-QUESTIONS.md` before answering anything and step 6
  **opens a GitHub issue**; `standards` said that in Claude Code it "only repeats" the
  injected rules, false wherever injection is `inject-when`-scope-filtered - 22 of the
  35 rules are gated, and the skill reads all 35, so on a knowledge-work folder it
  loads 22 the session never had; `doctor` advertised installing **git and Docker**,
  which its own manual floor says it cannot (git is a sudo command handed over, Docker
  a GUI app), against a frontmatter that grants no install verb for either.
- **Fixed:** `/steer:tidy`'s known-dirs list omitted `policy/` - six of the seven
  rule `22-housekeeping` names. `policy/` is Layer-0 core scaffold present at the root
  of every managed repo (it holds the version pins and the branch-protection data
  `/steer:protect` reads), so a sweep driven from the skill summary alone could
  classify it as a stray and move it. Same omission class as the missing `scripts/`
  entry a previous rules-ceiling raise was spent fixing.
- **Fixed:** the `steer-reviewer` agent enumerated its callers exhaustively and left
  out the one rule 53 **mandates** - the `/steer:loop` scheduled workflow, whose
  split-ideation-from-verification step routes the check through exactly this agent.
  Symmetrically, `/steer:loop`'s description advertised drafting "in **reviewed**
  worktrees" while its body's own summary of the loop never mentioned a review step
  at all, leaving the mandated gate visible only in the workflow template's prompt.
- **Fixed:** the README inventory under-described eight skills' shipped surface,
  worst of all omitting **`/steer:work --hotfix`** entirely - the one
  incident-response path steer advertises, with its own always-on rule and its own
  `/steer:help` journey group, invisible in the public inventory. Also added
  `spec clarify`, `questions bundle`, `intake clarify`/`status`, `sync --check`,
  `roadmap`'s no-arg preview + `sync`, `adr accept <n>` (the only Proposed->Accepted
  path), and `loop verify`/`remove`.

- **Fixed:** the trunk-push claim corrected in rule `45` was still standing, in the
  same wrong form, in the two places that carry it to a reader. `GATES.md` said
  "each one waits for a human yes" **and attributed it to rule `45` by name**, so
  `/steer:reference gates` contradicted the rule it cited; the shipped scaffold
  `README.md` told every consumer the hook "surfaces each push", disagreeing with the
  scaffold `CLAUDE.md` beside it. Rule 45 also now states the **Copilot** caveat
  inline - the repeat push there is a *silent allow*, not a reminder, because
  Copilot's `PreToolUse` envelope has no non-blocking channel - following rule
  `10-stack`'s precedent for surface-scoping in the rule itself, since the generated
  `copilot-instructions.md` is byte-gated against the rule and only the rule can put
  the caveat in front of that reader. `docs/concepts/copilot-support.md` claimed "the
  same hook logic runs on both surfaces", which is what made the gap invisible.
- **Fixed:** `/steer:tracker-sync` destroyed the question it was promoting. It said
  to "**replace the question with the ref**", while `/steer:questions`,
  `ISSUE-WORKFLOW.md`, and `SPEC-FRAMEWORK.md` all require the `### Q-NNN` block to
  **survive** promotion - the spec `tracker:` <-> issue `<!-- steer:question-id -->`
  pair is the bidirectional link, and `/steer:spec validate` **fails** a promoted
  question with no `tracker:` ref. So the gateway's own instruction produced an
  immediate validation failure and broke marker-based dedup. It now writes the ref
  into the `tracker:` field and keeps the block.
- **Fixed:** `/steer:questions`' legacy-checkbox sweep was **unscoped**, and would
  have rewritten the PO gate. The prose said "under `## Open questions`" but the
  command was a bare `grep -rn '^- \[ \] '`, which on any template-instantiated
  `intent.md` returns the four `## PO acceptance` boxes and the acceptance criteria -
  checkboxes `/steer:spec approve` **ticks** - which the surrounding steps then
  instruct converting into `Q-NNN` blocks and closing as `resolved`. The sweep is
  section-anchored again (matching `check-open-questions.sh`'s own `inq && !inblk`
  scope) with an explicit never-touch-the-gate warning. The "Done when" criterion
  also admitted only `resolved` or `deferred`, excluding the **still-open** outcome
  step 8 mandates and so pressuring the agent to stamp `deferred` on an unanswered
  blocking question - which drops it from the SessionStart count while
  `/steer:spec approve` still refuses it, hiding a live blocker.
- **Fixed:** the `Q-NNN` rewrite left four sibling surfaces describing the retired
  mechanism. `spec/SKILL.md` and `CLARIFICATION-LOOP.md` (twice) still said
  `/steer:questions` *strikes* the question; `questions/BUNDLE.md` still told bundle
  mode to read "not just the `- [ ]` line" and to reproduce a `grep | grep` pipeline
  that no longer exists. `templates/spec/productionization.md` - a question home the
  hook and the skill both parse - shipped its `## Open questions` seed as a plain
  bracketed bullet with no `### Q-NNN` block and no `steer:placeholder` marker, so a
  question written in the shape that template models was invisible to **both** the
  count and the sweep: the same false-clean-sweep defect, on the one seed the first
  pass did not reach. It now ships the structured seed like `feature-intent.md` and
  `vision.md`.
- **Fixed:** `ws:dev`'s "boots the whole product" claim survived in **seven** shipped
  surfaces after the docs page was corrected - the task's own `description`, the
  `ws.sh` header comment, `POLYREPO.md`'s task table, two `MANIFEST.md` rows, the
  workspace profile's `README.md` quickstart (which installs as the consumer's
  README), and the profile `compose.yaml` header. Each successive audit round found
  the surfaces the previous round's grep had missed, which is the argument for
  sweeping a claim by concept rather than by phrase. As shipped
  it is `depends = ["ws:docker:up"]`: services only, the app half requiring monorepo
  mode plus one `depends` entry per member. Also `worktree-env.sh` reassured the
  reader that "no existing stack is renamed", true only of the **primary** checkout:
  the linked-worktree rename *is* the change, so a running worktree stack must be
  torn down before the file is re-taken or its containers and volumes are orphaned
  under the old project name. Both the script comment and the CHANGELOG entry that
  repeated the claim now say so, with the `docker compose -p <old-name> down -v`
  recovery.
- **Fixed:** the shipped `dependabot.yml` header undercounted its own commented
  ecosystems (`npm` / `pip` / `docker`), omitting `terraform` - the one an `infra`
  profile repo needs, so the block least likely to be uncommented was also the one
  not advertised to the skill uncommenting it. The `MANIFEST.md` row that **is** that
  skill's install map carried the same three-item list, so the header fix alone left
  the stated rationale unmet on the surface that matters most.
- **Fixed:** the Copilot silent-allow caveat added to rule `45` reached the rule and
  the generated Copilot instructions but not four siblings carrying the same
  sentence - `GATES.md` (which cites rule 45 by name, and is reachable on Copilot via
  the `steer-reference` prompt), `/steer:work`'s body (read natively by the Copilot
  CLI), the shipped scaffold `README.md`, and `team-onboarding.md`. Two of those had
  just been rewritten into the corrected first-push wording **in the same commit that
  added the caveat**, so the fix re-introduced the sentence without it.
- **Fixed:** `/steer:questions`' re-anchored legacy sweep claimed its grep matched
  `check-open-questions.sh`'s backlog scope "exactly". It cannot: the hook's scope is
  `inq && !inblk` plus a bracketed-placeholder exclusion, and a grep pipeline has no
  block state. So a `- [ ]` sub-task **inside** a `### Q-NNN` block was reported as a
  standalone legacy item, and step 2 would have split it into its own question,
  fragmenting the host block. The section anchor is real and stays; the in-block and
  placeholder exclusions are now stated as the reader's job rather than claimed of
  the command.
- **Fixed:** the new `ws:` migration entry told the applier to do two things that
  would have damaged a consumer repo. It said to repoint `ws:docker:up`'s `run` to
  `sh scripts/ws.sh preflight` - but that task's `run` is a **two**-element array
  whose second element (`docker compose up -d --wait`) is the only line that starts
  the stack, so replacing the whole array would have left the task unable to boot
  anything. It also said to re-take `scripts/ws.sh` **verbatim**, a mode
  `CAPABILITIES.md` reserves for the version-pin scripts alone, which would clobber a
  consumer's own `ws:` subcommand. That round's entry therefore left every `run`
  alone, stated the `monorepo_root` step as an explicit move, and made `ws.sh`
  read-then-propose. **Both of the first two were superseded by the entry above**,
  which found this correction over-swung in the other direction: `run[0]` *is* a
  legitimate old->new pair (it carries the stale unprefixed vocabulary), and the
  `monorepo_root` step needs the whole section replaced, not merely moved. Read the
  shipped ledger, not this bullet, for the current procedure.
- **Fixed:** the promoted-question mechanism corrected in `/steer:tracker-sync` was
  still stated the old way in the two surfaces that *govern* it: `templates/spec/tracker.md` -
  installed as the consumer's `/spec/tracker.md`, and the file `/steer:tracker-sync`
  reads first every run - and `TRACEABILITY.md`, which rule `35-issue-tracker` and the
  skill both name as canonical for this convention. Both said "replace the question
  with the ref", so a model consulting the authority the skill delegated to got the
  retired mechanism, and following it guarantees a `/steer:spec validate` failure.
  Found only because this round swept the *concept*; the previous round's sweep for
  the word "strike" could not match either phrasing.
- **Fixed:** `CROSS-SURFACE.md` attributed a **destructive-git** check to
  `check-bash-actions.sh`, which has never had one - its two checks are the trunk-push
  gate and the issue-create guard, and the destructive-`git` tier lives in the
  scaffold `.claude/settings.json` `ask` list. Wrong layer, in the one table whose job
  is telling a reader which gates survive the port to Copilot. `GATES.md` also still
  closed the corrected paragraph by calling the gate a "per-push permission decision",
  four lines below its own new first-push-then-reminder sentence.
- **Fixed:** `/steer:questions` swept a format the spine no longer uses, so on any
  repo scaffolded from the current template it reported a clean sweep while the
  SessionStart hook was printing a backlog in the same session. Its gather step
  grepped for `- [ ]` checkbox items and step 3 says "if there are none, say so and
  stop" - but `templates/spec/feature-intent.md` and `vision.md` ship structured
  `### Q-NNN` blocks with **no checkbox**, which is what `check-open-questions.sh`
  parses and what rule `35-issue-tracker` mandates. The sweep now reads `### Q-`
  blocks, scopes itself to `status: open|investigating`, skips
  `<!-- steer:placeholder -->` seeds like the hook does, resolves by setting
  `status: resolved` plus the `_Resolution:_` line instead of ticking a box, defers
  by setting `status: deferred`, and picks up the legacy->`Q-NNN` conversion that
  `MIGRATIONS.md` v1.38.0 assigned to this skill and no step performed. Two places
  in the same skill (`BUNDLE.md`, and the steps that read `created:`/`impact:`)
  already assumed the structured format, which is what made the stale half visible.
- **Fixed:** rule `45-commit-autonomy` overstated the trunk-push gate it owns -
  the same misstatement `/steer:protect` was corrected for below, in the rule both
  skills cite as the source. It said trunk pushes "stop being autonomous - each
  waits for a human yes"; `check-bash-actions.sh` fires that ask **once per
  session+repo** and downgrades repeats to a non-blocking reminder (a silent allow
  under `STEER_HOOK_TARGET=copilot`). `check-graduation.sh`, `/steer:work`,
  `/steer:protect`, and the hook's own fixture all already said "first push each
  session"; the rule was the lone outlier, and it is the always-on surface.
- **Fixed:** the self-fault SessionStart notice promised a confirmation step that
  rule `97-self-report` and `/steer:report` both explicitly abolish. `surface-faults.sh`
  told the agent to run `/steer:report` to "review a scrubbed bug report and (with
  your confirmation) file it upstream", while the rule says it "**auto-files** ...
  no confirmation step" and the skill says "**Never pause to ask the user**" - so
  the injected text directed a pause the ruleset forbids. The notice now states the
  auto-file contract and names the scrub-by-omission as the safety floor; the same
  stale wording in `hooks/lib/report-fault.sh`'s header is corrected with it.
- **Fixed:** `scan-invocations.sh` emitted a **wrong deterministic rewrite** for
  both token shapes every pre-2.0.0 consumer repo actually carries. `standards` is
  itself a live skill name, so `/e22-standards:e22-init` and `/e22-standards:doctor` -
  the plugin's own former name qualifying the skill - matched the simple
  `/e22-<skill>` branch and suggested `/steer:standards`; `RECONCILE.md` applies a
  `legacy-e22` suggested-fix **deterministically**, so `/steer:sync` would have
  rewritten the line to the nonsense `/steer:standards:e22-init`. `MIGRATIONS.md`
  v2.0.0 has always had the correct rule - its pairs **1** and **2** both take the
  token *after* the colon - and its own false-positive guard names only `plugins`
  as the exclusion, so `standards` fell straight through. Both compound forms are
  now matched before the simple pass and the head is no longer double-reported,
  while a bare `/e22-standards` (no colon tail) still correctly resolves to
  `/steer:standards`. That head guard is **line**-scoped, so a genuine bare
  `/e22-standards` sharing a line with a compound token is not separately reported -
  recorded as an honest limitation in the script, because the alternative
  (rewriting every occurrence on such a line) would corrupt the compound.
  Both legacy passes also classified against the skill set **alone**, so they
  bypassed the two classifiers the `/steer:` pass applies: `/e22-conventions`
  degraded to `unknown` when the deterministic `/steer:reference conventions` is
  exactly right, and `/e22-standards:e22-spec-scaffold` was auto-rewritten to
  `/steer:spec-scaffold` - an invocation `INVOCATION.md` documents as **untypable**,
  produced deterministically. Both legacy passes now share one `classify_legacy`
  ladder with the `/steer:` pass, so a legacy token gets the verdict its modern
  spelling would; `INVOCATION.md`'s class table documents the compound shapes it
  had never mentioned. Nine fixtures cover all of it (517 cases, up from 508) - the
  previous suite exercised only `/e22-adopt`.
- **Fixed:** three more always-on rules promised GitHub Copilot mechanisms it does
  not have, and one skill did the same - the sweep further down claimed to have
  found "the rest of it" and had not. Rule `62-hotfix` told the agent a
  `hotfix/<n>-slug` branch makes issue-first reconciliation read the lane as
  sanctioned; that reconciliation is the `Stop` hook `reconcile-issue-first.sh`, and
  only the two `PreToolUse` gates are ported to `copilot-hooks.json`, so elsewhere
  the prefix carries the convention alone. Rule `36-issue-first` stated the
  scaffold's `allow`/`ask` permission tiers as fact when they are
  `.claude/settings.json` plus Claude skill frontmatter, and another host applies
  its own. Rule `90-design-sources` pointed at the `frontend-design` plugin, which
  `.github/plugin/marketplace.json` does not list. `/steer:questions` leaned on
  `check-open-questions.sh` for both the backlog nudge **and** the 14-day blocking
  escalation with no fallback - the one case where the missing notice silently
  disables a documented rule rather than merely withholding a convenience - so its
  body now tells any other surface to age blocking entries from `created:` itself.
  All four are recorded in `docs/concepts/copilot-support.md`.
- **Fixed:** `/steer:protect` misstated the trunk-push gate and then argued from the
  misstatement. It claimed the hook "surfaces **every** `git push` for a human yes",
  so graduating restores silent delivery; `check-bash-actions.sh` fires that ask
  **once per session+repo** and downgrades repeats to a non-blocking reminder - a
  silent allow under `STEER_HOOK_TARGET=copilot`. `/steer:work` already described it
  correctly, so two skills contradicted each other about one hook. Recommending
  graduation was right for the wrong reason; the reason is now the real one.
- **Fixed:** four more skill `description`s understated their own behavior - the
  same always-on routing surface, and the same defect class as the entry below.
  `protect` announced the `CLAUDE.md` delivery-mode marker but not the
  `/spec/HISTORY.md` append, half its local write surface; `roadmap` described only
  its writing modes, never the no-argument read-only preview; `report` said
  "auto-file via gh" when the body prefers GitHub MCP; `doctor` omitted the
  `shadowed`-runtime check the docs advertise as a headline capability. Paid for
  **inside those same four entries** per `check_context_budget.py`'s own policy - by
  cutting genuine redundancy, never a trigger phrase - so the listing landed at
  11,865 of the then-current 11,900 chars and the ratchet did not move for them.
- **Added:** a detector for the `dependency-automation` capability, plus the
  reverse-direction gate that would have caught its absence. `CAPABILITIES.md` has
  documented that capability (Dependabot + the scoped auto-merge exception) with
  full `Files` / `Wired-when` / `Repair` fields ever since it shipped, but
  `scan-capabilities.sh` never emitted it - 14 documented, 13 detected.
  `RECONCILE.md` drives the entire capability walk from that scanner's output, so
  the one capability `/steer:sync` could never see was also the one it could never
  report, propose, or repair, while `docs/reference/github-integration.md` promised
  sync "keeps both files wired". The detector reports `mis-wired` when the
  auto-merge workflow loses its `dependabot[bot]` actor guard or its `update-type`
  gating, since auto-merge not scoped to patch/minor Dependabot PRs is worse than no
  automation. The hook suite asserted only detector->doc; it now asserts
  **doc->detector** as well, so a documented-but-undetected capability fails the
  build (508 fixture cases, up from 507).
- **Fixed:** reference prose that misdescribed the tooling it documents.
  `CAPABILITIES.md`'s `profile` enum omitted `workspace`, which `steer_repo_profile`
  emits, on a page that self-describes as standing invariants; three of its 14
  entries (`node-tooling`, `github-issue-forms`, `backing-services-compose`) lacked
  the `Wired-when` field the same file declares mandatory and the detector really
  computes. `RECONCILE.md` said the scanner prints one fingerprint when it prints
  two, so a sync run would not know to report `profile`. `INVOCATION.md` announced
  two Tier-1 caveats and had three - `/steer:doctor` offers to install system
  software. Two hook nudges named an incomplete profile list. And
  `templates/docker/README.md` now records that its `.dockerignore` source is stored
  dot-less, the one shipped dot-stripped file that no manifest mapped.
- **Fixed:** the always-on cleanup command did not exist in a **workspace** repo.
  Rules `24-worktrees` and `99-end-of-session` (and the scaffold's
  `.worktreeinclude`) mandate `mise run docker:clean` before a worktree is removed,
  but the `ws:`-prefixing below renamed that task to `ws:docker:clean`, and the
  workspace profile **replaces** core `mise.toml` - so in a spine host the mandated
  command failed `task not found` and the aggregated stack it was meant to tear
  down stayed up, containers and volumes included. It worked at 3.23.0 and did not
  after, which makes it a regression the `ws:` fix introduced: `POLYREPO.md` cited
  rule 24 as the rename's motivating example without updating the rule. All three
  surfaces now name the `ws:` form, rule `15-commands` carries the workspace task
  vocabulary once (it holds no code, so it has no `dev:setup` or linters at all, and
  each member runs its own), and rule 24 cross-references it rather than restating
  it. `MANIFEST.md` records the substitution beside the "replaces core mise" note.
- **Fixed:** four always-on rules promised GitHub Copilot mechanisms it does not
  have - the same defect class as the worktree-trust entry below, found by sweeping
  for the rest of it. Rules `00-router` (a missing `/spec` spine), `05-roles` (an
  in-progress `spec/BUILD-STATUS.md`) and `97-self-report` (recorded hook faults)
  each told the agent a SessionStart hook would flag a condition; Copilot's
  `sessionStart` ignores stdout, so the notice never arrives and its *absence* reads
  as "condition not present" - worse than no promise. Rule `10-stack` claimed a hook
  **denies** stale image-major pins, which is only an `ask` on the Copilot CLI and
  nothing at all in VS Code, where there is no hook mechanism. Each rule now scopes
  the mechanism to the surface that has it and tells the others to check for
  themselves. `docs/concepts/copilot-support.md` records all four under Known
  limitations.
- **Changed:** the always-on rules ceiling moves 66,500 -> 67,300 B to fund those six
  surface-scoping corrections. They are factual corrections, not new capability, so
  the alternative was shaving rationale - the trade `check_context_budget.py`'s notes
  record as wrong and reverted twice. Deduplicating the workspace task vocabulary
  into rule 15 paid back ~120 B of the cost; trimming the rest to fit under 66,500
  would have left ~16 B of headroom, precisely the margin those notes blame for
  making the last two raises inevitable, so the ceiling is re-armed at the total
  measured **when the raise landed** (66,516 B) plus ~1.2%. Later factual
  corrections in this same cycle have since grown the tree past that figure - read
  the ceiling as the ceiling, and `mise run rules:preview` (or
  `check_context_budget.py --report`) as the only current measurement. The target
  stays 62,500 B. The skill-listing ratchet
  has since been **re-armed** 11,900 -> 12,400 chars - not to fund any edit below, but
  because the cycle's accumulated `description` work left it at 11,879 of 11,900 by the
  time the re-arm landed, a 21-char margin under which the next factual `description`
  fix could not be paid for in place at all. (The corrections *below* this bullet took
  it to 11,865; the last few chars came from the `/steer:standards` fix recorded
  above.) The
  corrections below *were* paid for by trimming inside those same entries, per that
  ratchet's own policy - with one exception to record honestly. Two trigger phrases were cut, not just redundancy:
  `init`'s `@github-handle` and `help`'s `"what can you do?"`. `@github-handle` has
  been **restored** - it is a blocking unresolved placeholder that `/steer:init`
  gates on and `/steer:setup` routes on, so its absence was a real routing hole.
  `"what can you do?"` stays cut **deliberately**: unqualified, it is at least as
  likely to be a question about the assistant's own capabilities as about steer's, and
  `help`'s entry retains three unambiguous triggers (`"what can steer do?"`,
  `"show me the commands"`, `"list the skills"`).
- **Fixed:** five skill `description`s did not describe what their bodies do - the
  always-on routing surface, so an unannounced capability is invisible exactly where
  routing happens (six corrections across the five; `audit` needed two). `audit`,
  `roadmap` and `help` render an Artifact
  (`templates/reference/ARTIFACTS.md` declares all three) without saying so; `init`
  never revealed that it offers and recommends **solo-trunk** mode, an entire
  delivery mode that writes a lasting `steer:delivery-mode` marker; `protect` scoped
  its writes to `gh api` when a graduation also flips that marker; `audit`'s "files
  nothing, edits nothing" contradicted its own `/spec/AUDIT-REPORT.md` write.
- **Fixed:** two skills asserted a write boundary their own bodies crossed.
  `protect` said it "touches repo **settings** only" while instructing an edit to the
  product `CLAUDE.md` delivery-mode section and an append to `/spec/HISTORY.md` - and
  because rule `45-commit-autonomy` makes that marker the cache the hooks read, an
  agent trusting the narrower claim would protect `main` and leave the repo pushing
  straight to it. `report` claimed it "never touches the product repo" while
  deleting `.claude/steer-faults.*` there; both now state the real boundary (nothing
  *tracked*, in `report`'s case).
- **Fixed:** `docs/reference/known-limitations.md` mischaracterized knowledge-work
  mode, naming six rule families as surviving when 13 of the 35 rules inject, and
  omitting that `60-high-risk` and `95-not-the-gate` are always-on despite reading as
  code-specific (rules `00-router`, `05-roles`, `32-living-docs` and `70-secrets` all
  cross-reference rule 60, so dropping it would break the rules that survive). It
  also described `SessionStart` as injection only,
  omitting the one check that mutates local state - `check-worktree-trust.sh` - on
  the page a reader consults to learn what steer can change without asking.
- **Fixed:** `check_standards.py` now derives the SessionStart roster from
  `session-checks.sh`'s own dispatch loop, not just `hooks.json`. The orchestrator
  instructs authors to add each new sub-check to the `CROSS-SURFACE.md` roster, but
  the gate only ever saw `session-checks.sh` itself, so all six children were
  ungated and a seventh would have gone unnoticed. Nothing had drifted; the
  instruction simply had no enforcement.
- **Fixed:** documentation and scaffold prose that no longer matched the shipped
  files. `docs/reference/repository-contract.md` described the workspace profile as
  adding "a `dev` that boots the whole product" - the unprefixed name that *was* the
  defect; `POLYREPO.md` and `docs/concepts/product-spine.md` wrote `ws:check` /
  `ws:preflight` as `mise` tasks when both are `ws.sh` subcommands with no wrapper
  (`mise run ws:check` fails); `MANIFEST.md`'s `ws.sh` row omitted the new
  `preflight`; `product-spine.md` claimed `ws:dev` boots the whole product when the
  app half needs monorepo mode plus a `depends` entry per member, and claimed
  *every* workspace task is `ws:`-prefixed despite the deliberate `convert:doc`
  exception; `POLYREPO.md` said Compose names "never" clash when two *primary*
  checkouts sharing a directory name still do; `ws.sh`'s own failure message still
  named the unprefixed `docker:*`/`dev` tasks; the `convert:doc` "byte-identical"
  claim was false in four places (only `run` matches - which is all
  `check_standards.py` asserts and all that is load-bearing); and
  `docs/contributing/documentation.md` understated which `hooks/lib/` contracts are
  hand-maintained, omitting `lib/scope.sh` - the file this cycle changed.
- **Added:** a `MIGRATIONS.md` ledger entry for the `ws:` rename, so an existing
  workspace repo actually receives it. The rename lands in a **materialized**
  scaffold file, and additive reconciliation splices in what is missing without ever
  renaming - so it would leave both the old and new task names in place. The ledger
  is the only mechanism that may rewrite in place, and `MIGRATIONS.md`'s own rule
  ("add an entry here in the same change that lands a rename/move/deletion in
  `templates/scaffold/`") required one. Without it, the always-on rules that moved to
  the `ws:` vocabulary in the same cycle (`15-commands`, `24-worktrees`,
  `99-end-of-session`) name tasks an already-scaffolded workspace repo does not
  define - the exact rule-vs-scaffold mismatch this cycle set out to close, fixed for
  new repos and left open for existing ones. The entry is precondition-gated to
  `workspace`-profile repos, renames only the four whole-product task headers
  (leaving `convert:doc` alone), repoints `ws:dev`'s `depends`, replaces the whole
  commented `monorepo_root` section and re-inserts it above `[settings]` (where a
  pre-change repo does **not** have it, so mise rejects the key and monorepo mode
  never turns on), and diffs in
  `scripts/ws.sh` read-then-propose - explicitly **not** a verbatim overwrite, since
  `ws.sh` is not a `verbatim` capability file and a consumer may have extended it.
  It also tells the applier to replace **only** `ws:docker:up`'s `run[0]` - the
  inline guard whose message names the stale unprefixed tasks - and to leave `run[1]`
  alone, since `docker compose up -d --wait` is what actually starts the stack.
  **Release note - this release now has SIX `### v3.24.0` ledger entries (this `ws:`
  rename, the `COMPOSE_PROJECT_NAME` prefix, the promoted-question rule, the
  `spec/PRODUCT.md` spine-resolution ladder, the `PRODUCTIONIZATION.md` open-question
  seed, and the nested-`/infra` `README.md`'s S3 + DynamoDB -> native `use_lockfile` prose
  rewrite).**

  **The bump is decided: `3.24.0` - a minor.** The six ledger headings are keyed to
  it and are correct as written; **no re-keying is needed**. Had the cut landed
  anywhere else, all six headings would have had to move with it - that instruction
  was the only compensating control for the hard-coded keys, so the decision being
  settled here is what retires the risk. A patch was never available: six entries
  keyed to a version that never ships would be skipped by every consumer's stamp
  comparison forever.

  Major was the live alternative and was **considered and declined**. Weigh it
  against all six entries, not just this one - the `COMPOSE_PROJECT_NAME` entry opens with a
  mandatory destructive tear-down on the consumer side (an already-running linked
  worktree's containers and volumes are orphaned otherwise), which is the strongest
  "anything a consuming repo must react to" signal in the release. The audit that produced this entry split on that call - the letter of the
  release skill's rule ("renamed... template; anything a consuming repo must react
  to") reads major, while this repo's applied precedent reads minor: six prior
  ledger-carried scaffold/spec changes shipped as minors, including v3.23.0 itself,
  which carried both a spec-artifact rename and an MCP-server removal, and no file
  here is renamed or removed (the `ws:` change is an in-file edit to materialized
  config, which is exactly what the ledger exists to deliver). **Resolved in favour of
  the minor**, on that precedent - so the release PR inherits a made decision, not an
  open one. The consumer-facing consequences are not waived by that call: the
  `COMPOSE_PROJECT_NAME` tear-down and the `ws:` task rename both still need a release
  note a consumer will actually read, and each is carried by a ledger entry that
  `/steer:sync` proposes. Mechanically either key
  is safe - consumers skip entries at or below their `/spec/.version` stamp, and no
  stamp can sit above an unreleased version - so this is a documentation-correctness
  point, not a delivery risk. It
  replaces the hand-migration note this entry previously carried, whose stated
  premise - "there is no reconcile path for `mise.toml`" - was false:
  `RECONCILE.md` names `mise.toml` tasks explicitly, and the ledger has two
  precedents for in-file edits to materialized scaffold configs.
- **Fixed:** the worktree-trust guidance no longer promises GitHub Copilot a hook it
  does not have. `check-worktree-trust.sh` is a SessionStart check and Copilot has no
  SessionStart equivalent (its `sessionStart` ignores stdout, and only the two
  `PreToolUse` gates are ported to `copilot-hooks.json`), yet rule `24-worktrees` is
  carried verbatim into the generated `.github/copilot-instructions.md` - so a Copilot
  session started in a linked worktree read "already inherits the primary checkout's
  trust", skipped `mise trust`, and hit a trust error with nothing explaining why the
  promise did not hold. Worse than no guidance. The rule now states the `mise trust`
  step unconditionally and scopes the inheriting check to Claude Code, so both Copilot
  surfaces (CLI and VS Code, the latter having no hook mechanism at all) get an
  instruction that works. `docs/concepts/copilot-support.md` records it under Known
  limitations, and `gen_copilot_hooks.py` now states why a side-effecting SessionStart
  check still is not ported: Copilot would apply the trust but drop both human-owned
  branches of the decision. The rest of worktree isolation was already surface-
  agnostic - the per-worktree `COMPOSE_PROJECT_NAME` and port offset come from the
  scaffold's `mise` config, not from a hook.
- **Added:** `hooks/check-worktree-trust.sh` - a SessionStart check that inherits the
  primary checkout's `mise trust` into a linked worktree, so a fresh worktree is
  usable immediately instead of failing every `mise run ...` until someone trusts it
  (#416). `mise trust` is path-based and a worktree is a new path, so the whole
  scaffolded dev loop - `docker:up`, `dev:setup`, `db:migrate`, the lint/test tasks -
  failed there with an error about *trust* rather than about the task, and rule
  `24-worktrees` positions parallel worktrees as normal practice (a polyrepo pays it
  per member per feature). The trigger is the scaffold's own isolation feature: mise
  loads a data-only config (`min_version`, plain `[tools]`, `[tasks]`) untrusted and
  refuses one that executes code at load time - which is exactly `[env] _.source =
  "scripts/worktree-env.sh"`, the line that gives each worktree its own
  `COMPOSE_PROJECT_NAME` and port offset. **Inheriting grants nothing new:** mise
  keys trust by path and does **not** content-hash it, so a repo trusted once has
  every later edit of its config trusted at that path - anything the worktree's
  config could execute, the primary checkout would already execute unprompted. The
  check never *creates* trust: when the primary checkout is itself untrusted the repo
  has never been set up, and it says so and changes nothing, leaving that first
  decision to the user (`mise trust && mise install`, rule `15-commands`). It is
  silent in a plain checkout (gated before `mise` is ever invoked, so the common case
  and the hook-latency budget are unaffected), outside any work tree, on a machine
  without mise, in an already-trusted worktree, and in a worktree with no mise config. Registered inside
  the existing `session-checks.sh` roster, so it costs no extra hook registration;
  fourteen fixture cases in `hooks/tests/run.sh` cover it, including both
  no-decision-to-inherit paths (an untrusted primary checkout, and a primary with no
  mise config at all because the worktree's branch introduced it) writing nothing.
- **Changed:** rule `24-worktrees` now opens with the worktree-trust step - run
  `mise trust` in a worktree before the first `mise run ...`; it is idempotent, so it
  costs nothing where the new session check already inherited the primary checkout's
  trust, and that check is named as Claude-Code-only and start-of-session-only. An
  untrusted repo stays the user's call (`mise trust && mise install`). Stating the
  action unconditionally is what makes the rule correct on every surface that reads
  it: the two cases no hook reaches - a worktree created with `git worktree add`
  mid-session, and a non-Claude agent surface - are exactly the ones an always-on
  rule has to cover. The scaffold's `.worktreeinclude` header carries
  the same guidance for the plain-terminal reader, with the mechanism behind it
  (path-keyed trust, and the `[env] _.source` line that triggers it).
- **Changed:** the always-on rules ceiling moves 65,300 -> 66,500 B to fund that rule
  step. The ratchet stood at **5 bytes** of headroom, so the alternative was trading
  out rule 24's own rationale - the trade `check_context_budget.py`'s own notes twice
  record as wrong and reverted. Re-armed at the measured total (65,933 B across 35
  files) plus ~1%, deliberately restoring real headroom instead of the 5-to-7-byte
  margins that made each of the last two raises inevitable; the reason is recorded in
  the gate script and `docs/reference/configuration.md` beside the two earlier
  raises. The target stays 62,500 B, so the budget report keeps showing the gap as
  work to reclaim.

- **Fixed:** the workspace scaffold's `mise.toml` leaked whole-product tasks into
  every member cloned inside it (#415). Members live at the `path:` each declares
  *inside* the workspace, and mise loads every **ancestor** config, so the
  workspace's `mise.toml` is loaded in every member and every member worktree -
  plain config-hierarchy behaviour, present whether or not monorepo mode is on. For
  a name the member also defines the nearest config wins, so the bite was names it
  does **not** define: they fell through to the workspace's file with nothing in the
  output saying the task came from another repo. Two ordinary commands became
  cross-repo surprises: `mise run dev` in a member - the most natural command in the
  repo, and one the core scaffold deliberately omits (a Node-only member runs `pnpm
  dev`) - booted the whole product's aggregated Compose stack; and `mise run
  docker:clean` in a member that ships no `compose.yaml` tore down **every** member's
  containers *and volumes*, which is exactly the command rule `24-worktrees` tells
  every agent to run before removing a worktree. Every task in
  `profiles/workspace/mise.toml` is now `ws:`-prefixed - `ws:dev`, `ws:docker:up`,
  `ws:docker:down`, `ws:docker:clean` - so nothing it defines can shadow a member's
  task, because no member scaffold defines a `ws:*` name. `convert:doc` stays
  unprefixed as the one exception, safe because its `run` command is identical to the
  core scaffold's (falling through to it is a no-op) - and a new `check_standards.py`
  guard fails the build if it ever drifts, if a new unprefixed task appears, or if a
  `depends` entry goes unprefixed. That last one is its own trap: `depends` resolves
  by name in the **caller's** task set, so `ws:dev`'s dependency had to become
  `ws:docker:up` - a bare `docker:up` bound to the *member's* task whenever `ws:dev`
  was invoked from inside a member, booting one member's services and calling it the
  product. Reachability itself was never the defect and is unchanged: `ws:*` tasks
  still work from inside a member and still act on the workspace (mise runs a task in
  its own config root), which is what `cd backend && mise run ws:status` should do.
- **Fixed:** the workspace scaffold's commented monorepo-mode block never worked as
  shipped (#415). `monorepo_root` is a **top-level** TOML key, but the block placed
  it under `[settings]`, where mise reports `unknown field: settings.monorepo_root`
  and monorepo mode silently never turns on - the warning was the only signal. The
  block now leads the file, above `[settings]`, with a note that a bare TOML key
  belongs to the table above it so it must be uncommented **in place**. Its
  `lockfile = false` line is also gone: the current mise release rejects the key
  (`unknown field: monorepo.?.lockfile`) and warns on *every* invocation, and
  per-member locks - what a polyrepo wants, since a member must stay buildable
  standalone - are already the default. With the corrected block, uncommenting now
  enables monorepo mode with zero warnings, which additionally seals bare-name
  fall-through (`mise run dev` in a member resolves as `//backend:dev`); the `ws:`
  prefixes above are what hold *before* any member is cloned, when a fresh workspace
  is most exposed. `POLYREPO.md`, `MANIFEST.md`, the workspace README/compose
  comments, `ws.sh`, and `/steer:init`'s scaffold guidance all state the corrected
  keys and the namespace invariant.
- **Fixed:** a polyrepo member's spine was unreachable from a git worktree, and
  failed **silently**. `workspace.path` is relative to the checkout it was written
  against, so the `..` that `templates/spec/product.md` recommends for a member
  cloned inside its workspace resolved from `<member>/.claude/worktrees/<name>` to
  `<member>/.claude/worktrees` - a directory that *exists*. Step 1 of the
  documented resolution ladder ("path set and the directory exists") therefore
  won, the GitHub-gateway fallback in step 2 was never reached, and every skill
  that resolves the spine from a member (`/steer:work`, `/steer:spec`,
  `/steer:next`, `/steer:intake`, `/steer:adr`, `/steer:questions`,
  `/steer:tracker-sync`, `/steer:explain`) read an empty tree and reported the
  product's specs as absent - the exact split-brain the topology exists to
  prevent, in the repos holding all the code. New `steer_primary_worktree`
  (`hooks/lib/repo-root.sh`, subprocess-free: a linked worktree's `.git` is a file
  holding the `gitdir:` pointer) anchors relative paths on the primary checkout,
  and new `steer_workspace_root` (`hooks/lib/scope.sh`) additionally requires
  `spec/workspace.yml` at the resolved path - a directory that merely exists is not
  a workspace, so the remaining failure modes fall back to the gateway instead of
  reading a wrong tree. The ladder in `templates/spec/product.md` and
  `POLYREPO.md` now states both tests, as do the three skills that restated the
  old one-test form inline rather than pointing at the ladder - `/steer:work`,
  `/steer:spec`, and `/steer:explain`, the last of which holds no `Bash` and so
  has no gateway to fall back to: it would have rendered every feature as *"not
  specified in the spec"*, the exact output its own instructions forbid.
  `steer_tracker_is_github` was the one consumer already safe here, via its
  fail-open contract.
- **Fixed:** `COMPOSE_PROJECT_NAME` collided across repos in a polyrepo, and
  `mise run docker:clean` in one repo's worktree tore down another's stack -
  containers, volumes and networks. `scripts/worktree-env.sh` derived the name from
  the worktree's basename alone, which is not unique across repos: a polyrepo runs
  the same feature branch in several members at once, so `<memberA>/.claude/
  worktrees/feat-x` and `<memberB>/.claude/worktrees/feat-x` shared one Compose
  project. Distinct port offsets did not help - the collision is in the namespace,
  not the ports - and this contradicted both rule `24-worktrees` ("it won't touch
  a sibling's stack") and the workspace `mise.toml`. A linked worktree's project
  name is now `<repo>-<worktree>`; the primary checkout keeps its bare basename, so
  **its** stack is not renamed. **Existing linked-worktree stacks are** - that is
  the rename. Tear a running one down **before** re-taking `worktree-env.sh`: under
  the new project name compose no longer sees the old containers or volumes, so they
  are orphaned (recover with `docker compose -p <old-name> down -v`).
- **Fixed:** a worktree of a **workspace** repo has no members - the clones are
  git-ignored, so a worktree populated from git refs carries none of them - and
  the tooling misreported it three ways. `mise run ws:docker:up` failed with
  "compose.yaml has no resolved `include:` list yet" even when every include was
  correct, sending you to edit a correct file; `ws.sh check` *silently skipped* its
  compose-include assertion for an absent member, so a skipped line read as a pass
  and real manifest drift was invisible for every member at once; and `ws:status`
  offered `mise run ws:clone` with no hint that it means a full duplicate of every
  member at the manifest branch. `ws.sh` gains a `preflight` subcommand that
  separates "manifest unresolved" from "checkout absent" and names the real next
  step (now what `ws:docker:up` guards on), reports an explicit `absent` line instead
  of going quiet, and prints the worktree state once per run. `POLYREPO.md`
  documents the topology.

## 3.23.0

*This was a long cycle with a large internal sweep, so many **Fixed** entries
below refer to defects introduced **and** resolved between releases - no
released version ever carried them. Entries that correct behavior a consumer
actually ran say so explicitly.*

- **Fixed:** `/steer:adopt`'s member carve-out never reached the file that
  **executes** it. `adopt/SKILL.md` says a member skips the seven product-level
  artifacts, but `PROCEDURE.md` - the phase-by-phase runbook the session actually
  follows - contained no mention of the exception and created them unconditionally
  at Phase 4 (`vision.md`, `users.md`, `glossary.md`) and Phase 10
  (`/spec/tracker.md` plus both tracker bootstraps, `/spec/app/README.md`,
  `/spec/HISTORY.md`). The precedence clause did not cover it either: the runbook
  defers to the `## Non-negotiable guardrails` block, and the carve-out sits
  outside it. Adopting a polyrepo member therefore produced exactly the
  split-brain spine the topology exists to prevent. Both phases now branch on the
  role, matching the fix `init/SCAFFOLD.md` already carried.
- **Fixed:** the deep-dive prose behind rules 30/32 contradicted the carve-out
  those rules state. `TRACEABILITY.md`'s routing table sent `/spec/HISTORY.md`,
  `/spec/app/` and `/spec/features/` destinations unconditionally, and
  `SPEC-FRAMEWORK.md`'s greenfield flow told every repo to fill `vision.md`,
  `users.md`, `glossary.md` and draft `/spec/features/`. Both now name the member
  exception, as their sibling deep-dives `HOUSEKEEPING.md` and
  `ISSUE-WORKFLOW.md` already did.
- **Fixed:** `policy/` - a root directory the scaffold itself installs and
  `/steer:protect` reads - was missing from the root allowlist in rule
  `22-housekeeping` and `HOUSEKEEPING.md`, so a tidy pass saw a bootstrap-created
  dir as a stray. Added there and to rule `20-layout`'s directory map, absorbed
  inside the existing rules ratchet - **no ceiling raise** - by tightening
  redundant wording in `20-layout`; no instruction was dropped.
- **Fixed:** rule `36-issue-first` said `/steer:tracker-sync` **and**
  `/steer:report` re-grant both MCP write tools; `/steer:report` grants only
  `issue_write`. Narrowed to what each actually grants.
- **Fixed:** three surfaces excluded a `spec/reports/*` directory from
  provenance-safe token rewrites - a path the plugin never creates - while the two
  reports it does emit (`spec/AUDIT-REPORT.md`, `spec/DRIFT-REPORT.md`) fell
  outside the carve-out. `MIGRATIONS.md`, `INVOCATION.md`, `sync/RECONCILE.md` and
  `scan-invocations.sh`'s comment now name the real files.
- **Fixed:** `/steer:roadmap` declared three modes but implements four - the
  no-argument read-only preview its body defines was absent from both the
  `argument-hint` and the `steer:modes` marker (`check_standards.py` validates
  marker->body only, so an undeclared mode is invisible to CI). Also:
  `/steer:spec`'s description enumerated `clarify` and `validate` but dropped
  `approve`, the one mode that writes; `/steer:intake`'s omitted its declared
  `status` mode; and `/steer:spec-scaffold`'s described creation only, though its
  body has a non-clobbering reconcile branch that `/steer:spec` depends on. All
  paid for inside the skill-listing ratchet by trimming redundancy in the same
  descriptions - **no ceiling raise**.
- **Fixed:** `plugins/steer/README.md` said the five temp-writing Tier 1 skills
  each have "a single temp-dir path" as their one permitted write, then conceded
  12 lines later that `/steer:audit` may also write `/spec/AUDIT-REPORT.md` and
  `/spec/DRIFT-REPORT.md`. Now states the exception where the claim is made.
- **Fixed:** `scaffold_reconcile.py`'s PERMISSION TIERS docstring illustrated the
  duplicate-pattern hazard with `git push` "in `ask`" - the template carries it
  under `allow`. Switched to `gh pr merge`, which is genuinely in `ask`.
- **Fixed:** the polyrepo member write guard was missing from the **always-on
  rules layer** - the one surface that fires without any skill being invoked, and
  the last place this cycle's carve-out sweep had not reached. Rule
  `22-housekeeping` (marked `inject-when=code-project`, so it injects in every
  member session) told a session to move a stray root file into `/spec/reference/`
  and "don't wait for a yes", while `/steer:tidy` and `HOUSEKEEPING.md` both say a
  member must never create that product-level dir; rule `32-living-docs` (carrying
  **no** `inject-when` marker, so it is always resident) routed `/spec/app/` and
  `/spec/HISTORY.md` unconditionally, even though rule `30-spec-workflow` got the
  carve-out and defers *to rule 32* for exactly that routing. A member session
  therefore read the skill's guard and the rule's contradiction of it in the same
  context. Both rules now name the member exception. Absorbed inside the existing
  rules ratchet - **no ceiling raise** - by tightening redundant wording in
  `00-router`, `10-stack`, `20-layout`, `30-spec-workflow`, `45-commit-autonomy`,
  `85-practices` and `99-end-of-session`; no instruction was dropped.
- **Fixed:** the same guard was missing from the three remaining skills that
  append `/spec/HISTORY.md`. `/steer:protect apply` (which also flips the
  delivery-mode marker), `/steer:spec approve` and `/steer:build`'s handoff all
  wrote it unconditionally, while their structural twin `/steer:adr accept` and
  `/steer:sync` both say "never create a local `HISTORY.md` in a member". All
  three now route to the workspace via `workspace.path`, else the PR description.
  `/steer:work --hotfix`'s follow-up step gained the same parenthetical.
- **Fixed:** `/steer:protect`'s opening contract still told **`verify`** to
  "reconcile the marker as part of the run" - 90 lines above the mode body's
  "`verify` **writes nothing** ... Do not edit those files from `verify`". The
  previous pass fixed the mode body only, leaving the paragraph a session reads
  *first* asserting the opposite. Now scoped to `apply`.
- **Fixed:** the plugin `README.md` published the false-deferral theory that
  `ARTIFACTS.md` and `/steer:audit`'s own frontmatter comment exist to refute -
  "the restriction clears on the next user message, so confirmed follow-up writes
  run as their own steps after the skill returns". Tool grants apply for the whole
  invocation; there is no post-run window. The paragraph is replaced by that
  invariant, and publication is described as a separate step because it is a
  separate *skill* (`/steer:issues publish-*`), not a later phase of this one.
- **Fixed:** `README.md` and `AUTHORING.md` both claimed the Tier 1 skills set
  `disallowed-tools: Edit, Write, NotebookEdit, EnterWorktree` with **two** render
  variants keeping `Write`; four kept it (`audit`, `explain`, `help`, `status`).
  `AUTHORING.md` is the contract new skills are authored against, so it was
  actively instructing the next Tier 1 render skill into the exact trap
  `audit/SKILL.md` warns about. Both now define the tier by
  `Edit`/`NotebookEdit`/`EnterWorktree` and describe `Write` as splitting it.
- **Fixed:** `/steer:report` was documented as Tier 1 but **tool-enforced as
  nothing** - it set no `disallowed-tools` at all, making it the one Tier 1 skill
  with no frontmatter floor, and the one that posts to a shared upstream repo
  unprompted. It now carries `disallowed-tools: Edit, NotebookEdit, EnterWorktree`
  (keeping `Write` for the scrubbed temp file it builds the issue from), and the
  three hand-maintained Tier 1 rosters that omitted it now list it.
- **Fixed:** `/steer:audit`'s `Write` contract enumerated the permitted writes
  exhaustively ("never ... any other file") while its `spec` mode offers
  `/steer:tracker-sync pull`, which materializes one markdown file per issue. The
  contract now names that temp-dir export as the third sanctioned write.
- **Fixed:** `MIGRATIONS.md` promised that `/steer:adopt` **and `/steer:build`**
  consume ledger entries on a resume; `skills/build/` contains no migration step
  at all, so a PO resuming a pre-3.x build silently skipped every pending
  migration. The ledger now states that build reaches the transforms by handing
  off to `/steer:adopt`.
- **Fixed:** `/steer:build` declared Windows supported only "via WSL2 ... see the
  `Stack` rule", contradicting rule `10-stack` and `/steer:doctor`, which both
  call Git for Windows a supported setup on the Claude Desktop Code tab - this
  skill's own audience.
- **Fixed:** `ARTIFACTS.md` forbade embedding a git SHA in a machine-keyed export
  while `/steer:audit`'s triage export mandates one. The SHA is fixed for the run
  and `publish-audit` reads it to flag stale keys, so it is now documented as a
  deliberate exception rather than a violation, and `/steer:issues` names the
  marker with its `sha=` field instead of without.
- **Fixed:** `docs/concepts/authorization-model.md` said "every delivery verb
  stay gated" while the same page, rule `45-commit-autonomy`, and
  `check_standards.py` (which **fails the build** on it) all make `git push` and
  `gh pr create`/`edit` autonomous. Narrowed to the merge/deploy verbs.
  `AUTHORING.md` carried the same inversion, misattributed to rule 45.
- **Fixed:** `docs/` attributed solo-trunk graduation to `/steer:protect`
  mode-agnostically, though only `apply` raises the wall; `docs/reference/hooks.md`
  had no section for `lib/scope.sh` - the library this release extended most, and
  one `check_docs_impact.py` deliberately does not gate - so the member-aware
  `steer_tracker_is_github` fail-open that switches issue-first on in a polyrepo
  member was undocumented. Added, with the inject-when predicate list.
  `docs/workflows/issues.md` also dropped `reconcile --all` and
  `publish-findings --source` from its argument hint.
- **Fixed:** `/steer:init`'s member carve-out stopped short of the step that
  actually populates the spine, so init still contradicted **itself**. The earlier
  pass covered step 2 (`SCAFFOLD.md`, which skips *creating* the product-level
  files) and step 7's `HISTORY.md` seed, but **step 3's interview** told every run -
  member included - to populate `vision.md`, `users.md`, `glossary.md` and
  `/spec/tracker.md`, and to bootstrap the GitHub label/field taxonomy off that
  local tracker. A member following the steps in order skipped the files at step 2
  and then recreated them at step 3: the split-brain spine the carve-out exists to
  prevent. Step 3 now branches on the role resolved at step 2 - README placeholders
  and stack defaults only, tracker bootstrap deferred to the workspace.
- **Fixed:** `ARTIFACTS.md` - the single source of truth every rendering skill
  defers to for Artifact mechanics - asserted that `/steer:audit`'s frontmatter
  **disallows `Write`** and therefore "cannot publish during the tool-restricted
  run", directing the render to a **post-run step** "once the run's tool
  restriction has cleared". Audit *grants* `Write`, and its frontmatter comment
  refutes exactly that theory: tool grants apply for the whole invocation, so
  there is no post-run window and dropping `Write` makes the instructed render
  unreachable rather than deferred. A session trusting the reference never rendered
  the audit dashboard at all. `/steer:audit` and `/steer:status` now sit in the
  "read-only skills keep `Write`" bullet, and the false deferral paragraph is
  replaced by the stated invariant. `/steer:status` was also missing from the
  file's skill roster and its "where each skill uses this" table; both now list it.
- **Fixed:** `/steer:audit`'s non-mutating contract was still contradicted by its
  own **mode summaries**, the two surfaces the previous two passes missed - the
  mode picker in `audit/SKILL.md` listed code mode's verbs as "**file** findings in
  the tracker", and `modes/code.md`'s stop-condition included "(with a yes)
  **opened issues**", 68 lines below a description that says "files nothing" and
  with no issue-create verb granted. `modes/spec.md`'s step 3 imperative still read
  "**Open** `spec-drift`-labelled issues" while its own body routed filing to
  `/steer:issues publish-drift`. All three now name the separate
  `/steer:issues publish-audit` / `publish-drift` step; the procedures themselves
  were already correct.
- **Fixed:** `/steer:init` was the one bootstrap door with **no polyrepo-member
  path**, on the route the plugin itself prescribes. `init/SCAFFOLD.md` tells a
  workspace session to run `/steer:init` in each member and install
  `spec/PRODUCT.md` *instead of* the product-level spine - but init's own steps
  never branched on it, instantiating `vision.md`, `users.md`, `glossary.md`,
  `HISTORY.md`, `tracker.md` and `spec/app/` unconditionally, so following the
  instruction manufactured the split-brain spine the topology exists to prevent.
  `adopt`, `sync` and `setup` all carried this carve-out; init now does too,
  including step 7's `HISTORY.md` seed, which routes to the PR description in a
  member.
- **Fixed:** `/steer:audit`'s non-mutating contract was still contradicted on the
  two surfaces the previous pass missed - the always-on `description` ("files
  ranked findings in the tracker ... Proposes and **files**") and
  `audit/modes/spec.md`'s summary ("`spec-drift` issues **(its only writes)**") -
  while the body says both modes write nothing and the frontmatter grants no
  issue-write verb. Both now name `/steer:issues publish-audit` / `publish-drift`
  as the separate filing step. The reworded description is 9 chars shorter, paid
  into the listing ratchet.
- **Fixed:** the root known-dirs allowlist disagreed with itself across the two
  surfaces that decide it. Rule `22-housekeeping` gained `scripts/` but
  `HOUSEKEEPING.md` - which `/steer:tidy` loads as its authoritative sweep
  procedure - did not, so tidy would have proposed relocating the root
  `scripts/ws.sh` the new `workspace` profile ships. Both lists now match, and
  the reference names the rule as their source.
- **Fixed:** `POLYREPO.md` asserted that `/steer:tidy` must not create a
  product-level spine dir locally in a member, but **no tidy surface implemented
  it** - neither `tidy/SKILL.md` nor `HOUSEKEEPING.md` contained the word
  `member`, and both routed loose source material to `/spec/reference/`
  unconditionally. Both now carve out `spec/reference|sources|features|app` as
  the workspace's and report the stray instead of creating the dir, leaving
  `spec/design/` and `spec/decisions/` handled normally as the member's own.
- **Fixed:** `/steer:questions`' read-only guarantee pointed at content that had
  moved - "the **Read-only** invariant *below*" names a section that lives in
  `BUNDLE.md`, not `SKILL.md`. Split collateral the earlier sweep missed, and the
  one dangling `below` whose target is a safety guarantee, so a session reading
  `SKILL.md` alone could not find the authoritative list of what bundle must not
  write. It now names the file.
- **Fixed:** `/steer:issues bootstrap-labels` declared `gh label create --force` a
  sanctioned inline exception but the verb was granted **nowhere** - not in
  `issues`' own `allowed-tools`, and the scaffold `settings.json` allowed only
  `gh label list`. Label bootstrap therefore prompted interactively and
  auto-denied headless, in the two skills (`/steer:init`, `/steer:adopt`) that
  call it during setup. Granted in both places.
- **Fixed:** three surfaces stated an authorization or routing fact the code
  contradicts - the class the pre-release audit exists to catch, and two of the
  three were introduced by the *previous* audit-fix pass. (1) The authorization
  model page claimed Tier 1 skills set `disallowed-tools: Edit, Write, ...` and named
  eight; `audit`, `status`, `help` and `explain` all retain `Write` (bound in prose
  to a temp-dir Artifact or a confirmed report), and `explain` also disallows
  `Bash`. The tier is now defined by `Edit`/`NotebookEdit`/`EnterWorktree`, with
  `Write` described as splitting it. (2) `README.md` advertised `/steer:report` as
  "confirmation-gated" while the skill and rule `97-self-report` both specify
  **auto-file, no confirmation** - for the one skill that posts to a shared
  upstream repo unprompted. (3) Rule `00-router` and the skills reference both had
  `/steer:adopt` and `/steer:sync` invoking `/steer:doctor`; only `/steer:init` and
  `/steer:build` ever have. `/steer:setup`'s own description also promised
  "installing prerequisites" when it only surfaces them.
- **Fixed:** `orient-session.sh`'s knowledge-work greeting re-fired after every
  `/clear`, resume and compaction. Widening the hook's matcher to
  `startup|resume|clear|compact` (so the polyrepo topology note survives a
  `/clear`) also un-gated the one-time greeting, and the in-file comment still
  claimed "runs on `startup` only ... does NOT re-fire". The greeting is now gated on
  `source: startup` - failing open when the field is absent - while the topology
  note keeps firing on all four. Both behaviours are now covered by hook tests.
- **Fixed:** `/steer:protect`'s default `verify` mode declared itself read-only
  ("re-running on a protected repo writes nothing") and then, in that same mode,
  instructed flipping the `CLAUDE.md` delivery-mode marker and appending a
  graduation entry to `/spec/HISTORY.md`. `verify` now reports the stale marker and
  names `apply` as the fix; `apply` still performs the reconciliation.
- **Fixed:** `/steer:sync` step 8 told every polyrepo member to append a
  `/spec/HISTORY.md` entry that step 4 forbids creating there. It now records the
  sync in the PR description instead, leaving `/spec/.version` as the local record.
  `/steer:adr` had the same gap for its ratification entry and now routes it to the
  workspace ledger.
- **Fixed:** `/steer:explain` was the one spine-reading skill with no polyrepo
  carve-out, so in a member it rendered a fully-specified feature as *"not specified
  in the spec"*. It now resolves `workspace.path` first and stops with "spine
  unreachable" when it cannot - `Bash` is disallowed there, so the gateway route is
  deliberately not offered.
- **Fixed:** `/steer:help` promised a menu that "can never drift" from the router
  while hard-coding its groups, and had silently dropped `/steer:work --hotfix` -
  leaving the incident door out of the capability menu. Added the hotfix row plus a
  completeness check that every front-door row appears exactly once.
- **Fixed:** `/steer:audit` asserted both modes were "repository-read-only ... their
  only writes are tracker issues" while instructing a `/spec/AUDIT-REPORT.md` write
  **on a `feat/audit` branch** - with no git-write verb granted and `EnterWorktree`
  disallowed, and no issue-write verb either. The contract now says non-mutating,
  the branch instruction is gone, and publishing is named as the separate
  `/steer:issues publish-*` step.
- **Fixed:** the polyrepo artifact map in `POLYREPO.md` and `spec/product.md`
  omitted `spec/sources`, `spec/reference`, `spec/design` and `DESIGN.md` - one of
  which `/steer:intake` already lands in the workspace - so `/steer:tidy` would
  create product-level dirs locally in a member. Both now place all four and state
  the underlying test (product truth vs. this repo's internals). `POLYREPO.md` also
  now lists `/steer:protect` among the reports owing a member-scope declaration.
- **Fixed:** `/steer:tracker-sync`'s caller comment named a `/steer:spec
  materialize` step and an `/steer:intake (reconcile)` route that do not exist
  (`materialize` is an `/steer:issues` mode; intake's reconcile table has no
  tracker-sync row). Corrected here and in the intake workflow docs - the previous
  pass fixed only the `CAPABILITIES.md` copy.
- **Fixed:** the shipped PR template and `spec/tracker.md` told a **human** to run
  `/steer:tracker-sync`, which is `user-invocable: false` - and the plugin's own
  `scan-invocations.sh` then flagged it in every consumer repo. Both now describe
  the action instead. `check_standards.py` scans the PR template too, so the two
  detectors no longer disagree on their surface list.
- **Fixed:** a batch of smaller cross-surface inaccuracies - bare `/loop` in two
  places colliding with the real `/steer:loop`; `INVOCATION.md`'s `explain` row
  describing a different skill, its Tier 1 header omitting that `report` auto-files
  and `audit` may write, and its gateway caller sets understating both; `status`
  contradicting itself on whether `Bash` is disallowed; `doctor` reading as though
  it edits the dev's shell rc; the scaffold `CLAUDE.md` naming only `feat/*` when
  `/steer:work` defaults to `issue/<n>-<slug>`; `convert:doc` documented without its
  load-bearing `--from 'markitdown[all]'`; the hook-tier list covering 4 of 6
  registered hooks; and `issues`, `adopt`, `work`, `sync` and `tracker-sync`
  descriptions omitting modes or writes they perform. `adopt` also gained the
  narrowly-scoped `Bash(npx @google/design.md *)` grant its Phase 7 needs.
- **Changed:** the always-on rules ceiling moves 65,200 -> 65,300 B. The first raise
  re-armed at measured+1%, but the polyrepo work landed in the same cycle and
  consumed it to **7 bytes**, so the next correctness fix to any rule was
  guaranteed to breach it - and three landed here. Paid down partly by dropping
  three `/steer:reference` description parentheticals that `when_to_use` already
  restates. `RULES_TOTAL_TARGET_BYTES` stays 62,500.
- **Fixed:** issue-first's sibling defect - **the polyrepo member write guard was
  missing from the three surfaces that actually author the spine.** The 3.23.0
  sweep gave rules `35-issue-tracker` and `36-issue-first` a member carve-out but
  stopped there, so in a member repo - where all the code lives - the topology
  still produced the split-brain spine it exists to prevent. Rule
  `30-spec-workflow` carries **no** `inject-when` marker, so it injects in every
  member session and instructed "Starting a user-facing feature ->
  `/spec/features/[id]/intent.md`" while `orient-session.sh` said, in the same
  session, not to create product-level spec files there; it now names the member
  exception (`spec/features/**` and the product-level files are the workspace's;
  ADRs and `ARCHITECTURE.md` stay per member). `/steer:spec` gains a step 0 and
  `/steer:spec-scaffold` a step-2 guard that resolve the workspace
  (`workspace.path`, else the GitHub gateway) before writing, and stop rather
  than write locally when neither route reaches it - the behaviour
  `docs/concepts/product-spine.md` and `/steer:adopt` already claimed the skills
  had. Paid for inside the existing rules ratchet, no raise.
- **Fixed:** `/steer:tracker-sync` - the gateway **every** tracker read and write
  is required to route through - had zero polyrepo awareness (no occurrence of
  `PRODUCT.md`, `workspace.yml`, `polyrepo` or `member` in the skill). Its step 1
  read the *local* `spec/tracker.md` every run and fell to the manual floor on
  its absence, which is precisely the member case, while `/steer:work` and
  `/steer:issues` resolved the workspace tracker and then mandated routing
  through it. Step 1 now resolves a member's tracker at the workspace, treats a
  missing local file as "not mine to read" rather than "no tracker", never
  creates a local copy, and points at the cross-repo closing-ref rule since a
  member's declared `repository:` is never its own repo.
- **Fixed:** `/steer:intake` and `/steer:questions` silently mis-handled a member.
  `intake` gated on `spec/` merely *existing* - true in a member, which uses it to
  hold `spec/PRODUCT.md` - so the precondition passed and it routed `spec/sources/`
  and product-level content into the member. `questions` grepped
  `spec/vision.md`, `spec/features/*/intent.md` and `spec/PRODUCTIONIZATION.md`,
  all absent in a member by design, and reported the empty result as a clean
  sweep. Both now resolve the workspace first and say the spine is unreachable
  rather than reporting zero.
- **Fixed:** the polyrepo topology note could vanish exactly when it was still
  needed. `orient-session.sh` was registered on `SessionStart` **`startup` only**,
  while the ruleset it deliberately substitutes for runs on
  `startup|resume|clear|compact` - so after a `/clear`, a resume, or
  auto-compaction a polyrepo session kept every rule and lost the topology
  entirely. It now carries the same matcher. Separately, the note sat *below* the
  in-progress-PO-build branch, which `exit 0`s, so a workspace or member with an
  open handoff gate never received it; the topology block is now emitted **before**
  that branch. The workspace note also gains `/steer:protect` to the list of
  reports that must declare their member scope, matching the skill.
- **Fixed:** rules `20-layout` and `10-stack` enumerated the repo profiles without
  `workspace`, and rule 20 asserted "the `/spec` spine is identical across all
  profiles" - which the topology contradicts in both directions (a workspace holds
  the whole product spine, a member's is partial by design). Both now name the
  profile, and rule 20 states the polyrepo exception.
- **Fixed:** `/steer:audit` disallowed `Write` in its frontmatter while its own
  modes instruct two writes - the temp-dir Artifact dashboard and the optional
  `AUDIT-REPORT.md` / `DRIFT-REPORT.md` - reconciled only by the claim that a user
  confirmation means "the restriction has cleared". A skill's tool grants apply
  for the whole invocation, so the instructed write was unreachable. `Write` is
  now granted and bound **in prose**, exactly as `/steer:status`,
  `/steer:explain`, `/steer:help` and `/steer:questions` bundle mode already do;
  `Edit`/`NotebookEdit`/`EnterWorktree` stay disallowed, so the skill still cannot
  modify an existing repo file.
- **Fixed:** `/steer:tracker-sync`'s `SKILL.md` called its operation list "the
  **full** catalogue" while omitting 6 of the 20 in `OPERATIONS.md` - including
  `create`, which `hooks/check-bash-actions.sh` actively nudges agents toward, and
  `bootstrap-fields`, which `/steer:init` and `/steer:adopt` both invoke by name.
  Also added: `set-milestone`, `milestone-ensure`, `link-blocked-by`, `reopen`.
- **Fixed:** `templates/reference/INVOCATION.md` defined the `artifacts` reference
  topic as "what each `/spec` file is for" - a different document entirely
  (`ARTIFACTS.md` is *Producing Claude Artifacts*). A regression from the previous
  audit-fix pass, which added the five missing topics but glossed this one wrong.
  Its tier matrix also omitted 4 of 26 skills; `loop` was the material gap, since
  it commits, pushes and opens a PR yet was absent from the file whose stated job
  is flagging exactly that.
- **Fixed:** `/steer:spec materialize` does not exist - `materialize` is a
  `/steer:issues` mode. Corrected in `templates/reference/CAPABILITIES.md`, which
  `/steer:sync` reads during capability repair.
- **Fixed:** compaction-factoring collateral in the split skill bodies.
  `build/HANDOFF.md` and `build/IMPLEMENTATION.md` each misstated where the
  other's steps live (both claimed steps that had moved were still in
  `SKILL.md`); six "below" references pointed at procedure relocated into a
  sibling file; four intra-document anchors resolved to headings that stayed
  behind (`intake/SKILL.md`, `intake/PIPELINES.md`, `questions/BUNDLE.md` ×2); and
  `/steer:sync`'s step **6.5** was scoped by `SKILL.md` but appeared in neither its
  step list nor `RECONCILE.md`'s title. The `--check` read-only boundary is also
  no longer one interposed sentence away from reading as "then branch".
- **Changed:** `reporting.require_all_members` in `spec/workspace.yml` is
  documented as what it is - a **declaration**, not a switch. `POLYREPO.md`
  attributed report behaviour to the key, but nothing reads it and every report
  names uncovered members unconditionally, so `false` would have changed nothing.
  Both the reference and the template comment now say so.
- **Fixed:** `templates/reference/POLYREPO.md`'s workspace-task table omitted
  `mise run ws:list`, and `templates/scaffold/MANIFEST.md` named a private
  internal template repository in a tree required to stay client-agnostic.
- **Fixed:** `skills/init/SCAFFOLD.md`'s first instruction opened **mid-sentence** -
  "`lives in the plugin - no external template repo to fetch.`" The subject
  ("**Instantiate the bundled scaffold - core plus the profile's extras.**
  Everything") stayed behind in `SKILL.md` step 2 when this cycle's compaction
  factoring split the body out, so the file a session reads *just-in-time* to run
  the scaffold install began with a dangling verb phrase. Restored, and the whole
  body de-indented from the orphaned 3-space list depth it inherited from the
  numbered item it used to live under.
- **Fixed:** rule `36-issue-first` opened "When `/spec/tracker.md` declares
  `system: github`" - a file a **polyrepo member does not have**. The predicate
  fix this cycle taught `steer_tracker_is_github` to resolve a member's tracker
  from the workspace, so the rule now *injects* there; but a model checking the
  rule's own stated precondition found no such file and could conclude it was out
  of scope - reinstating, at the prose layer, the silent-off bug the predicate fix
  removed. Sibling rule `35-issue-tracker` already carried the member carve-out;
  36 now does too (+109 B, absorbed within the existing ratchet - no raise).
- **Fixed:** `templates/reference/INVOCATION.md` listed **3 of 8**
  `/steer:reference` topics, omitting `context-hygiene`, `architecture-diagrams`,
  `artifacts`, `gates` and `polyrepo`. This is the same hand-maintained-enumeration
  drift this cycle swept from `rules/00-router.md`, `skills/standards` and the
  scaffold `CLAUDE.md` - that sweep missed this surface.
- **Fixed:** `skills/questions/SKILL.md`'s bundle-mode summary claimed the mode
  "then **ingests** the filled return leg", contradicting `BUNDLE.md`'s "Bundle
  itself changes nothing in the spec" - ingestion belongs to
  `/steer:intake clarify`. The summary line, added during this cycle's split, now
  matches the procedure it summarizes.
- **Fixed:** `/steer:adr`'s default-mode step 4 ("Set Status to `Proposed` ...
  Leave the `> Ratified ...` fields as-is") had no carve-out for `/steer:init`
  step 4, which authors the stack ADR at `Accepted` **with** the stamps - so init
  told the skill it invokes to do the opposite of what init itself requires. The
  step now names the exception and restates that `accept` is still the single
  writer of the `Proposed -> Accepted` *transition*; a create at `Accepted` is not
  one.
- **Fixed:** `docs/reference/known-limitations.md` contradicted itself on the
  push gate. Its hook-tier list omitted `check-bash-actions.sh` entirely, opened
  "only one of them actually blocks an action", and closed "the **push / PR gate
  is not a hook at all** ... Nothing technically prevents a push" - while the same
  page says at line 113 that the solo-trunk graduation gate pauses a push, and
  `check-bash-actions.sh` does emit `permissionDecision: "ask"`. The list now
  carries the `ask` tier (with its once-per-session-and-repo scope and the
  advisory issue-create guard), and the last bullet is narrowed to the merge gate,
  which genuinely is rule-only.
- **Fixed:** `templates/reference/GATES.md` listed the ungraduated solo-trunk
  trunk push under **"never promptable - asking is not authorization"**, which
  contradicted the two surfaces that actually implement it: rule
  `45-commit-autonomy` says such a push "waits for a human yes", and
  `hooks/check-bash-actions.sh` emits `permissionDecision: "ask"` -
  deliberately never a deny - whose own reason text ends "Approving this prompt
  pushes anyway". Claude reading GATES.md would have refused a push the human had
  just approved. §5 now lists only protected-branch pushes (where the
  server-side wall *is* the authorization, matching rule `61-gate-prompts`), and
  says explicitly that the solo-trunk gate is answerable but is **not** one of the
  three §2 gates: it is a per-push harness permission decision with no `/spec`
  field to record and no three-option prompt.
- **Fixed:** `templates/scaffold/MANIFEST.md` still asserted that
  `steer_spine_state` "still reports `damaged`" for a polyrepo member - stale as
  of the same release that fixed it, since `hooks/lib/spine.sh` now detects
  `spec/PRODUCT.md` and validates members against `STEER_SPINE_REQUIRED_MEMBER`,
  reporting `managed`. The passage now states the real mechanism and keeps the
  still-correct instruction: `/steer:sync` and `/steer:doctor` establish the role
  via `steer_polyrepo_role` first, and never "repair" a member's deliberately
  absent product-level files.
- **Fixed:** three scaffold comments still advertised the `markitdown` MCP server
  as live after this same release retired it - `templates/scaffold/mise.toml`
  twice (once as the justification for the always-installed Node/Python baseline,
  once claiming "the same converter ships as an MCP server ... in the plugin's
  `.mcp.json`", directly above the `convert:doc` task that replaced it) and
  `profiles/workspace/mise.toml` once, in a file this release *adds*. Both
  comments were accurate at 3.22.0 and were left stale by the retirement, so no
  released bundle ever contradicted itself - but shipping the retirement without
  them would have. Each now cites the real on-demand task. No gate covers this:
  `check_copilot_mcp.py` compares server sets, not prose.
- **Fixed:** `/steer:reference`'s two newest topics were missing from the
  hand-maintained topic enumerations, so `polyrepo` was undiscoverable from the
  only always-on surface. `rules/00-router.md` gains `polyrepo` (it already had
  `gates`); `skills/standards/SKILL.md` - the Chat-tab/web fallback where no hook
  injects, so exactly the readers with no other path - and the bundled
  `templates/scaffold/CLAUDE.md`, which **ships into every consumer repo**, gain
  both.
- **Fixed:** `/steer:tidy` could propose relocating the root `ARCHITECTURE.md`
  that rules `20-layout` and `32-living-docs` require there. `22-housekeeping`
  gained the allowlist entry this cycle, but `HOUSEKEEPING.md` - which
  `skills/tidy` names as its authoritative sweep procedure - still listed root
  docs as `CLAUDE.md, README.md, DESIGN.md`, so the file read as a stray.
- **Fixed:** three skills still advertised feature-intent approval as
  "(no command)" - `/steer:build`, `/steer:issues` and `/steer:adopt` - after rule
  `61-gate-prompts` made that gate answerable in-session. All three now route to
  `/steer:spec approve`, which offers the prompt. (`/steer:adr` and `/steer:spec`
  already scoped "no command" correctly, to the wrong-decider case.)
- **Fixed:** `/steer:init` authored the stack ADR as `Accepted` without the
  `> Ratified by:` / `> Ratified at:` / `> Ratified via:` stamp that the template
  carries and `/steer:next` asserts every `Accepted` ADR has - so the one ADR
  bootstrap creates was the one ADR that looked incomplete. It now stamps them
  (`in-session`, the dev as ratifier). The single-writer property is unchanged:
  init *creates* at `Accepted`, it does not transition.
- **Fixed:** `/steer:tracker-sync` advertised an `issue <op>` argument grammar
  with **zero** call sites - every one of ~60 uses the bare op form
  (`create`, `close`, `field-set`, ...), and the `issue` mode existed only in the
  hint and the `steer:modes` marker, which agree with each other and with nothing
  else. Both now describe reality, so a caller can't be led to write
  `/steer:tracker-sync issue close #4`.
- **Fixed:** `/steer:doctor` was told to "commit it" (the refreshed `mise.lock`)
  by one step and "never edit repo files or commit from this skill" by its own
  guardrails. It now reports the lockfile as needing a commit and leaves the
  commit to the caller.
- **Fixed:** the `v3.23.0` markitdown entry in `MIGRATIONS.md` sat between
  `v3.13.0` and `v3.8.0`, breaking the ledger's declared newest-first order - a
  reader walking it newest-first could stop before reaching it. Moved next to the
  other `v3.23.0` entry; content unchanged.
- **Fixed:** the two Copilot-ported gates could fail **invisibly**.
  `copilot-hooks.json` builds each script path from `${CLAUDE_PLUGIN_ROOT}`, so if
  the Copilot CLI does not export that Claude-named variable the path collapses to
  `/hooks/<script>` and `sh` fails before the script runs - which the fail-open
  `|| true` then turned into a clean exit 0 with no `permissionDecision`. These
  two are the *only* enforcement Copilot has, and nothing would have said they
  were absent (an in-script fallback cannot help; the script is never reached).
  The generated command now guards on the resolved path and reports
  `CLAUDE_PLUGIN_ROOT unresolved - <script> gate skipped` on stderr. Still
  fail-open - a hook must never break a session - but diagnosable rather than
  silent. Tested with the variable unset.
- **Added:** the generated `.github/copilot-instructions.md` now opens with a
  **surface invocation note**. The rules are carried verbatim, so every skill
  cross-reference reads `/steer:<skill>`; in Copilot for VS Code the invocable
  form is `/steer-<skill>`, so a reader following the router table typed a command
  that does not exist. `gen_copilot_prompts.py` rewrites refs for the *prompt*
  artifacts, but this file is read by **both** Copilot surfaces and the CLI loads
  skills from the plugin manifest, so a blanket rewrite would be wrong for one of
  them - the mapping is stated once, up front, instead. The
  `docs/concepts/copilot-support.md` limitations list also now records that
  polyrepo topology is Claude-only (no SessionStart equivalent, and deliberately
  no always-on rule for the generator to carry) and that the ported gates are
  *ported, not proven*.
- **Fixed:** `/steer:work`'s routing text was **silently truncated by YAML** on
  every surface. `when_to_use` was a plain scalar containing `("work on #123"`,
  and in an unquoted scalar ` #` opens a comment - so the value ended at 75 of
  546 characters with no parse error. Everything discarded was trigger
  vocabulary: the whole `--reviewed` cluster ("deliver X carefully", "do this
  with review", any change costly to unwind) and the whole `--hotfix` cluster
  ("prod is down", "emergency fix"). Routing to the review and
  production-incident paths was degraded for several releases, worst on Copilot
  in VS Code where the generated capsule *is* the entire skill. Now a `>-` folded
  block, as 19 of 26 skills already used; `work` was the only skill affected.
- **Added:** `check_plugin.py` gates the failure class - a frontmatter scalar
  that is neither quoted nor a block and contains ` #` is now an error naming the
  truncated value. This bug is invisible by construction (the file reads
  correctly, the YAML is valid, only the loaded value is wrong), and nothing
  else caught it: `check_plugin`'s per-skill cap and `check_context_budget`'s
  ratchet both measure the *parsed* value, so a truncation looks like brevity.
- **Changed:** the skill-listing ratchet is re-baselined once, 11,500 -> 11,900
  chars, because the old number was never an honest measurement - it was
  calibrated against the truncated value above, reading 22 chars of headroom
  while the intended payload was ~450 over. Per the gate's own policy the fix
  paid what it could first: `work`'s entry is trimmed 932 -> 747 chars by dropping
  a duplicate issue example, a third hotfix synonym, and a step enumeration the
  body carries in full - every distinct trigger phrase is kept. Later fixes in
  this same cycle grew it back, so `work` remains the largest listing consumer
  and the payload sits just under the 11,900 ceiling (`check_context_budget.py
  --report` for the live figure); the next skill description to grow needs its
  own paydown. Deliberately **not** funded by compressing
  unrelated skills, which is the trade the rules-ceiling note records as the
  wrong one. `LISTING_TOTAL_TARGET_CHARS` stays at 10,000 so the report keeps
  showing the gap to reclaim.
- **Fixed:** issue-first enforcement was silently **off in every polyrepo
  member** - the repos that hold all the code. `steer_tracker_is_github` resolved
  `spec/tracker.md` from the local root only, but a member's tracker is
  product-level and lives in the workspace by design, so its absence was read as
  "not a GitHub tracker": rule `36-issue-first` (`inject-when=tracker-github`)
  never injected, and `check-write-nudges.sh`, `check-bash-actions.sh` and
  `reconcile-issue-first.sh` all exited early. The predicate now resolves the
  workspace's tracker via `spec/PRODUCT.md`'s optional `workspace.path` local
  checkout, and where no checkout is declared it **degrades to inject** per
  `lib/scope.sh`'s own fail-open contract - a needless nudge is recoverable, a
  silently-absent gate is not. New helper `steer_workspace_path` reads the
  pointer, scoped to the `workspace:` block so an unrelated `path:` can't be
  mistaken for it. The single-repo path is byte-identical: no local tracker and
  no `PRODUCT.md` still proves the rule out of scope.
- **Fixed:** rule `35-issue-tracker` told a polyrepo member to create the one
  file the topology forbids it to have. The rule is `inject-when=code-project`,
  so it injects in a member, and instructed "if missing, ask and create it from
  the bundled template" of `spec/tracker.md` - while `POLYREPO.md` and
  `spec/PRODUCT.md` both say not to add product-level files to a member, because
  that recreates the split-brain spine the topology exists to prevent. The rule
  now carries the member exception inline: resolve the tracker at the workspace,
  never create a local copy.
- **Fixed:** new content in this release cited a **rule `21-polyrepo` that does
  not exist** (nothing released ever carried the citation - both surfaces are new
  this cycle). `skills/reference/COVERAGE.md` would have told a consumer session
  the polyrepo topic "backs the scoped rule `21-polyrepo`", and `lib/scope.sh`'s
  `polyrepo` predicate comment described that rule's text as if it shipped - while the
  actual decision, recorded in this release, is that the topology is deliberately
  **not** an always-on rule (it is delivered by `orient-session.sh` plus
  `/steer:reference polyrepo`, so a single-repo product pays zero bytes). Both now
  state the real design, and the predicate comment says plainly that no rule
  carries `inject-when=polyrepo` so the token can't be mistaken for evidence of
  one again.

- **Changed:** the always-on `rules/*.md` ratchet ceiling is raised once, 62,500 ->
  65,200 bytes (`check_context_budget.py`). The ratchet had drifted to **32 bytes**
  of headroom, so rule `61-gate-prompts` could only be added by compressing
  unrelated gate rules - and that trade deleted ~1 KB of rationale prose (rules 00,
  30, 31, 36, 45, 50, 60, 62, 95, 99) that existed nowhere else in the repo. Those
  compressions are **reverted**, except one line of rule 30 later retrimmed to help
  pay for the polyrepo block; the ceiling is re-armed at the measured
  total plus ~1%. Unlike `SKILL_BODY_MAX_BYTES`, which is derived from Claude Code's
  compaction re-attach behaviour and cannot move, this number is policy - so the
  raise carries its reason in the gate script, and the default answer to "it doesn't
  fit" remains *trade prose out first* (relocate rationale to
  `templates/reference/*`, or deliver a scoped rule via a hook as polyrepo does).
  `RULES_TOTAL_TARGET_BYTES` deliberately stays at 62,500, below the ceiling, so the
  report keeps showing the gap as work to reclaim.

- **Added:** human authority gates are now **answerable in-session** instead of
  requiring an out-of-band field edit. A gate has always required the deciding
  *human*, never a particular channel - but there was no way to answer one from
  the session, so a `Proposed` ADR the author had already decided became the top
  blocker `/steer:next` resurfaced every time the repo was opened, and the
  workflow stalled on bookkeeping rather than judgement. New rule
  `61-gate-prompts` defines a single three-option prompt - **Approve · Reject ·
  Decide later** - offered at the three promptable gates: ADR
  `Proposed -> Accepted`, feature intent `draft -> approved`, and the
  `/steer:work --reviewed` plan sign-off. `Decide later` leaves every field
  untouched, so the change is strictly additive: no repo can end up more stuck
  than before.
- **Added:** `/steer:adr accept <n>` - the single writer of
  `Proposed -> Accepted`. It stamps `> Ratified by:` / `> Ratified at:` /
  `> Ratified via:` (in-session vs offline-review) and appends one
  `/spec/HISTORY.md` entry. Self-ratification is legitimate - a solo repo's
  author, decider and reviewer are the same person; the channel stamp is what
  keeps it auditable, since *unrecorded* self-ratification was the actual gap.
  Refuses on `Superseded`/`Deprecated`, idempotent on `Accepted`, and never runs
  on Claude's own initiative.
- **Added:** `/steer:reference gates` loads the full protocol
  (`templates/reference/GATES.md`): what the prompt does and does not change, the
  per-gate minimum the prompt must show, how the decision is recorded, the
  wrong-decider case, and the never-promptable boundary.
- **Changed:** the anti-rubber-stamp constraints are part of the contract, not
  advice. A gate prompt must carry the tradeoff - an ADR's rejected alternatives
  and negative consequences, an intent's acceptance criteria and locked scope, a
  plan's residual risk - and must never pre-select an option, infer approval from
  ambient agreement ("ok", "thanks", silence, sign-off on an earlier plan), or
  bundle two decisions into one answer. Preconditions still fire first: a failed
  blocking-question gate means the intent prompt is never shown.
- **Changed:** `/steer:next` and `NEXT-ACTIONS.md` no longer dead-end the two
  answerable gates on "no command" - they route to the skill that collects and
  records the answer. `/steer:next` stays read-only and never runs a prompt
  itself. **PR merge, deploy, real secrets, `/infra`, and protected-branch pushes
  remain command-less and are explicitly never promptable** - these gates became
  answerable, not removable.
- **Fixed:** an ADR created from the bundled template never surfaced as awaiting
  ratification. `templates/spec/adr.md` writes a blockquote `> Status: Proposed`,
  but `workspace-snapshot.sh` parsed only the bold-list form
  `- **Status:** Proposed`, so every template-created ADR reported `unknown` and
  dropped out of the Proposed-ADR sweep - the detection half of the stall above.
  Both header forms are now accepted, and an ADR still carrying the template's
  whole `Proposed | Accepted | ...` enum reports `unresolved-template` rather than
  being read as a real decision state.
- **Changed:** the **`markitdown` MCP server is retired** in favour of the
  on-demand `mise run convert:doc <file>` task. A plugin MCP server starts
  automatically whenever the plugin is enabled, so every session spawned a
  `uvx markitdown-mcp` subprocess to serve the one skill that needs it
  (`/steer:intake`) - including the overwhelming majority of sessions that never
  convert a document. `convert:doc` runs the same `markitdown` tool, and
  `/steer:intake` already treated it as its deterministic committable path, so
  **capability is unchanged** and only the always-on cost goes away. The
  converter ladder is now `convert:doc` -> native `Read` (text-bearing PDFs) ->
  manual floor. The VS Code Copilot mirror regenerates from the plugin
  `.mcp.json`, so it drops the server too. Migration `v3.23.0` clears a stale
  `markitdown` entry from a repo's `.mcp.json` / `.vscode/mcp.json`; until it
  runs the entry is harmless.
- **Changed:** rule `10-stack` now names the bundled **`context7`** MCP server as
  the way to satisfy its own "verify the current stable version in-session,
  never from training-data memory" instruction. context7 shipped with no skill
  or rule referencing it, so the one job it exists to do was never actually
  wired to it - it read as unexplained tool-surface cost. Offset within the
  always-on budget by dropping a duplicated editor-preference line that
  `CONVENTIONS.md` already carries in full, so the change paid for itself where
  it landed. (Across the whole release the rules payload still grows toward the
  ceiling - see the ratchet entry above for the current figure.)

- **Changed:** the living global architecture diagram moves from
  `spec/design/architecture.md` to **`spec/design/architecture-diagram.md`**. It
  shared a basename with the root `ARCHITECTURE.md` that links to it, differing
  only by case and path - two files called "architecture" at two altitudes read
  as a duplicate or a half-finished move - and it collided with the Tier 2
  LikeC4 *model folder* `spec/design/architecture/` sitting beside it. The three
  artifacts are now legible by name: model folder `architecture/` -> rendered
  diagram `architecture-diagram.md` -> narrative `ARCHITECTURE.md`. The
  root/`spec` **split is unchanged** - `ARCHITECTURE.md` stays at the repo root
  as the as-built system model, narrative and tables only, still linking rather
  than inlining. Bundled template renamed to
  `templates/spec/design-architecture-diagram.md`; the LikeC4 model folder and
  the `diagrams:render` paths are untouched. A **`MIGRATIONS.md` v3.23.0 entry**
  carries the `git mv` plus the enumerated in-file token rewrite, so
  `/steer:sync` moves the file in already-bootstrapped repos with history
  following it.
- **Fixed:** the root-tidiness rule (`22-housekeeping`) omitted `ARCHITECTURE.md`
  from the root allowlist, so the one rule that decides what may sit at the repo
  root read it as a stray - while `20-layout`, `32-living-docs`,
  `50-definition-of-done`, `52-deployment`, `55-drift-gates` and the scaffold all
  mandate it there. It is now in the allowlist. The always-on payload was then 3
  bytes under its ceiling, so the addition is paid for in place: `20-layout` and
  `32-living-docs` lose a few redundant words in the same sentences, with no
  change of meaning and without itself raising the ceiling (the separate ratchet
  entry above raises it for the release as a whole).
- **Changed:** the *why* behind the root-vs-`/spec` split is now stated where a
  reader hits it instead of only in the reference topic - the scaffold
  `ARCHITECTURE.md` explains that it is the **as-built** model while `/spec`
  holds **intent** (and that keeping them apart is what lets `/steer:audit spec`
  compare them), and `ARCHITECTURE-DIAGRAMS.md` explains the naming. The
  design-export lifecycle no longer tells a shipped product to delete the folder
  holding its living architecture diagram.
- **Fixed:** a long-running skill no longer loses its **guardrails at
  compaction**. Claude Code re-attaches an invoked skill after auto-compaction
  but keeps only the **first 5,000 tokens** of it, and nine skill bodies had
  grown past that - `issues`, `audit`, `work`, `sync`, `tracker-sync`, `init`,
  `build`, `intake` (18,589 B) and `questions` (17,787 B). What fell past the cut was precisely the standing safety content:
  `/steer:work` lost its **Guardrails** (including *the merge is the human
  gate*), `/steer:issues` lost **Guardrails + Coupling rules**, `/steer:audit`
  lost its **read-only output contract** and `all` mode. Because compaction only
  fires on long runs, the protections disappeared exactly when a run had gone on
  long enough to need them. Two fixes, applied together: every skill now
  **front-loads** its guardrails, coupling rules, and output contracts near the
  top of `SKILL.md`; and per-mode/per-phase procedure moved into sibling files
  the dispatcher reads **just-in-time** for the one path it is executing (a tool
  result, so it never competes for the re-attach budget). No instruction was
  dropped - total always-resident skill prose fell roughly a quarter against
  3.22.0. The largest remaining body is `work`, still around 90% of the
  17,500 B cap (`check_context_budget.py --report` for the live figure), so the
  headroom this bought is real but thin: the next substantial skill body still
  has to be factored, not appended.
- **Added:** `check_context_budget.py` now gates a third always-on surface - a
  **per-skill `SKILL.md` body ceiling** of 17,500 bytes (the 5,000-token
  compaction cap at a pessimistic 3.5 B/token). Unlike the rules and listing
  ratchets this is a hard ceiling derived from harness behaviour, not a
  baseline: it does not move down as bodies shrink, and it must not be raised to
  fit new prose. `--report` gained a largest-body row and a per-skill
  percentage-of-cap table for release PRs.
- **Fixed:** `check_fixtures.py`'s workflow-authority check scanned only
  `SKILL.md`, so factoring a skill body across sibling files could relocate the
  `draft->approved` transition-owner marker out of view. Authority is a property
  of the *skill*, so it now scans the whole skill directory - as
  `check_standards.py`'s script-grant check already did.
- **Fixed:** hooks now judge **the repo being acted on**, not the session `cwd`.
  With a git repo nested inside another work tree - a vendored or gitignored
  clone, a `tools/` checkout, a polyrepo member cloned inside its workspace - the
  upward `.git` walk from `cwd` stopped at the *outer* repo while the tool wrote
  to the *inner* one, so delivery mode, profile, graduation signals and tracker
  were all read off the wrong repository. The trunk-push gate was the sharp edge,
  wrong in both directions: it asked about a `pr-flow` push that is autonomous,
  and - the dangerous one - stayed **silent** on a direct-to-`main` push into a
  `solo-trunk` repo that had outgrown pre-MVP. `steer_action_root` resolves from
  the acted-on path (`tool_input.file_path` for editor writes, the `-C <dir>`
  target for git), and `steer_git_c_target` extracts the target the push matcher
  already parsed and then discarded. Wired into `check-bash-actions`,
  `check-write-nudges`, `check-version-pins` and `format-on-write`. A file that
  does not exist yet resolves via its nearest existing ancestor; no path or an
  unresolvable one falls back to `cwd`, so the single-repo case is unchanged.
  `cd <dir> && git push` is still `cwd`-resolved - only `-C` names its target.

- **Fixed:** a PR no longer emits a closing keyword that cannot close anything.
  GitHub honours `Closes #N` only within one repository, so when
  `/spec/tracker.md` declares a `repository:` other than the code repo - a team
  centralizing issues in a tracker repo, or a polyrepo member - every merge left
  its issue open, silently, and `/steer:work` never advanced the lifecycle state
  because it reads the merged PR as the transition evidence. `/steer:work` now
  compares the declared tracker against `gh repo view --json nameWithOwner` and,
  **only on proven mismatch**, writes `Refs owner/repo#N` and closes explicitly
  via `/steer:tracker-sync close`. Any unreadable value keeps the same-repo
  `Closes #N` path byte-identical. The bundled PR template and `ISSUE-WORKFLOW.md`
  carry the matching note.
- **Added:** `steer_tracker_repo` in `lib/scope.sh` reads the declared tracker
  repository, treating an unresolved `[owner/repository]` placeholder, an empty
  value, and a missing file alike as absent. There is deliberately no companion
  helper deriving the repo's own slug from the git remote: a
  `url.<base>.insteadOf` rewrite, GitHub Enterprise, or a remote not named
  `origin` each defeat a host-based parser, and every such failure would fail
  *closed* - restoring the silent bug in the environments hardest to debug.

- **Added:** polyrepo spine unification - a product may now span several repos
  without fragmenting its `/spec`. A **workspace** repo (`spec/workspace.yml`,
  new `workspace` profile) hosts the product spine and owns no code; **member**
  repos carry `spec/PRODUCT.md` pointing at it, plus their own ADRs,
  `ARCHITECTURE.md` and code. Both markers live under `spec/` - the manifest is
  product-level truth, so it belongs with the spine rather than as steer's only
  unnamespaced root file (and one rename from moon's `.moon/workspace.yml`). All of `spec/features/**` lives in the workspace, so a feature
  spanning repos has exactly one `intent.md` instead of none or several.
- **Added:** `lib/scope.sh` gains `steer_polyrepo_role` and three inject-when
  predicates - `polyrepo` (either role), `has-workspace-manifest`, and
  `has-product-pointer`. `orient-session.sh` uses the role to emit a short,
  role-specific SessionStart note in a polyrepo repo. Deliberately **not** an
  always-on rule: the ruleset is capped on its on-disk total, which every
  consumer pays even for a rule scoped to a minority of repos - so a single-repo
  product pays **zero** bytes for this feature, in the rules payload and at
  SessionStart alike.
- **Added:** `/steer:reference polyrepo` (`templates/reference/POLYREPO.md`) -
  the topology in full: role split, artifact homes, resolving the spine from a
  member, honest report scope, and what does and does not cross the repo edge
  (sub-issues and Projects v2 do; milestones, closing keywords, drift gates and
  CI do not). It leads by recommending a monorepo whenever the split is not
  externally mandated.
- **Fixed:** `steer_spine_state` no longer reports a polyrepo member as
  `damaged`. A member's spine is partial by design, so requiring the
  product-level files sent `/steer:setup` into a permanent repair loop and would
  have had `/steer:sync` reinstall the very files the topology de-duplicates -
  recreating the split-brain spine. Members are now validated against
  `PRODUCT.md` alone; a genuinely incomplete single-repo spine still reports
  `damaged`.
- **Changed:** `/steer:setup`, `/steer:init`, `/steer:next`, `/steer:status` and
  `/steer:audit` are topology-aware. Reports must now name the members they
  covered and flag any they could reach neither locally nor over the GitHub
  gateway as **uncovered**, so a fraction of a product is never presented as the
  whole.
- **Added:** polyrepo **local runtime** for the `workspace` profile - one
  `mise run dev` boots the whole product. The profile now carries its own
  `mise.toml` (member `ws:*` tasks; the mise `[settings] monorepo_root` +
  `[monorepo]` blocks ship commented, to be enabled with `config_roots` listed
  explicitly and `lockfile = false` once members are cloned), a `compose.yaml`
  that declares no services and `include:`s each member's file, a `.gitignore`
  fragment for the member checkouts and the generated `*.code-workspace`, and
  `scripts/ws.sh`. Members are **git-ignored clones, not submodules**: nothing
  pins a SHA, so a member commit never dirties the workspace and detached-HEAD
  work loss is off the table. The workspace keeps `scripts/worktree-env.sh`,
  which is what gives its aggregated stack a Compose project name distinct from
  every member's standalone one.
- **Added:** `mise run ws:clone` / `ws:sync` / `ws:status` / `ws:code` / `ws:list`
  in a workspace repo, backed by the shipped `scripts/ws.sh` - so they work for a
  teammate with no Claude Code, the same reason the version-pin scripts are
  committed copies. `spec/workspace.yml` is the single source of truth for the
  clone paths, the `include:` list, the `.gitignore` lines and
  `[monorepo].config_roots`; `ws:status` reports where the `include:` list and
  the `.gitignore` lines have drifted from it (the commented `config_roots`
  block is not machine-checked).
  `ws:sync` is fetch + fast-forward **only** - it refuses a dirty tree, a detached
  HEAD, a branch other than the declared one, or a divergence, and one unreachable
  remote never aborts the sweep.
- **Changed:** `/steer:work` resolves the spine from `spec/PRODUCT.md` before
  reading the tracker or a feature's specs. Previously a member repo had no local
  `spec/tracker.md` and no `spec/features/**`, so the skill stopped at its first
  precondition or read a missing `intent.md` as "unspecified" - the one failure
  the workspace topology exists to prevent. In a member the closing-ref mismatch
  is now treated as structural rather than incidental: always
  `Refs owner/repo#N` + an explicit close.
- **Changed:** `/steer:issues`, `/steer:protect` and `/steer:roadmap` are
  topology-aware. `issues` reads the tracker from the workspace and states which
  edges cross repos (sub-issues do, closing keywords do not). `protect` names the
  sibling repos still unprotected instead of letting a one-repo verdict read as
  product-wide, and says plainly that org-level rulesets need GitHub Team or
  Enterprise. `roadmap` moves the release axis off Milestones - which cannot span
  repositories - onto a Project iteration/single-select field, recorded as the one
  named exception to its native-attributes-only guardrail.
- **Changed:** `/steer:adopt` handles one product spread across several existing
  repos: recommend a monorepo out loud first, then bootstrap the workspace before
  any member, and install `spec/PRODUCT.md` in a member *instead of* a full spine.
  Reverse-engineering a complete spine into each repo was the one way adoption
  could manufacture the split-brain the topology removes.
- **Changed:** `/steer:sync` reconciles the workspace flavor of `mise.toml`,
  `compose.yaml` and `scripts/ws.sh` (a workspace bootstrapped before those
  shipped is missing them, not opted out) and never regenerates the resolved
  `include:` list, member `.gitignore` lines or `config_roots` - those are derived
  from a manifest the team owns.
- **Fixed:** `scripts/scan-invocations.sh` is reformatted to satisfy `shfmt`
  (one brace-placement nit). Formatting only, no behavior change - the script
  sat in a blind spot where the repo's pre-commit hook hard-gated `shfmt` but
  `mise run shell` treated it as advisory, so the drift could only surface as a
  rejected commit.
- **Changed:** the bundled CI workflow template refreshes two pins -
  `actions/setup-node` `v6` -> `v7` (the action moved to ESM and dropped a dummy
  `NODE_AUTH_TOKEN` export; neither affects the advisory `ai-slop` job's
  `node-version` usage) and `aislop` `0.12.1` -> `0.14.0` (same
  `scan . --sarif` interface). The third pin from the same change,
  `@google/design.md@0.3.0`, is recorded in the pinning entry below.
- **Fixed:** every tool the bundled CI workflow template runs through `npx`/`uvx`
  is now version-pinned - `@google/design.md@0.3.0` in the DESIGN.md lint step,
  plus `yamllint@1.38.0`, `ansible-lint@26.6.0`, and `diff-cover@10.4.1`. Each
  previously resolved to whatever was latest at run time, so an upstream release
  could turn a green CI red on an unrelated PR, and every run executed
  unreviewed code. The `diff-cover` case mattered most: that gate can **fail** a
  PR on changed-line coverage, so a floating version could silently move the
  bar. Dependabot cannot see versions embedded in a `run:` block, so these are
  bumped deliberately.

## 3.22.0

- **Plan-mode gate for Medium+ changes.** `rules/80-change-size` now instructs
  starting Medium and larger changes in plan mode (or presenting the plan for
  approval on harnesses without one), so the approach is reviewed while it is
  still cheap to change. Adopted from community Claude Code best practice.
- **Vertical-slice delivery pattern.** `rules/85-practices` gains a baseline
  bullet: deliver a thin end-to-end slice (schema -> service -> UI) per change
  rather than one horizontal layer at a time, so every merge leaves the
  product working and demoable.
- **Concrete context-hygiene heuristics.** The fallback-nudge section of
  `templates/reference/CONTEXT-HYGIENE.md` now includes the community rules of
  thumb to pass along when recommending user action: ~40% context fill as the
  degradation onset, rewind-over-correct, a guided `/compact` with a verbatim
  focus hint, and fresh-session-per-new-task seeded with the pre-composed
  hand-off.
- **CLAUDE.md size budget in the scaffold.** The bundled product `CLAUDE.md`
  template now states a leanness budget (stay under ~200 lines) and routes
  outgrown sections to `/spec/**` / `ARCHITECTURE.md`, keeping the always-on
  file from bloating over a product's life.
- **`format-on-write` PostToolUse hook.** New hook formats the single file a
  Write/Edit just touched with the repo's own formatter - biome when a root
  `biome.json`/`biome.jsonc` exists, ruff when a root `pyproject.toml` does -
  killing the formatting-only CI round-trip. Config-gated and fail-safe
  (activates only when the repo already carries the formatter's config - a root
  `biome.json`/`biome.jsonc`, or a root `pyproject.toml` - and the binary is on
  PATH; otherwise a silent no-op), never a tree sweep, always fail-open, and
  exempt in the plugin's own source repo. Claude-only: Copilot ports only
  blocking PreToolUse gates, and this hook has no decision to influence.

## 3.21.0

- **Copilot parity: generate the last two hand-maintained mirrors.** Closes the
  generate-vs-gate asymmetry from the previous change - the MCP and hook mirrors
  had drift gates but no generators, so a human still hand-edited two files per
  change. Added `gen_copilot_mcp.py` (renders `vscode/mcp.json` from `.mcp.json`,
  translating the auth placeholder via an `AUTH_INPUTS` map), `gen_copilot_hooks.py`
  (renders `copilot-hooks.json` from `hooks.json` - the ported subset declared in a
  `COPILOT_HOOKS` table, reshaped into Copilot's flat schema with
  `STEER_HOOK_TARGET=copilot` + fail-open `|| true`; emitted as strict JSON since
  the Copilot CLI hook parser isn't documented to accept JSONC), and
  `gen_copilot_manifests.py` (stamps the Copilot plugin + marketplace manifest
  versions from the source `plugin.json`). All three join `mise run gen:copilot`,
  and `check_copilot_mcp.py` / `check_copilot_hooks.py` are now byte-equality drift
  gates like the instructions/prompts/agents gates. No Copilot artifact is
  hand-maintained anymore. The regenerated `vscode/mcp.json` carries a
  generated-do-not-edit header and canonical formatting; consumers install it via
  `/steer:init` unchanged.
- **Copilot parity: symmetry meta-gate.** Added `check_copilot_symmetry.py`
  (in `plugin-check`) asserting every `scripts/gen_copilot_*.py` is wired into the
  `gen:copilot` task and every `scripts/check_copilot_*.py` into `plugin-check`, so
  a future Copilot mirror can't reintroduce parallel hand-editing by shipping
  without a generator or gate. Concept doc + AUTHORING matrix updated.
- **Environments pointer in the app guide.** Added an **"Environments"**
  subsection to the `app-docs.md` operational runbook - a small
  `environment | URL | health check | notes` table for the deployed surfaces,
  with an explicit non-secret guardrail (public URLs, health endpoints, and
  dashboard links only; connection strings and credentials stay in SSM /
  Secrets Manager per the secrets rule, with just the variable name in
  `.env.example`). Follows the file's own index-splits-when-it-grows idiom
  (graduates to `spec/app/environments.md`) and points to `infra/README.md`
  for deploy/promotion mechanics - so there's now a sanctioned home for
  dev/qa/prod URLs without inviting secrets into the repo.
- **Copilot parity: drift gates for the last two hand-maintained mirrors.** The
  MCP and hook surfaces were the only Copilot dimensions without a build-time
  sync gate (instructions, prompts, and agents already have one each). Added
  `check_copilot_mcp.py` - the VS Code `vscode/mcp.json` scaffold must expose the
  same server set and configs as the plugin's `.mcp.json` (only the auth
  placeholder may differ) - and `check_copilot_hooks.py` - every script the
  Copilot `copilot-hooks.json` invokes must exist and be wired into `hooks.json`,
  with `STEER_HOOK_TARGET=copilot` and fail-open `|| true`. Both run in
  `plugin-check`, so adding an MCP server or renaming a hook script on the Claude
  side can no longer silently leave the Copilot side behind. Concept doc updated.
- **Brevity pass on the always-on rules.** Strengthened `87-output-discipline`
  from two bullets to four - keep responses tight, comments the exception, write
  the least code that does the job, and keep durable prose (specs, ADRs, PR
  descriptions, docs, the standards themselves) lean - so the discipline now
  covers all three surfaces steer writes into: chat, code, and committed prose.
  Added an early **"Be concise by default"** line to the `00-router` preamble so
  the register is set from the first-injected rule. Trimmed padding from
  `00`, `05`, `10`, `26`, `30`, `52`, and `90` to stay within the always-on
  context budget; no directive, gate, or cross-reference changed. Moved the
  mise PATH-shadowing rationale from `15-commands` into `CONVENTIONS.md` ->
  Toolchain (the rule keeps the diagnostics + `/steer:doctor` pointer) and
  compressed `10-stack`'s allow-pin remedy detail (the hook's denial message
  carries it). Copilot instructions regenerated from the rules.
- **Misrouting feedback invite in `/steer:next` and `/steer:help`.** Both now
  end their readout/menu with one line inviting the user to flag a misrouted
  ask, reported upstream via `/steer:report` so the routing-eval fixtures grow
  from real failures (PLAN.md Phase 4 close-out).

## 3.20.0

- **Spec rigor (Phase 3).** Three additions adopted from the Spec Kit
  comparison:
  - **`/steer:spec clarify <id>`** - a structured de-ambiguation sweep run
    before intent approval (step 4 of the default flow, also on demand):
    interrogates the draft against the classic gap classes (edge cases, error
    paths, permissions, data lifecycle, non-functional constraints,
    out-of-scope boundary) and converts every real gap into a structured
    `Q-NNN` open question - never loose prose, never an invented answer.
  - **Cross-artifact analyze checks in `validate`** - a pre-implementation
    consistency pass (all warnings): acceptance criteria with no contract
    behavior, contract behaviors no criterion asks for, tracker scope the
    intent doesn't carry, and criteria failing the quality bar.
  - **`## Acceptance criteria` section in the intent template** - a canonical
    home (previously criteria had nowhere structured to land) with the
    testable / observable / bounded quality bar that `validate` warns
    against.

- **Progressive disclosure (Phase 2).** Three usability changes for new users:
  - **Lite mode** - `/steer:spec` now runs spec-only on an unmanaged repo (no
    bootstrap required): the feature intent drafts under `spec/features/<id>/`
    with no toolchain or scaffold, and `/steer:setup` is surfaced as the
    follow-up instead of the precondition. The router's bootstrap-precedence
    rule carries the exception; feature CODE still requires the bootstrap
    first.
  - **Onboarding card** - the unmanaged-repo SessionStart notice is rewritten
    as a compact plain-language orientation ("you can just say what you
    want"), leading with the three things a new user can say - think an idea
    through (lite mode), build an app, set the repo up - instead of a wall of
    bootstrap prose (~25% shorter).
  - **Tiered `/steer:help`** - the menu leads with the six essentials (setup,
    spec, build, work, next, status) and folds the remaining front doors under
    journey groups, so a new user sees six lines, not twenty. Still rendered
    from the live router table.

- **Always-on context cut, pass 2.** The next tier of rules
  (`53-autonomous-loops`, `26-context-hygiene`, `88-artifacts`, `20-layout`,
  `24-worktrees`, `22-housekeeping`, `85-practices`, `32-living-docs`) is
  trimmed to imperatives - rules injection drops to 62,058 bytes (69,335
  before Phase 1) with every gate, constraint, and cross-reference preserved;
  the context-budget ratchet re-arms at 62,500. Copilot instructions
  regenerated from the same sources.

- **Always-on context cut (Phase 1, pass 1).** The skill-listing routing
  surface (frontmatter `description` + `when_to_use`) drops 39% (17,950 ->
  10,867 chars) - 18 skills rewritten to purpose + primary trigger, with
  dropped scope-boundary prose moved into the skill bodies (loaded only on
  invocation). The heaviest always-on rules (`00-router`, `45-commit-autonomy`,
  `30-spec-workflow`, `10-stack`, `36-issue-first`) are trimmed to their
  imperatives (rules injection 69,335 -> 65,508 bytes) with no behavioral
  change - every gate, mode, and cross-reference is preserved; routing
  vocabulary is pinned by the new routing-fixture net. Copilot artifacts
  regenerated from the same sources.
- **SessionStart hook consolidation.** The five startup/resume session checks
  (template drift, open questions, unmanaged repo, fault surfacing,
  graduation) now run through one `session-checks.sh` orchestrator - a single
  hooks.json registration instead of five, cutting per-hook harness overhead
  at every session start. The individual check scripts are unchanged and stay
  individually testable; the orchestrator only sequences them
  (failure-isolated, registration order, always exit 0).
- **One-shot workspace snapshot for `/steer:next`.** New read-only
  `scripts/workspace-snapshot.sh` gathers every local reconstruction dimension
  (git state, spine + version drift, feature statuses, open questions with
  placeholder seeds excluded, Proposed ADRs, work claims, build/adoption
  markers, declared tracker system) in a single call, replacing the
  call-by-call cold sweep; `/steer:next` starts from it and fetches only the
  live dimensions (PR/CI via `gh`, issue state via `/steer:tracker-sync`)
  separately, batched with minimal output. Falls back to the manual sweep if
  the helper is unavailable.

## 3.19.0

- **GitHub Copilot parity: custom agents, path-scoped instructions, VS Code MCP,
  and cloud coding-agent setup.** Brings the Copilot/VS Code surface up to the
  current Copilot feature set so it is usable like Claude Code, all from the same
  single sources of truth with build-time drift gates:
  - **Custom agents** - steer's `agents/` subagents now port to
    `.github/agents/*.agent.md` (the format formerly called custom chat modes),
    selectable in the Copilot Chat agent picker. Ships `steer-reviewer` (read-only;
    Claude `Read`/`Grep`/`Glob` mapped to Copilot `codebase`/`search`).
    New `gen_copilot_agents.py` + `check_copilot_agents.py`.
  - **Path-scoped instructions** - genuinely area-specific rules (currently the
    infra/IaC stack rule) are emitted as `.github/instructions/*.instructions.md`
    with an `applyTo` glob and **excluded** from the flat `copilot-instructions.md`
    (no double-load) - the Copilot analog of the SessionStart hook's `inject-when`
    trait gating. `gen_copilot_instructions.py` / `check_copilot_instructions.py`
    extended to emit + gate them.
  - **MCP in VS Code** - the scaffold now ships `.vscode/mcp.json` (VS Code
    `servers` schema) mirroring the plugin's Claude-Code MCP servers (GitHub for
    `/steer:tracker-sync`, markitdown, context7), since Copilot/VS Code does not
    read the plugin's `.mcp.json`.
  - **Cloud coding agent** - opt-in `templates/github/workflows/copilot-setup-steps.yml`
    boots the mise toolchain + `dev:setup` so GitHub's Copilot coding agent runs
    steer repos under the pinned versions; it reads the same instructions and opens
    draft PRs (human merge gate intact, fits the autonomous-loop rules).
  - **Prompt-file capsules** improved - reframed to drive the workflow in Copilot
    (not "Claude-only"), cross-references rewritten `/steer:x` -> `/steer-x`, and
    review-gated skills point at the `steer-reviewer` agent.
  - Wires the new generators/gates into `mise run gen:copilot` and `plugin-check`,
    maps the new install paths in the scaffold `MANIFEST.md`, updates `/steer:init`
    and the Copilot-support docs.

- **Baseline rule: keep non-ASCII typographic characters out of code and values.**
  Adds an always-on baseline pattern (rule `85-practices`, mirrored in the
  `/steer:reference conventions` full prose as a matched pattern + anti-pattern):
  em/en dashes, arrows, smart quotes, ellipsis, and non-breaking spaces belong in
  prose and docs but must never land in code, identifiers, config keys/values, or
  any string bound for an external API or system - use the ASCII equivalent, and
  ASCII-clean text when copying it into code or a value. Closes the gap behind a
  self-reported failure where a `->` mirrored into a Terraform `role_description`
  broke `aws_iam_role` creation (AWS IAM's `description` permits only ASCII plus
  Latin-1). Also ASCII-cleans the non-ASCII characters that remained inside the
  conventions reference's own fenced code examples (arrows and em-dashes in TOML
  comments) so those examples model the rule. (#373)

## 3.18.0

- **New `/steer:status` front door renders a client-facing progress report.**
  Answers "what's the status?" / "what did we ship this week?" with a
  time-boxed, cross-spine snapshot - what shipped this period, what's in
  progress, what needs the client's input, and what's next - as a shareable
  Claude Code Artifact with a Markdown fallback, in plain product language
  (rule `05`). It is the periodic, whole-spine counterpart to `/steer:explain`
  (one feature) and `/steer:roadmap` (the forward timeline). A thin
  orchestrator + presentation layer: it reads closed issues and milestone
  progress through `/steer:tracker-sync` (MCP -> `gh` -> manual floor, degrading
  to spec-only sections on a non-GitHub tracker) and reads open blocking
  questions and feature `Status:` from `/spec`, then renders by the shared
  Artifact discipline (rule `88-artifacts`). Read-only and derived - it disallows
  `Edit`, `NotebookEdit`, and `EnterWorktree` (so, tool-enforced, it cannot mutate
  a repo file, branch, or worktree) and holds no tracker-write grant, keeping only
  `Write` for a temp-dir artifact; unlike `/steer:explain` it keeps `Bash`, because -
  like `/steer:roadmap` - it reads the tracker (the `gh` read fallback runs
  through `Bash`), used for reads only. `/spec` and the tracker stay canonical; it
  never fabricates counts, dates, or status, never writes back, and is never
  auto-generated on a schedule. The period defaults to
  the last week (`this-week`); `since <date>` and `milestone [<name>]` scope it
  otherwise. "Shipped" is sourced from closed issues + milestone completion, not
  `git log`, so a non-technical reader sees completed outcomes rather than
  commit noise. The "needs your input" section counts open `owner: product`
  blocking questions and routes the client to `/steer:questions bundle` to
  answer them.

## 3.17.0

- **The PO clarification loop's shared contract now lives in one reference.**
  The outbound->inbound contract `/steer:questions bundle` and `/steer:intake
  clarify` each restated in full - the machine-keyed `[<feature-id>] Q-NNN`
  return-document format, stale/unknown-key handling, the inbound segmentation
  rule, and the three-bucket worklist with its durability rules and the
  intake-routes / questions-folds ownership split - moved into a new
  `templates/reference/CLARIFICATION-LOOP.md`; both skills now defer to it
  (the cost guardrail stays canonical in `/steer:questions` step 4). The
  pre-1.25.0 `SPEC-QUESTIONS.md` heal became a proper v1.25.0 entry in
  `templates/reference/MIGRATIONS.md` - so `/steer:sync` now applies it too -
  with `/steer:questions` keeping a one-paragraph pointer as its pre-sweep
  hard gate, and the fillable-page mechanics `/steer:questions bundle`
  restated (copy-out floor detail, sandbox-grant caveats, the fillable
  Markdown-fallback shape) were folded into
  `templates/reference/ARTIFACTS.md`. Contracts, gates, and read-only
  invariants are unchanged; the prose has one home.
- **The trunk-push graduation gate now asks once per session, not on every
  push.** In a solo-trunk repo with a standing graduation signal, the first
  `git push` of a session still surfaces the permission ask pointing at
  `/steer:protect`; repeat pushes in the same session downgrade to a
  non-blocking reminder (never silent, and it tells the model not to retry a
  declined push). Previously every push re-asked, which stalled autonomous
  runs (`/steer:loop`, headless sessions) on a prompt nobody was watching. On
  the Copilot CLI (whose hook envelope carries decisions only) repeats are
  silent after the first flat ask.
- **Internal hook cleanups (no behavior change).** `check-open-questions.sh`'s
  two near-duplicate awk block parsers collapse into one `parse_questions`
  pass that emits per-question records the counting and staleness passes
  classify - one parser to maintain instead of two that could drift - and the
  `days_from_civil` date math (previously inlined twice) is hoisted to
  `lib/lifecycle.sh` as a shared awk source. New `steer_json_safe` helper in
  `lib/json.sh` replaces the five copy-pasted JSON-sanitization pipelines
  across the point-of-action hooks. All 369 hook fixtures pass unchanged.
- **`00-router` trimmed ~16%** - the largest always-on rule (injected every
  session *and* re-injected on every compaction). The clarify bullet folds into
  announce-then-act, the human-gate and bootstrap-precedence bullets compress
  onto their owning rules (Commit autonomy, Spec workflow), the intent table
  keeps all 15 rows with tighter wording, and the stack-version verification
  note moves into the `code-project`-scoped `10-stack` rule where it applies.
  Routing behavior is unchanged.
- **Cross-skill prose consolidation (simplification pass, part 1).** The
  priority-floor table + PO-seeding rule moved from `/steer:issues` into
  `ISSUE-SCHEMA.md` -> *Native issue fields* (which already owned the
  escalate-only guard, ledger provenance, and the Projects-v2 trap) - the skill
  now applies the floor instead of restating it. `/steer:work` stops re-deriving
  the two-state delivery model (rule 45 is the canonical statement; the skill
  keeps only its own branch/marker/PR substitutions) and its merge-gate
  guardrail is stated once. `/steer:init`'s legacy-template-fork procedure
  (Path A) moved to a new reference `LEGACY-TEMPLATE-FORK.md`; the skill keeps
  detection + a pointer. The `mise.lock` pin procedure - previously restated in
  full in init (twice), adopt, build, and doctor - now lives only in
  `CONVENTIONS.md` -> "Toolchain: `latest` in config, pinned in the lockfile",
  with each skill citing it (init also keeps its Node `packageManager`
  resolution step). `/steer:init` and `/steer:sync` also stop restating the
  spine-state routing table ("already initialized / damaged / foreign") and
  defer to `/steer:setup`'s canonical version. No behavior, gate, or invariant
  changed - every rule now has exactly one home.
- **`/steer:audit` slimmed onto its reference files (simplification pass,
  part 2).** The nine-dimension code-audit catalogue moved to a new reference
  `AUDIT-DIMENSIONS.md` (the skill keeps an inline one-line-per-dimension index
  + pointer); the audit/drift reconciliation lifecycle (finding-key vs evidence
  identities, per-finding transition rules, `audit-id` immutability) now lives
  canonically in `ISSUE-WORKFLOW.md` -> *Audit & drift* with the skill carrying
  the one-paragraph summary (inverting the previous arrangement); the two
  "relationship" sections collapsed to terse Boundaries notes keeping only the
  operative delegations; and the dashboard / drift-board rendering paragraphs
  defer their mechanics to rule `88-artifacts` / `/steer:reference artifacts`.
  No behavior, gate, or invariant changed - every rule kept exactly one home.
- **Four more always-on rules now carry `inject-when=code-project` scopes**
  (`35-issue-tracker`, `62-hotfix`, `75-compliance`, `90-design-sources`), so a
  knowledge-work folder (the Cowork product-owner case) no longer receives
  tracker-integration, hotfix-lane, delivery-compliance, or design-source rules
  it cannot act on - consistent with the existing scoping of `36-issue-first`
  and the code-loop rules. Code repos are unchanged (the `code-project`
  predicate always injects there); this trims the knowledge-mode ruleset only.
- **The four per-call PreToolUse point-of-action hooks merged into two, halving
  hot-path hook overhead.** `check-trunk-push.sh` + `check-issue-create-contract.sh`
  became `check-bash-actions.sh` (one process per Bash call instead of two, one
  stdin read + JSON field extraction; the trunk-push gate takes precedence in
  the rare compound command that both pushes and creates an issue), and
  `check-code-before-spec.sh` + `check-issue-before-mutation.sh` became
  `check-write-nudges.sh` (one process per editor write; shared root
  resolution + path classification; both dimensions' messages emit together
  when due on the same write). Behavior, cadence markers, exemptions, and the
  Copilot dual-target wiring are unchanged; docs and the Copilot hook manifest
  track the new names.
- **Claude Artifacts are now a first-class, codified deliverable.** The
  discipline for producing a shareable, hosted claude.ai page - previously
  restated inline in `/steer:explain` and `/steer:questions bundle` - is now a
  single source of truth: a new reference `templates/reference/ARTIFACTS.md`
  (loaded via **`/steer:reference artifacts`**) and a lean always-on rule
  **`88-artifacts`**. It covers when an Artifact is the right output vs. when it
  is not, the derived-view discipline (render canonical state, never fabricate a
  value or advance a marker past the source, never persist the page URL), the
  temp-only write invariant, the CSP-driven inline rendering mechanics (load
  `artifact-design` first and `dataviz` for charts; no external hosts), the
  fillable-page copy-out floor, and the inline-Markdown fallback. `explain` and
  `questions bundle` now defer their mechanics to this reference instead of each
  restating them.
- **Three more skills now render shareable Artifacts** (each an on-demand offer
  with a Markdown fallback, derived and temp-only per rule `88`):
  `/steer:audit` publishes its code-health report as a dimension-tiled findings
  dashboard and its spec-drift report as a verdict-chipped drift board (both
  post-confirmation, honoring the skill's read-only-during-run guarantee);
  `/steer:roadmap` offers a shareable release-timeline preview of the milestoned
  work-set; `/steer:help` offers a browsable visual capability menu alongside
  its inline list. `help`'s frontmatter drops `Write` from `disallowed-tools`
  (its one permitted write is the temp HTML, matching `explain`).
- Wired the new `artifacts` reference topic through every enumeration of the
  reference set (the `reference` skill, rule `00-router`, the `standards` skill,
  and the scaffold `CLAUDE.md`), and regenerated the Copilot mirror.
- **The Artifact discipline now carries a styling contract**: a page derives its
  look from the working repo's `DESIGN.md` design tokens when it declares them
  (palette/type/spacing as inlined CSS custom properties - never an invented
  brand, and fonts stay CSP-safe via system-stack fallbacks) and uses the
  `artifact-design`/`dataviz` house default otherwise (`/steer:help` always does -
  it renders steer's own capability set, not a product's state). Light/dark
  support and semantic chart encodings (severity, verdict, status) stay
  non-negotiable under either theme.
- **Codified the fillable-page return leg** in rule `88-artifacts` and the
  `artifacts` reference: a hosted Artifact stores nothing, so data comes back
  **only** through the exported, machine-keyed return document ingested by the
  page's owning skill - the loop `/steer:questions bundle` -> PO fills the page ->
  `/steer:intake clarify <filled-doc>` already implements - and a new fillable
  page requires its own declared key scheme and ingest route before it ships.
- **The audit code-health dashboard can now render as a fillable triage form** -
  on request, each finding card carries a checkbox (file / leave) and an optional
  note, and the machine-keyed export (each finding under a visible heading with
  its stable `finding-key`, beneath a `steer:audit-triage` marker carrying the
  audited SHA) is ingested by **`/steer:issues publish-audit <triage-doc>`**,
  which files exactly the checked findings, carries the notes into issue bodies,
  and flags stale/unknown keys instead of silently filing or dropping them - the
  second instance of the fillable-page return-leg contract. The drift board stays
  read-only: each drift finding needs a per-finding human decision (its
  decision-checklist issue), not a bulk selection.

## 3.16.0

- Corrected an over-broad claim about the `check-trunk-push` graduation gate:
  rule 45, the `work` skill, and the scaffold `CLAUDE.md` said the trunk-push
  hook surfaces a push when "a second contributor" (or, in the scaffold, "the
  MVP works") appears. The hook detects only **local** signals (a deploy target
  or a `prod` branch) - a new collaborator is caught on demand by
  `/steer:protect`/`/steer:audit`, not at push time - so those surfaces now
  scope the hook to the local signals and attribute the collaborator trigger to
  the on-demand checks (matching `protect`'s existing phrasing). Regenerated the
  Copilot mirror.
- `/steer:intake`'s `allowed-tools` now grant `git push` (all forms) and
  `gh pr create`, so it delivers its PR autonomously like its five sibling
  skills (`work`/`init`/`adopt`/`sync`/`build`) rather than falling through to
  the session/scaffold settings. Closes a gap where the two-state-delivery sweep
  updated intake's prose to call push/PR autonomous but never added the grants;
  `gh pr merge` stays ungranted - the merge review is still the one human gate.
- **Two-state delivery autonomy - the human gate moves to the PR merge.**
  Delivery now runs in exactly two modes, keyed to GitHub branch protection:
  **pr-flow** (protected `main`) where pushing the branch and opening the PR are
  autonomous and the server-enforced **merge review is the one human gate**, and
  **solo-trunk** (unprotected, pre-MVP by declared intent) where the trunk
  commit + push are autonomous. The former one-human checkpoint *before* `git
  push` / `gh pr create` is retired - an open PR is inert behind branch
  protection, so gating its creation was pure friction; **merge and deploy stay
  human-gated everywhere** (`gh pr merge` is never pre-approved). Rule
  `45-commit-autonomy` carries the model (including the *declared-but-
  unprotected* gap: same flow, flagged wall, ADR-recorded when protection is
  genuinely unavailable - e.g. private repos on GitHub Free); rules 00/36/62/99
  and `ISSUE-WORKFLOW.md`/`NEXT-ACTIONS.md` align. `/steer:work`, `/steer:init`,
  `/steer:adopt`, `/steer:sync`, `/steer:build`, and `/steer:intake` now push
  and open their PRs without asking (announced, per rule 00's heads-up
  pattern), and their `allowed-tools` pre-approve `git push` and `gh pr create`
  (`/steer:work` also grants `gh pr edit` for its open-or-update path); the
  end-of-session checklist (rule 99) becomes a status report instead of per-item
  confirmations.
- **New PreToolUse hook `check-trunk-push.sh` - graduation signals now gate
  trunk pushes instead of only nagging.** In a solo-trunk repo that shows a
  local graduation signal (deploy workflow, `infra/` tree, `prod`/`production`
  branch), every Bash `git push` surfaces as a permission **ask** (never a hard
  deny - the human can approve and keep working) that points at
  `/steer:protect`; signal-free solo-trunk repos and all pr-flow repos are
  untouched. Signal detection is factored into the shared `lib/graduation.sh`
  so this gate and the SessionStart `check-graduation.sh` nudge can never
  disagree; the nudge's wording now says pushes are gated until graduation.
  Registered for Copilot CLI too (`copilot-hooks.json`, flat `ask` envelope).
  Fixture coverage in `hooks/tests/run.sh` (12 new cases).
- **`/steer:protect` now owns the delivery-mode marker as a cache of observed
  protection.** Verify reconciles the marker in both directions: protected
  `main` + `solo-trunk` marker -> flip to pr-flow (out-of-band graduation, same
  reconciliation as `apply`); `pr-flow` marker + no protection -> report the
  missing wall and recommend `apply`, never silently downgrade to solo-trunk.
  Documents the plan-limit escape hatch (branch protection unavailable on the
  repo's GitHub plan -> honor-system pr-flow recorded as an ADR so the gap stays
  a visible decision).
- **Scaffold `.claude/settings.json`: `git push` (all forms) and
  `gh pr create` move from `ask` to `allow`, `gh pr edit` added to `allow`;
  `gh pr merge` stays in `ask` and the force-push/`--delete`/`--mirror` denies
  are unchanged.** A `MIGRATIONS.md` v3.16.0 entry carries the non-additive
  `ask`-list removal forward for already-bootstrapped repos (the additive
  settings merge could never drop the stale `ask` entries, and `ask` outranks
  `allow`). Scaffold `CLAUDE.md` + `README.md` explain the new
  protection-defines-the-mode model.
- New skill **`/steer:loop`** - scaffolds an **autonomous loop** (the "loop
  engineering" pattern): a scheduled GitHub Actions workflow that wakes on its own,
  triages work (CI failures, open issues, drift) via `/steer:audit` + `/steer:next`,
  drafts fixes in isolated worktrees reviewed by `steer-reviewer`, pushes its own
  work branches, and opens
  **draft** PRs - the draft flag marks unattended output; the **merge review is
  the gate** (Commit autonomy, two-state delivery). It requires pr-flow (a
  protected `main` - a solo-trunk repo graduates via `/steer:protect` first),
  instantiates the new on-demand template
  `templates/github/workflows/steer-loop.yml` (not bootstrapped - only when asked),
  lands it via the normal autonomous branch-push + PR, and offers
  `verify`/`remove` modes. Added as a
  front door in `rules/00-router.md`.
- New rule **`53-autonomous-loops.md`** - the boundary for autonomous loops: a loop
  may discover, triage, draft, push its own work branch, and open a **draft** PR
  (autonomous delivery up to the merge, exactly like an interactive session), but
  closes only *up to* a
  human gate and never *through* one - merge, deploy, pushing to `main`/protected
  branches, ADR ratification, and real secrets stay human (Issue-first, High-risk,
  Commit autonomy). A loop presupposes pr-flow: never point one at a solo-trunk
  repo. Also
  codifies split ideation/verification, durable state in the tracker + `/spec/**`,
  and the checkable-work bound shared with the Verify loop.
- `/steer:intake` now **tidies the drop location** so an absorbed document does not
  stay stalled where the PO uploaded it. When it absorbs a new version it
  **relocates** the dropped file into its canonical `spec/sources/<id>/versions/<v>/original.<ext>`
  home (a history-preserving `git mv` for an in-repo drop, the same confident move
  `/steer:tidy` performs) instead of leaving a second copy behind; a drop path
  outside the repo (the PO's own file) is copied in and left in place, noted in the
  report. On the already-absorbed no-op path, a byte-identical in-repo re-send is
  surfaced as a redundant duplicate and routed to `/steer:tidy` rather than left
  stalled or silently deleted. Adds `Bash(git mv *)` to the skill's allowed-tools
  for the relocate.
- `/steer:tidy` learns the counterpart rule: a spec/requirements doc whose bytes
  match a committed `spec/sources/**/original.*` is an **already-absorbed** source,
  so the stray is a redundant duplicate - it is **proposed for deletion** (content
  is preserved in the committed source, so it waits for a yes like every delete)
  rather than moved to `/spec/reference/`, which would just duplicate the source.

## 3.15.0

- `/steer:questions` gains a **`bundle`** mode: the outbound counterpart to
  `/steer:intake clarify`. It renders the **PO-answerable** open questions across
  the whole spine (every feature at once; `bundle <feature-id>` narrows to one) as
  a shareable, fillable Claude Code Artifact - with a Markdown fallback - so a
  Product Owner with no repo or Claude Code access can answer them in a browser and
  send the result back. The mode is read-only (dispatched before the resolve
  flow's `SPEC-QUESTIONS.md` heal; writes only the Artifact HTML to a temp dir),
  filters to `owner: product` / human-decision `open`/`investigating` questions
  (excluding code-fact, dev-owned, and `deferred`), and always offers a
  permission-free copy-out box (clipboard/download are progressive enhancement over
  it). Each answer is anchored by a visible feature-scoped `[<feature-id>] Q-NNN`
  heading (the feature scope disambiguates the per-feature `Q-NNN` ids across a
  whole-spine bundle).
- `/steer:intake clarify` recognizes a `bundle` return: when the absorbed document
  carries `[<feature-id>] Q-NNN` answer headings it segments per heading and maps
  each answer to its question by that feature-scoped key **deterministically**
  (bypassing semantic matching), and writes the `pending /steer:questions fold`
  annotation update-in-place per question so a re-absorbed document reconciles
  rather than duplicating.
- **`/steer:sync` now detects a repo missing the `gh`-issue permission allow-list,
  the silent cause of "the whole `gh` surface is walled off" during the issue
  lifecycle.** The `gh issue create/edit/comment` write verbs live in
  `/steer:tracker-sync`'s `allowed-tools`, but a skill's `allowed-tools` grant
  applies *only while that skill is the invoked one* - reached transitively (a PO
  runs `/steer:issues capture`, `/steer:work`, or `/steer:spec materialize`, which
  delegate to the gateway *in prose*), those grants never take effect and the write
  falls through to `.claude/settings.json`. A repo scaffolded before those allow
  entries existed (or never onboarded) then prompts (interactive) or **silently
  auto-denies** (headless) every tracker write. New `github-issue-permissions`
  capability (`scan-capabilities.sh` + `CAPABILITIES.md`) flags that gap - `absent`
  / `mis-wired` (read-only-era `settings.json`) / `present-wired`, GitHub-Issues
  tracker only - so `/steer:sync` (and `--check`) name *why* writes are denied and
  the step-5 `settings.json` reconcile restores the allow-list. Corrected the
  `tracker-sync` frontmatter comment that wrongly promised prompt-free writes in
  non-scaffolded repos through an orchestrator.

## 3.14.0

- **Reconciled the two canonical `/spec` layout definitions so all three
  source-material homes are listed in both.** The `SPEC-FRAMEWORK.md` structure
  tree omitted `spec/reference/` (defined only in the always-on `20-layout`
  rule), while `20-layout.md` omitted `spec/sources/` (the versioned `/steer:intake`
  home) - so neither authoritative definition listed `design/` + `reference/` +
  `sources/` together. Added `reference/` to the framework tree and `sources/`
  to the layout rule, with a one-line note distinguishing the three (design =
  UI/design exports, reference = one-off source material, sources = recurring
  versioned PO documents).
- **Architecture diagrams gain an opt-in D2 option for literal network/infra
  topology.** `/steer:reference architecture-diagrams` now documents a second,
  *complementary* diagram-as-code artifact alongside the architecture picture
  (Mermaid, graduating to a LikeC4 model): a **D2** network topology
  (`spec/design/infrastructure.d2` -> committed `infrastructure.svg`) for the literal
  deployed network - VPCs, subnets, AZs, load balancers, gateways - with cloud-vendor
  icons, e.g. a client-facing deployment diagram. Mermaid/LikeC4 stay the
  *architecture picture* (what the system is); D2 answers *how it's wired in the
  cloud* - orthogonal siblings, not competing tiers. The scaffold `mise.toml` ships a
  matching inert (commented)
  `diagrams:infra` task that runs D2 on demand via `mise x d2@latest` (no permanent
  `[tools]` pin - the same no-install pattern as `diagrams:render`'s `pnpm dlx` and
  `convert:doc`'s `uvx`; a persistent pin, if wanted, belongs in `/infra/mise.toml`,
  not the root). Same living-docs drift rule (`32`): edit the `.d2`, regenerate the
  SVG, commit both.

## 3.13.0

- **`/steer:adopt` now stamps the Node `packageManager` placeholder, and the
  additive JSON reconcile refuses to inject unresolved placeholders.** The
  scaffold's root `package.json` ships a `packageManager` placeholder that only
  `/steer:init` resolved - adopt's Phase 10 installed the same file (and the
  Dockerfile whose corepack build depends on the field) with no stamping step,
  so an adopted Node repo without a pre-existing root `package.json` could land
  a literal placeholder corepack hard-fails on. Adopt Phase 10 now resolves it
  exactly as init does, and `scaffold_reconcile.py` skips template-only values
  still carrying an unresolved placeholder (`[Replace ...]`, `[Product Name]`,
  `[e.g., ...]`) instead of merging them into an existing file - reported as `~`
  lines, with a placeholder-only delta writing nothing.
- **Added the v3.13.0 context7 de-dup migration.** The scaffold's
  `enabledPlugins` drop of `context7@claude-plugins-official` (#325) could
  never reach already-bootstrapped repos: sync's settings merge never removes
  an existing key, and the migration ledger had no entry. `MIGRATIONS.md` now
  carries a v3.13.0 entry that removes the duplicate key (read-then-propose,
  idempotent - the plugin-shipped context7 server keeps providing the
  capability), and `/steer:sync`'s prose now names all three plugin-shipped MCP
  servers (`github`, `markitdown`, `context7`).
- **Polished `/steer:explain`'s edges.** The `dataviz` skill load is now
  conditional on the session offering one (with an explicit proceed-without
  fallback instead of a dead-end hard requirement); the open-questions board
  now includes `deferred` questions - part of the `ENUMS.md` unresolved set
  that can still block a gate - instead of silently dropping them; and the
  plugin README's tool-restriction note now states explain's real `Write` usage
  (the artifact HTML in a temp dir; the Markdown fallback prints inline, never
  saved).
- **Finished propagating the #321 approval predicate and #332 tracker-sync
  exception (pre-release audit sweep).** Three surfaces still carried the old
  unqualified claims: `/steer:spec`'s frontmatter description (and the
  regenerated `steer-spec.prompt.md`) now states that only a blocking question
  gated at intent-approval blocks approval; `/steer:issues`' question-
  reconciliation floor and `ISSUE-WORKFLOW.md`'s ready-for-dev precondition now
  qualify their "no open blocking question" guarantees by gate, matching
  validate's actual predicate.
- **`/steer:explain` now renders a visual, interactive feature page instead of a
  wall of text.** The stakeholder page is built around at-a-glance visuals derived
  strictly from the spec - a `draft -> approved -> implemented -> validated -> live`
  status pipeline (marker never advanced past the recorded `Status:`), a PO
  acceptance completion meter, a clickable user-journey stepper, an in/out scope
  board, a light key-concepts relationship diagram (edges only where the intent
  states a relationship), and an open-questions status board flagging blockers -
  with a one-screen summary first and the rest behind collapsible sections. Every
  visual encodes a real spec value (no fabricated charts/numbers/relationships;
  empty sections show *"not specified in the spec"*). Visuals are drawn as inline
  SVG/CSS/JS to satisfy the Artifact CSP (no CDN chart libraries); the skill now
  loads `dataviz` alongside `artifact-design`. The Markdown fallback keeps the same
  at-a-glance shape as static text.
- **`/steer:adopt` now runs `bootstrap-fields` next to `bootstrap-labels`
  (#322).** Adopt's Phase 10 GitHub-Issues setup only created the label
  taxonomy, so a brownfield repo never got the org-level **Priority/Effort/date**
  issue-field verification that `/steer:init` performs - silently diverging from
  greenfield repos while `/steer:tracker-sync` claimed both bootstrap skills call
  it. Phase 10 now invokes `/steer:tracker-sync bootstrap-fields` right after
  `bootstrap-labels`, mirroring init's wording, so tracker-sync's claim holds.
- **Spec-spine enumerations now name the `design/` + `sources/` bootstrap rows
  (#327).** The scaffold MANIFEST installs `spec/design/README.md`,
  `spec/design/source.md`, `spec/design/architecture.md`, and
  `spec/sources/README.md` at bootstrap, but the canonical `/spec` tree in
  `SPEC-FRAMEWORK.md`, init's step-2 spine enumeration, and adopt's Phase 10
  list never mentioned them - a literal follow of the skill text skipped them.
  All three enumerations now name the four artifacts, so bootstrapped repos get
  the full spine the MANIFEST (and template reconciliation) expects.
- **Tightened the seam between the app guide and the root README.** The app
  guide template (`templates/spec/app-docs.md`) no longer re-states the
  product pitch or developer-setup instructions - its opening now defers "what
  this product is and who it serves" to the root `README.md` and directs the
  author to jump straight into how a user *uses* the product, keeping the two
  documents complementary instead of overlapping.
- **Fixed the `/steer:sync` Step-1 detection snippet failing as written
  (#320).** The snippet called `steer_repo_root` but only sourced `spine.sh`;
  it now also sources `hooks/lib/repo-root.sh` first, matching the parallel
  snippet in `/steer:setup`.
- **Unified the `/steer:spec` intent-approval blocking predicate (#321).**
  Step 6 and validate check #1 (in both `skills/spec/SKILL.md` and
  `templates/reference/SPEC-FRAMEWORK.md`) now match approve mode's exact
  predicate: only an unresolved `impact: blocking` question with
  `required_before: intent-approval` blocks intent approval - questions gated
  at later gates block their own gate, not an already-granted approval.
- **Corrected two router-rule inaccuracies (#323).** Rules 00/20 (plus the
  shipped `sources-readme.md` and the regenerated Copilot instructions) no
  longer claim `/steer:reference` prose "is materialized into
  `/spec/reference/`" - no mechanism does that; the prose ships with the plugin
  and is loaded on demand via `/steer:reference`, while `/spec/reference/`
  stays the home for source/research materials. Rule 00's internal-gateway
  wording no longer says "never call these directly" (which collided with rule
  36's instruction to invoke `/steer:tracker-sync`); it now says the gateways
  are not user front doors - reached via the owning skills, never offered to
  the user directly.
- **Fixed help/issues skill metadata drift (#332).** `/steer:help`'s Phase-2
  area grouping now maps the router's `/steer:explain` row (added to "Find your
  bearings") and explicitly sources the below-table `standards`/`reference`
  entries so every menu entry has a declared source; `/steer:issues`'
  frontmatter description now acknowledges the sanctioned `bootstrap-labels`
  inline-`gh` exception instead of claiming ALL GitHub I/O routes through
  `/steer:tracker-sync`.
- **Fixed the `inject-standards.sh` missing-rules fallback banner being dropped
  (#319).** The fail-soft branch's trailing self-fault guard chain leaked a
  non-zero exit status whenever the consumer root was unresolvable or was the
  plugin's own tree - and SessionStart stdout only becomes `additionalContext`
  on exit 0, so the degraded-install banner never reached the session. The
  branch now records the fault under an `if` guard and the hook always exits 0.
- **Fixed `check-unmanaged-repo.sh` anchoring on the hook process cwd (#331).**
  The greenfield-bootstrap nudge resolved the repo root from `steer_repo_root .`
  instead of the SessionStart payload `cwd` like its sibling hooks (the same
  bug class fixed for `check-template-drift.sh` in #270), so it mis-anchored
  whenever the harness cwd diverged from the session cwd. It now reads the
  payload `cwd` via `steer_field`.
- **Hook polish batch (#339).** The `/steer:report` self-report exemption in
  `check-issue-create-contract.sh` now also matches gh's `-R` alias for
  `--repo`; `check-version-pins.sh` no longer matches on `Bash` in `hooks.json`
  (its content extractor skips Bash by design, so every Bash call paid a
  guaranteed no-op hook spawn - the CI repo scanner remains the backstop);
  `reconcile-issue-first.sh` caps its per-file classify loop so a first-turn
  dirty tree with thousands of untracked files can no longer approach the 30s
  Stop timeout; and the `tracker-github` detector in `lib/scope.sh` matches the
  word `github` (`github\b`, aligned with `scan-capabilities.sh`) instead of
  any value merely starting with it.
- **Fixed the scaffold CI changed-line coverage gate for monorepos** (#324).
  The gate in `templates/github/workflows/ci.yml` only looked for a repo-root
  `coverage/lcov.info` / `coverage.xml`, but the shipped root-script fan-out
  (`pnpm --recursive run test -- --coverage`) writes a per-package
  `<package>/coverage/lcov.info` - so the rule-41 gate silently fail-opened
  forever. It now globs `apps/*` and `packages/*` (Node **and** Python reports)
  alongside the root paths and passes every report found to `diff-cover`.
- **Dropped `context7@claude-plugins-official` from the scaffold's
  `enabledPlugins`** (#325): steer already ships a context7 MCP server in its
  own `.mcp.json`, so bootstrapped repos were loading two context7 servers with
  duplicate toolsets. The plugin-shipped server (the documented one) remains.
- **Swept dangling references out of the shipped scaffold/templates** (#326):
  the dead `CLAUDE.md#definition-of-done` anchor (PR template, CI workflow),
  stale "see CLAUDE.md `Stack` / High-risk areas" pointers (`gitignore`,
  `vscode/extensions.json`, app/service `apps/README.md`, `infra/README.md`),
  and bare "see CONVENTIONS.md" file references (`mise.toml`, CI workflow -
  including the user-visible `::notice::`) now point at the plugin-injected
  rules / `/steer:reference conventions` instead of files and sections that
  don't exist in a bootstrapped repo.
- **Standardized Terragrunt fan-out on the current `terragrunt run --all ...`
  syntax** (#328): the infra-profile `mise.toml` tasks (and the injected
  infra stack rule, which feeds the generated Copilot instructions) used the
  deprecated `terragrunt run-all ...` while `infra/README.md` used
  `run --all` - the two shipped contradictory commands under
  `terragrunt = "latest"`.
- **Scaffold/template polish batch** (#342): differentiated the service
  profile's `apps/README.md` from the app copy (no more dangling `DESIGN.md`
  link or web-app prose); de-linked `packages/README.md`'s reference to
  `apps/README.md` (absent in `library`/`cli` profiles); normalized placeholder
  variants to `/steer:init`'s documented scan set (`[Product Name]`,
  `[e.g., ...]`, `[Replace ...]` in the spec templates, `ARCHITECTURE.md`, and
  `vision.md`); shipped a `packageManager` placeholder in the Node-baseline
  `package.json` that init now stamps with the mise-pinned pnpm; derived the
  Node Dockerfile's `CMD` from the `APP` build-arg (via a runtime `ENV`, with
  `exec` keeping PID-1 signal handling) instead of hardcoding
  `apps/web/server.js`; and aligned the scaffold's Node major on 24 across the
  Dockerfile, CI `setup-node`, and the `@types/node` catalog entry, with
  "confirm current stable major on adoption" comments.

## 3.12.0

- **Added a clarification-document pipeline to `/steer:intake` (new `clarify`
  mode).** A client clarification doc that answers open questions and/or
  introduces new scope is now absorbed through intake's shared front-end (source
  identity, versioned commit under `spec/sources/`, `HISTORY` record), then
  segmented semantically, mapped **inline** (no per-unit agent fan-out - mirrors
  the `/steer:questions` step-4 cost guardrail) against open `Q-NNN`s and the
  feature list, and sorted into a three-bucket, human-confirmed worklist:
  answers-an-open-question -> `/steer:questions`; new-info -> the existing step-5
  reconcile rows; low-confidence -> surfaced for the human, never guessed. Every
  folded answer records the source-ref + exact quoted span for auditability, and
  intake still writes no feature/spec prose itself.
- **`/steer:questions` gained a doc-sourced answer path.** An answer may now
  arrive from an ingested clarification doc (via `/steer:intake clarify`) and is
  folded under the same step-6 tier gate as an in-session answer - no lighter gate
  for arriving as a document - recording the source-ref + quoted span as
  provenance. Questions remains the single owner of folding an answer into an open
  question.
- **Added `/steer:explain` - a shareable, plain-language view of a feature.** A
  new read-only front-door skill that renders one feature's spec (`intent.md` +
  optional `contract.md`, tracker status, open questions) as a high-level
  Claude Code Artifact - a private, hosted page on claude.ai you can share with a
  stakeholder - with a Markdown fallback where Artifacts are unavailable
  (Bedrock/Vertex, zero-data-retention orgs, no claude.ai login). It is a
  **derived view**: the `/spec` and tracker item stay canonical; it never
  fabricates status, never auto-generates per feature, never persists the artifact
  URL, and writes nothing into `/spec`, `/apps`, or `/packages`. This is steer's
  first PO-facing presentation layer - the router, README, CROSS-SURFACE inventory,
  docs, and Copilot prompt mirror are updated to register it.
- **Codified the Conventional Commits convention.** Expanded the always-on
  Commit-autonomy rule (`45-commit-autonomy.md`) from a passing "conventional
  messages" mention into a proper spec - the `type(scope): summary` format, the
  canonical type list (`feat`/`fix`/`docs`/`refactor`/`perf`/`test`/`build`/`ci`/
  `chore`/`style`/`revert`), and the breaking-change marker (`feat!:` / `BREAKING
  CHANGE:` footer) - and added the full-detail companion section to
  `CONVENTIONS.md` (surfaced via `/steer:reference conventions`), including the
  rationale and the two deliberate non-adoptions: no commit-lint gate (the PR is
  the gate, and it would drag a commit-lint dependency into every product repo)
  and commits are not the changelog (the curated `CHANGELOG.md` stays the release
  source, not commit-derived notes). Documents the practice the repo already
  follows at ~100% - no new tooling, no enforcement.
- **Added:** container-image support for deployable apps. New on-demand
  `templates/docker/` reference templates (`Dockerfile.node` for the default
  Next.js stack, `Dockerfile.python` for a FastAPI/uv service, and a shared
  `dockerignore`) are instantiated into `apps/<app>/Dockerfile` + a repo-root
  `.dockerignore` when the first deployable app is created - by `/steer:build`
  (step 5) and `/steer:adopt` (Phase 10, copy-and-adapt, never clobber), with a
  discoverability pointer in the `app`/`service` `apps/README.md`. Deliberately
  **not** bootstrap-installed (a Dockerfile with no app to build would ship
  broken) and **not** given to `library`/`cli`/`infra`. The scaffold `ci.yml`
  gains a lifecycle-safe **image-build step** that builds every `apps/*/Dockerfile`
  (and a root `Dockerfile`) when present - build-only, no registry push - and
  skips with a notice when none exists, so a green `ci` never implies an image
  built. Base-image majors follow `policy/versions.yml` (enforced by the existing
  version-pin scanner). Rule `10-stack` now states each deployable `apps/<app>`
  carries a `Dockerfile`. No hard "must have a Dockerfile" gate.
- **Added:** bundled `.gitattributes` (`gitattributes` -> `.gitattributes`) to the
  repo scaffold, shipping `CHANGELOG.md merge=union` so product repos inherit the
  same protection this marketplace already uses - concurrent PRs appending bullets
  under `### [Unreleased]` are auto-resolved by git's built-in `union` driver
  (both sides' added lines kept, no conflict markers) on local merge/rebase and
  GitHub's merge button. Installed by `/steer:init` / `/steer:adopt`; merged
  additively (never clobbered) when a repo already has one - `scaffold_reconcile.py`
  now treats `.gitattributes` as a line-based file alongside `.gitignore` /
  `.worktreeinclude`.

## 3.11.0

- **Subagent model-selection guidance in `CONTEXT-HYGIENE.md`.** Added a "Which
  model" split to the delegation section: read/search/summarize fan-out runs on a
  Sonnet-tier model at low effort (cheaper per token, same read volume - cuts cost,
  not token count), while reviewer/verify/judge delegations stay on the session
  model (Opus-tier), with a caveat against cheap models in budget-capped agentic
  loops. Keeps `steer-reviewer` on `inherit`. Prose-only; no behavior change.
- **Added:** bundled Claude Desktop **Code-tab preview-server** config for the
  `app` profile - `profiles/app/claude/launch.json`, installed to `.claude/launch.json`
  by `/steer:init` / `/steer:adopt`. Pins one `web` config that runs the app's
  `pnpm dev` (rule 15) on port 3000, so the preview pane and auto-verify screenshots
  drive the repo's real dev command instead of relying on the Code tab's
  auto-detection. Convenience only: app-profile-scoped, never overwrites an existing
  `launch.json`, and (pre-stable `version 0.0.1`) enforced by no gate - see the
  scaffold `MANIFEST.md` row for the full behavior and the polyglot repoint to
  `mise run dev`. Bring services/DB up first with `mise run dev:setup`.
- **Advisor tool pointer in `REVIEW-LOOP.md`.** Added an optional, per-developer
  note relating Claude Code's Advisor tool to the review-gated loop - when to
  reach for each, and why `advisorModel` deliberately stays out of the scaffold's
  checked-in `settings.json` (per-developer, experimental, Anthropic-API-only).
  Prose-only; no behavior or config change.

- **Output-discipline tightening pass on the always-on rules (#165).** Cut hedging,
  redundant restatements, and unneeded justification prose across `rules/*.md` (chiefly
  `00-router`, `05-roles`, `30-spec-workflow`, plus small trims to `10-stack`,
  `22-housekeeping`, `26-context-hygiene`, `36-issue-first`, `62-hotfix`) so the ruleset
  obeys its own `87-output-discipline`. No semantic change: every instruction,
  cross-reference, mode token, and scope marker is preserved. On inspection the corpus
  was already largely lean, so the honest reclaim is ~2-3% of the always-on payload, not
  the 15-25% the issue estimated - reaching higher would require dropping the
  cross-references and examples the rules deliberately carry.
- **Added:** `/steer:help` - a human-facing capabilities menu (#168). Until now
  capability discovery was entirely model-mediated: a user who wanted to *browse*
  what steer can do had no surface, since the `00-router` intent->skill table is
  always-on model context, not something a human reads, and neither `/steer:setup`
  (a bootstrap dispatcher) nor `/steer:next` (a workspace navigator) answers "what
  can steer do *at all*." The new read-only skill renders the router's front-door
  table in plain language, grouped by workflow, and needs no repo state so it works
  before bootstrap. It **sources the live `00-router` table at invocation** rather
  than transcribing it, so the menu can't drift from actual routing - a new front
  door appears automatically. An optional argument zooms into a single skill or
  area. Discovery stays distinct from navigation (`/steer:next`) and dispatch
  (`/steer:setup`).

## 3.10.0

- **Fixed:** the bundled scaffold `.claude/settings.json` shipped over-broad
  `allow` entries that a consumer repo's automated security review flagged as
  allowlist escapes on every `/steer:sync` (#294). Hardened to a least-privilege
  split: `allow` now carries only the read-only `git remote` forms (`-v`, `show`,
  `get-url`) - the mutating subcommands (`set-url`/`add`/`remove`/`rename`, the
  origin-repoint exfil vector) are `deny`-listed so they stay blocked even when a
  stale broad `git remote:*` survives a consumer's additive reconcile. Destructive
  `git rm` and the MCP write tools (`mcp__github__issue_write`/`sub_issue_write`)
  moved from `allow` to `ask`. The autonomous issue-first path (#180) stays silent:
  the `gh issue create`/`edit` verbs remain in `allow`, and `/steer:tracker-sync` /
  `/steer:report` re-grant the MCP write tools via their own `allowed-tools`. Only
  bare/ad-hoc MCP issue writes now prompt. `check_standards.py` enforces the new
  split so the template can't regress.
- **Added:** opt-in architecture-diagram support. A new bootstrap file
  `spec/design/architecture.md` gives every repo a canonical home for a **living,
  global architecture diagram** that `ARCHITECTURE.md` links to (preserving the
  "narrative + tables, link don't inline" contract). **Tier 1 (default):** hand-authored
  Mermaid (`flowchart` + `sequenceDiagram`) that renders in GitHub and the docs site
  with no toolchain. **Tier 2 (opt-in):** a LikeC4 C4 model, activated by adding a
  `*.likec4` source and uncommenting the inert `diagrams:render` task in the scaffold
  `mise.toml` (exports Mermaid back into `architecture.md`, so the tiers compose). New
  `/steer:reference architecture-diagrams` topic documents both tiers, tool trade-offs,
  and drift discipline; rule `32-living-docs` now requires the linked diagram to be
  updated in the same PR as the change it reflects.
- **Fixed:** a repo bootstrapped before `init` reliably instantiated the app guide
  (`spec/app/README.md`), or by an `init` run that skipped the step, was left with
  `/spec/app/` references (rules `20`/`32`/`50`, the PR template, scaffold
  `ARCHITECTURE.md`) pointing at a directory that never existed - and no `sync`
  could repair it: the guide is materialized from a spec template, not a static
  scaffold file, so additive reconciliation (which only splices into files that
  already exist) never created it, and `STEER_SPINE_REQUIRED` deliberately omits
  it so the gap never tripped the `damaged` nudge. Added an `app-knowledge-docs`
  capability (`CAPABILITIES.md` + `scan-capabilities.sh`) that `sync` walks every
  run: `absent -> create spec/app/README.md from templates/spec/app-docs.md` as a
  proposal (a stub is valid pre-POC). Backfills affected repos on their next sync
  without the org-wide false-`damaged` noise a required-spine change would cause.
- **Added:** rule `51-verify-loop` (code projects) - turn a task into a verifiable
  end state, iterate against the harness until green with a bounded loop,
  stop-and-report when blocked, and never loop on uncheckable/long-compute work;
  also directs stating an assumption before building on an ambiguous request.
- **Changed:** `/steer:report` now **auto-files** steer self-reports upstream - the
  confirmation step is gone and the scoped `Bash(gh issue create --repo
  element22llc/e22-plugins *)` verb (plus a same-repo-scoped `gh issue comment`
  and the MCP issue tools) is pre-approved in its `allowed-tools`. Secret /
  absolute-path / product-code scrubbing and fingerprint dedupe are retained; the
  scrub now **redacts or omits** unredactable content instead of asking. The
  offline / no-auth paste-URL fallback is unchanged.
- **Changed:** `/steer:tracker-sync` gained an `allowed-tools` block pre-approving
  the issue create + find-before-create dedup surface (`mcp__github__issue_write`
  / scoped `gh issue *` verbs + issue reads/search), so product-issue creation is
  auto-approved in non-scaffolded repos too (scaffolded repos already granted it
  via `.claude/settings.json`). The delivery surface (`gh api`/graphql, PR merge,
  branch protection) is deliberately not listed and stays host-gated. Its `push`
  step now follows Intent-aware confirmation - explicit captures file without a
  prompt, inferred batches (e.g. audit-surfaced drift) still take one
  confirmation, and security disclosures take human review.
- **Fixed:** `check-issue-create-contract.sh` no longer misfires on `/steer:report`'s
  upstream self-report create (`--repo element22llc/e22-plugins`) - including the
  label-less fallback that carries no `steer:` marker - which must never be routed
  through `/steer:tracker-sync`.
- **Changed:** rule 36 (and its generated Copilot mirror) note that the scaffold
  ships the issue-create grant, so find-or-create runs unprompted by default; a
  still-blocked create is a host gate, not a skipped step.
- **Fixed:** five skills ran a bundled plugin helper script their `allowed-tools`
  didn't grant, so `/steer:<skill>` prompted the user on every run (the issue #266
  prompt-spam class the pre-release audit fix missed): `build` and `spec-scaffold`
  run `template-reconcile.sh`, `doctor` runs `scan-prereqs.sh`, `init` runs
  `scaffold_reconcile.py` (which `sync` already granted), and `adopt` runs both
  `template-reconcile.sh` and `scaffold_reconcile.py` from its `PROCEDURE.md`.
  Added the matching `Bash(<interp> *scripts/<name>*)` grants (`spec-scaffold`
  gained its first `allowed-tools` block).
- **Added:** `check_standards.py` regression guard (`check_skill_script_grants`) -
  a skill that invokes a bundled `${CLAUDE_PLUGIN_ROOT}/scripts/*.sh|*.py` helper
  (in SKILL.md or a factored-out body like `PROCEDURE.md`) must pre-approve it in
  `allowed-tools` under a matching interpreter, so this prompt-spam class can't
  return silently. Scoped to the plugin-script family (the one command family
  whose mention is unambiguously an execution); runs in `mise run check`.

## 3.9.0

- **Fixed:** `build`'s PO guardrail no longer names a `pnpm deploy:*` task that
  rule 15 retired (promotion is merge-triggered) - the "never deploy" instruction
  now reads "never deploy or promote to any environment", keeping the guardrail
  without pointing at a task that no longer exists.
- **Changed:** skill hygiene sweep (prose/frontmatter, no behavior change). Added
  `argument-hint` to `next` (free-text constraints) and `sync` (`[--check]`), which
  consume arguments but declared none. Extended `issues`' `argument-hint` to include
  the `publish-audit`/`publish-drift`/`publish-adoption`/`publish-findings`/
  `bootstrap-labels` modes it already declares (listed explicitly to keep the skill
  subcommand-leading for cross-reference validation). Renamed the retired `drift`
  skill name to `/steer:audit spec` / `/steer:audit code` in `sync`'s axis table.
  Fixed `report` to pass `--label bug --label steer:self-report` (the prose already
  promised both labels; fallback for a missing label preserved). Updated
  `tracker-sync`'s caller list to name all drivers (`spec`, `roadmap`, `intake`,
  `next`'s read flows, plus `audit spec`) instead of just `issues`/`work`. Made the
  `doctor` and `build` pointers to init's lock step name Path A step 4 / Path B step
  5 (the numbering differs). Added a PO-register sentence to `next` and `roadmap` so
  their L1-L7 / milestone readouts render in plain product language for a PO (rule
  05), matching the pattern `doctor`/`build` already model. Copilot prompt artifacts
  regenerated.
- **Fixed:** `/steer:audit` cited a nonexistent issue-body template
  (`audit-{run,finding}.md` brace shorthand -> `audit-finding.md`); now points at
  the real `audit-run.md` and `finding.md`. (#269)
- **Fixed:** skills and reference prose no longer present the `user-invocable: false`
  gateways as user commands. `/steer:spec` suggests filing via `/steer:issues`
  (not `/steer:tracker-sync push`) and delegates feature scaffolding to
  `/steer:spec-scaffold` instead of re-implementing the copy; `setup` no longer
  falsely claims init/adopt/sync are "hidden from the slash menu"; the reference
  matrix (`INVOCATION.md`), `SPEC-FRAMEWORK.md`, `TRACEABILITY.md`, and
  `feature-intent.md` route users to callable front doors; `spec-scaffold`'s
  `when_to_use` states it is gateway-only. `INVOCATION.md` also gains the six
  previously-omitted skills (`setup`/`intake`/`roadmap`/`protect`,
  `doctor`/`report`). (#265)
- **Fixed:** cross-skill contract inconsistencies - `sync` and `init` now key the
  foreign-vs-damaged spine decision off `steer_spine_state` (foreign -> adopt/init,
  only damaged/managed are sync cases); `roadmap` files expected-unbuilt backlog via
  find-or-create (`materialize`/`tracker-sync find-or-create`), not the drift path,
  and never labels it `spec-drift`; `issues` documents `bootstrap-labels` as the one
  sanctioned direct-`gh` exception to its gateway invariant; `sync`'s duplicate
  "`--check` stops here" now correctly runs through the step 6.5 hygiene scan;
  `intake` routes acceptance-criteria changes to `/steer:spec` (not `tracker-sync`,
  whose import takes an issue ref); `build` gains the brownfield guard (substantial
  code -> `/steer:adopt`, don't greenfield over a working app). (#272)
- **Changed:** context-cost pass on skill bodies - moved reference-grade prose out
  of SKILL.md bodies into its declared canonical home, leaving each skill an
  operative summary + a section-anchored pointer (behavior-preserving). The
  GitHub issue-field API recipes (GraphQL `setIssueFieldValue` input shape, the
  REST `X-GitHub-Api-Version: 2026-03-10` endpoint, option-id-vs-name, POST-not-PUT)
  moved from `tracker-sync` into `ISSUE-SCHEMA.md` §"Reading & writing issue
  fields"; the operative rules (single-source-of-truth, capability-degradation,
  ledger provenance, never-Projects) stay in `tracker-sync`. The `mise` lockfile
  runbook (duplicated in `init` ×2, `adopt`, `build`) now reduces to the one-line
  command + the `linux-x64`-mandatory caveat + a pointer to `CONVENTIONS.md`
  §Toolchain. The template-reconciliation semantics (`spec-scaffold`, `build`,
  `adopt`, `sync`) reduce to the diff command + additive-only rule + a pointer to
  `SPEC-FRAMEWORK.md` §"Template reconciliation". Removed the hand-maintained rule
  filename enumeration from `/steer:standards` (and its `check_standards` guard +
  tests) - "read every `*.md` under `rules/` in lexical order" already fully
  specifies the behavior. `audit`'s reconciliation section is left as the canonical
  full lifecycle (`ISSUE-WORKFLOW.md` §"Audit & drift" is the summary and defers to
  it) with a reciprocal cross-link, since its `resolution_mode` auto-close gating is
  operative safety detail.
- **Fixed:** the scaffold `.claude/settings.json` allowlist now pre-approves the
  hosted GitHub MCP server's current issue tools (`issue_write`, `issue_read`,
  `sub_issue_write`) instead of the retired `create_issue`/`update_issue`/
  `get_issue`/`add_sub_issue` names - so `/steer:issues` and `/steer:work` stop
  prompting on every issue mutation. (#264)
- **Fixed:** `allowed-tools` now match what each skill actually runs, closing the
  prompt-spam 3.8.0 set out to eliminate: `build` grants `mise run dev:*` and
  `pnpm dev*` (step 8), `sync` grants `git switch`/`checkout -b`/`mv` and its
  `scan-capabilities`/`scan-invocations`/`scaffold_reconcile` detectors, and
  `adopt`/`init`/`intake` - which shipped no `allowed-tools` - gain the routine
  read-only git inspection + `git switch`/`add`/`commit` set plus per-skill extras
  (`mise install`/`lock`/`npm view` for init/adopt; `mise run convert:doc`/`shasum`
  for intake). `protect`'s read-only `gh api` verification examples are unquoted so
  the `gh api repos/*` grant matches them; the PUT/PATCH writes stay un-granted and
  still prompt (rule 45 one-human checkpoint preserved - no push/PR/merge grants
  anywhere). (#266)
- **Changed:** trimmed the paragraph-length `description` frontmatter on eight
  skills (`work`, `tracker-sync`, `roadmap`, `report`, `protect`, `audit`,
  `intake`, `sync`) to purpose + primary trigger, moving protocol detail into the
  body. Claude Code concatenates `description` + `when_to_use` into the routing
  listing and truncates the combined text at 1,536 chars - `work`'s combined length
  was 1,708, so its trailing `when_to_use` trigger phrases were being silently
  dropped. All skills are now well under the cap (max 1,156). Copilot prompt
  artifacts regenerated. Added a `check_plugin.py` guard (+ tests) that fails any
  skill whose `description` + `when_to_use` exceeds the cap, and documented the
  mechanic in `AUTHORING.md`. **Note:** the originating issue proposed *removing*
  `when_to_use` on the premise it was unparsed; verification against the current
  Claude Code skills docs showed it **is** a recognized field appended to
  `description` for routing, so it was kept - removing it would have deleted
  routing signal, not saved context.
- **Changed:** hook hardening pass (all hooks stay POSIX sh, no jq, fail-open).
  Added `timeout` to every `hooks.json` entry (10s for SessionStart/PreToolUse,
  30s for the Stop hook) so a wedged `git` spawn can't stall session start / turn
  end for the 600s default. In `check-issue-before-mutation.sh`, hoisted the
  once-per-session marker **check** above the git-spawning hotfix/sync exemptions
  (creation stays past them, so it still marks only when it nudges).
  `check-issue-create-contract.sh` now reads the tool name via `steer_tool`
  (top-level `.tool_name`) instead of `steer_field`, so a Bash command whose text
  embeds `"tool_name":"...create_issue"` is no longer misread as an MCP create.
  `check-version-pins.sh` resolves `policy/versions.yml` from the work-tree root
  (honoring a repo-local stricter policy when editing from a subdir) and escapes
  the pin's dots before the allow-pin ERE match. Appended `| tr '\n\t\r' '   '` to
  the JSON sanitizers in four hooks so control chars can't break the hook JSON
  envelope. Removed the shadowed `mise.lock` entry from `lib/classify.sh`'s
  operations case (`*.lock` already classifies it as an exempt lockfile). Hook
  test harness: `run_hook` now records the hook's exit code and `assert_empty` also
  requires rc 0 (a hook that crashes before printing no longer passes as "silent");
  added fixtures for the tool-name, subdir-policy, dotted-pin, and control-char
  fixes (284 cases, was 279).
- **Fixed:** the issue-create contract guard (`check-issue-create-contract.sh`)
  now recognises the hosted GitHub MCP server's renamed write tool - `issue_write`
  (the successor to `create_issue`) matches the create pattern, while
  `sub_issue_write`/`add_sub_issue` (a relationship link, not a create) and
  comment tools are excluded - closing a silent enforcement gap on the current
  MCP path. Fixtures added. (#264)
- **Fixed:** `check-template-drift.sh` now resolves the work-tree root from the
  SessionStart payload cwd (like `check-open-questions.sh`), so drift detection
  works when Claude starts in a subdirectory instead of silently finding nothing.
  It also collapses the per-heading `grep` storm (O(features × headings) spawns at
  every session start) into a single `awk` per file pair, and gains fixture
  coverage (drift / reconciled / placeholder-skip / subdir cwd). (#270)
- **Fixed:** the hooks' no-jq JSON fallback (`lib/json.sh`) now unescapes
  `\n`/`\t`/`\r` with `awk` instead of `sed` - BSD sed (the macOS default, the
  exact environment the fallback exists for) emitted literal `n`/`t`/`r`,
  collapsing multi-line content to one line and letting a `# steer:allow-pin` on
  any line suppress version-pin denials on every other line. `NotebookEdit` is now
  a live matcher on the version-pin gate (`new_source` is inspected) instead of a
  dead entry. Fixtures added. (#271)
- **Fixed:** the always-on ruleset no longer teaches deprecated forms. Rules 10 and
  12 cite the canonical `# steer:allow-pin <reason>` version-pin bypass instead of
  the legacy `# pin-ok:`; rule 15 drops the phantom `pnpm deploy:nonprod`/`:prod`
  commands (no scaffold task defines them) in favour of merge-triggered promotion;
  the scaffold README quickstart adds the `mise trust` step the rule assumes; and
  rule 20 notes `/spec/reference` also holds materialized `/steer:reference` prose.
  Regenerated `copilot-instructions.md` accordingly. (#273)
- **Changed:** scaffold currency & coherence pass (all mechanical). Bumped stale
  action majors in the scaffold CI workflow (`actions/setup-node@v4->v6`,
  `github/codeql-action/upload-sarif@v3->v4`). Reworded the `infra/mise.toml`
  header, which contradicted the no-placeholder-lockfile policy - it now describes
  creating `infra/mise.lock` on first pin (`touch` -> `mise install` -> `mise lock`)
  instead of a "committed placeholder" that never ships. Aligned the Windows/WSL
  prose in the scaffold `README.md` and `reference/CONVENTIONS.md` with rule
  `10-stack` (WSL2 for CLI/IDE work; Git for Windows suffices on the Claude Desktop
  Code tab) instead of mandating WSL2 for everything. Added Node `20` to
  `policy/versions.yml` `node.denied` (EOL 2026-04; defense-in-depth below the ≥22
  floor). `MANIFEST.md`: noted the optional, not-installed `../github/agentic/`
  workflow; named all six on-demand `templates/spec/` templates
  (`build-status`/`productionization`/`source-manifest` were omitted); and
  documented why the `Bash(git add*.env)` deny stays narrow (variants are covered by
  `.gitignore` + the `git add --force` denies; widening to `.env.*` would re-block
  `.env.example`).
- **Changed:** bumped the re-listed `frontend-design` plugin pin in
  `.claude-plugin/marketplace.json` from `c91a6b6` to `423563c` (Anthropic's
  official v1.0.0 -> v1.1.0 refinement of the design-guidance skill). Referenced,
  not vendored - content is never copied here.

## 3.8.0

- **Changed:** agent-authored GitHub issues now render **clickable references**
  for POs. Every spec/code file path in an issue body (`Spec references`,
  `Affected specifications`, `Evidence`) is emitted as a Markdown link to the
  file on the repo's default branch (`REPO_BLOB_BASE/<path>`, with a `#L<n>`
  anchor when a line is cited) instead of grey, non-clickable inline code - the
  `steer:spec-path` marker stays the bare path, so marker-based dedup/reconcile
  are unaffected. Implementable kinds (feature · task · bug) also gain a visible
  **`Delivery`** managed-block heading that mirrors the otherwise-invisible
  `steer:pull-request` / `steer:branch` markers as a clickable `PR: #NN` /
  `Branch: ...` line, maintained by `/steer:tracker-sync link-pr` and `/steer:work`.
  Touches the `issue-bodies/*` templates, `ISSUE-SCHEMA.md` (new *Clickable
  references* convention + heading lists), `tracker-sync` (`create` renders
  links; `link-pr` updates the `Delivery` line), and `issues` (`materialize`).
- **Added:** `/steer:sync` now repairs **invocation hygiene** in a managed repo's
  live prose. A new read-only detector (`scripts/scan-invocations.sh`) derives the
  valid invocation surface live from the plugin (skill names, the
  `user-invocable: false` gateways, and the `reference` modes) and flags slash
  invocations in `CLAUDE.md` / `README.md` / the PR template that no longer resolve -
  legacy `/e22-*` prefixes, bare `reference`-mode invocations (rewritten to the
  `/steer:reference <mode>` form), calls to `user-invocable: false` gateways
  (routed to a front door), and unknown tokens. Sync auto-applies the deterministic
  rewrites read-then-propose on its PR branch and surfaces the rest for the dev; it
  never scans append-only/provenance prose (`spec/HISTORY.md`, reports, ADRs) or the
  marketplace id. A version-keyed one-shot ledger entry (`MIGRATIONS.md` v3.8.0)
  carries the `reference`-mode renames forward for already-adopted repos. Documented
  in `INVOCATION.md` -> "Drift detection & auto-repair". Closes the consumer-repo gap
  that the plugin's own `check_standards.py` only covered for the plugin itself.
- **Changed:** widened the scaffold `.claude/settings.json` `permissions.allow` so
  the dev/PO flow stops prompting on moves the rules already declare **autonomous**.
  The friction was never in `ask`/`deny` (that gate - `git push`, `gh pr create`,
  `gh pr merge` - is the deliberate one-human-checkpoint and is unchanged); it was
  in `allow` *gaps*. Now pre-authorized: the Rule-45 branch moves `git switch`,
  `git checkout -b`, plus `git fetch`, `git mv`, `git rm`, `git stash`; and the
  toolchain the PO/`build` flow drives itself - `mise install`, `mise lock`, and the
  **named** `mise run dev` (the `mise run:*` wildcard stays banned, so `mise run
  deploy` still prompts). `/steer:build` - which previously had **no** `allowed-tools`
  and so prompted a non-technical PO on every toolchain/branch command - gains the
  matching frontmatter grants, mirroring `/steer:work`. Bare `git checkout -- <file>`
  and every delivery verb remain gated. A new `check_standards.py` guard asserts the
  set stays under `allow` so it can't silently regress.
- **Fixed:** the scaffold `permissions.deny` rule `Bash(git add*.env*)` false-positived
  on `.env.example` - the one env file the scaffold deliberately ships and commits -
  blocking a legitimate `git add`. Narrowed to `Bash(git add*.env)` so it still denies
  the canonical secrets file while real secrets stay covered by `.gitignore` and the
  separate `git add --force` deny.
- **Fixed:** the SessionStart template-drift detector (`check-template-drift.sh`)
  no longer falsely flags every correctly-completed feature on every session. It
  did a verbatim heading match that included the seed `### Q-001 - [...]
  <!-- steer:placeholder -->` open-question block - but that block is by design
  rewritten or deleted once a feature has a real question or is fully specced, so
  the match never succeeded and each completed `intent.md`/`vision.md` was reported
  as "missing" a section it had legitimately filled in. The detector now skips
  headings carrying `<!-- steer:placeholder -->`, mirroring `check-open-questions.sh`,
  which already ignores the same marker. Resolves #231.

## 3.7.0

- **Added:** a **solo-trunk enforcement floor + graduation nudge** (#242). A new
  SessionStart hook `check-graduation.sh` fires only in solo-trunk and only when a
  local signal is present (a `prod`/`production` branch, a deploy workflow, or an
  `infra/` tree), nudging the owner to graduate to PR flow via `/steer:protect`;
  `/steer:audit` and `/steer:protect` add the networked confirmation (a second
  collaborator) and escalate when graduation conditions are met. The shipped
  `ci.yml` changed-line coverage gate now also runs on push to `main`, self-gating
  on the delivery-mode marker so it enforces the Definition-of-Done coverage floor
  in solo-trunk (which has no PR) while never re-gating a post-merge push in
  pr-flow. Rule 50 notes the floor.
- **Added:** an **advisory `spec-drift` CI job** in the shipped scaffold
  `ci.yml` - pure shell + git (no stack, no Python), it *warns* (never blocks)
  when a change touches application behavior (`apps/`, `packages/`, `src/`, ...)
  without updating a feature `contract.md` / `intent.md` or `spec/HISTORY.md`.
  Runs on PRs and on push to `main` (the only enforcer in solo-trunk). This is
  the machine surface of rule 55, now noted there. The repo's `actions` mise task
  also lints the scaffold template explicitly (previously unlinted). Resolves #243.
- **Added:** a published **Spec `Status:` <-> issue `steer:state` crosswalk** in
  `ISSUE-WORKFLOW.md` (the single authority for how the two state machines align,
  making `reconcile` deterministic), cross-referenced from both enum sections in
  `ENUMS.md` and from the `/steer:tracker-sync`, `/steer:spec`, `/steer:audit`, and
  `/steer:work` reconcile/transition steps. A new `check_standards.py` guard
  (`check_crosswalk`) fails the build if a `feature_status` or `issue_state` token
  is added to the registry without a matching crosswalk row. Resolves #244.
- **Added:** a hotfix / incident fast-path (`62-hotfix` rule + `/steer:work --hotfix`).
  A production incident is high-risk *and* time-critical at once - the lane is the one
  sanctioned speed lever, opened only on an objective entry condition (deployed
  production with real users/data **and** an active incident, not merely "urgent" work).
  It relaxes ceremony and ordering (issue filed after-the-fact on a `hotfix/<n>` branch,
  expedited single-reviewer) while keeping every human authority gate (push/PR/merge/
  deploy stay human-gated - the flag does **not** broaden `allowed-tools`), and requires
  a mandatory post-incident follow-up (backfill the issue, spec/ADR, `HISTORY.md`) so
  Definition of Done is deferred, never waived (#245). The issue-first hooks now exempt
  `hotfix/*` branches and reframe the Stop advisory as the follow-up reminder.
- **Changed:** slimmed the always-on router (`00-router.md`) - the ~17-line "bootstrap
  precedence" bullet collapses to a compact entry-routing decision that points at its
  canonical homes, with the developer dispatch nuance (announced-up-front, durable-
  decisions-wait-for-spine, prototype-changes-ceremony-not-scaffold) relocated into the
  `/steer:setup` skill. Removes a duplicate of the prototype mechanics already owned by
  Spec workflow, shrinking the injected context budget (#247).
- **Fixed:** the issue-first host-gate fallback is now stated once, in `ISSUE-WORKFLOW.md`
  -> "Host gating" (principle 3). The Authorization & confirmation block no longer restates
  the mechanic and its claim is corrected to match reality - the always-on `36-issue-first`
  rule and the issue-mutation hooks carry only a terse point-of-use reminder, not a second
  normative copy (#246).
- **Added:** `/steer:intake` - a front-door skill that absorbs a PO-supplied spec
  or roadmap **document** (docx/pptx/xlsx/pdf) into the spine. It version-stamps and
  commits both the original binary and a normalized Markdown extraction under
  `spec/sources/<source-id>/versions/<vNNNN-DATE>/`, `git diff`s the new extraction
  against the prior one to surface a structured *what-changed* report, then routes
  the real changes into intent/contract/vision/roadmap and the tracker by delegating
  to `/steer:spec-scaffold`, `/steer:tracker-sync`, `/steer:audit`, `/steer:roadmap`
  and `/steer:questions` - never clobbering human prose (conflicts become Open
  questions), appending a `spec/HISTORY.md` entry per absorbed change, and surfacing
  drift for a human rather than resolving it silently. Idempotent: re-running on an
  unchanged document (binary-hash guard) is a no-op, and a new version diffs only
  against the current latest. Conversion reuses the markitdown MCP server already
  shipped in `plugins/steer/.mcp.json`, with a new `mise run convert:doc` scaffold
  task as the deterministic on-disk path. Adds the `source-manifest.md` and
  `sources-readme.md` spec templates (the latter installed as `spec/sources/README.md`),
  a *Versioned source documents* section in the design-sources reference, and the
  router front-door row.
- **Changed:** context-hygiene (`rules/26-context-hygiene.md`, reference
  `CONTEXT-HYGIENE.md`) now tells Claude **not to offer saving findings to session
  memory**. Private auto-memory survives compaction but is invisible to the repo,
  the PR, and teammates - working notes, never the team's record. A session finding
  is routed to its canonical on-disk home **by type** (bug fix -> regression test;
  operational/behavioral fact -> app guide / `HISTORY.md`; unresolved bug/follow-up ->
  linked tracker issue; durable design decision -> the spine) and that capture is
  surfaced, rather than prompting "want me to remember this?". Closes the
  session-memory fallback that bypassed the existing testing/living-docs/issue-first
  routing.
- **Changed:** the scaffold `.claude/settings.json` now pre-authorizes the
  **read-only inspection** commands the skills run on every step - `git
  status/diff/log/show/branch/remote`, `gh pr view/checks/list/diff`, `gh run
  view/list/watch`, `gh repo view`, `gh label list`, `mise tasks`, and the named
  verify tasks `mise run check`/`mise run ci` - under `permissions.allow`.
  Previously only the write-side issue/commit verbs were allowlisted, so the
  read-heavy navigators (`/steer:next`, `/steer:audit`, `/steer:issues`,
  `/steer:sync`, `/steer:work`, `/steer:setup`) prompted on nearly every
  inspection step even though nothing risky was happening - the main source of the
  "asks for approval constantly" friction. The human-gated delivery surface is
  untouched: `git push`/`gh pr create`/`merge` stay under `ask`, force-push/
  `--no-verify`/`.env` adds stay under `deny`, and `mise run:*`/`gh api`/`gh:*`
  remain prompted by omission (an explicit `mise run:*` would have green-lit `mise
  run deploy`). `check_standards.py` now asserts the read-only set stays under
  `allow` and that `mise run:*`/`mise:*` never appear there, so the invariant can't
  silently regress. Existing repos pick the entries up additively on the next
  `/steer:sync` (the reconcile unions permission lists, never overwrites).
- **Changed:** the read-heavy navigator skills (`/steer:next`, `/steer:audit`,
  `/steer:issues`, `/steer:setup`, `/steer:sync`, `/steer:doctor`) now carry their
  own read-only `allowed-tools` grants, mirroring the model `/steer:work` already
  used - so inspection runs silently even in a repo that predates the scaffold
  allowlist above or was never bootstrapped. Side-effecting verbs stay prompted.
- **Added:** an `AUTHORING.md` note that permission rules match a *single* command
  string - chaining inspection with `&&`/pipes (`git status && git diff`) defeats
  every `allowed-tools` and scaffold-`allow` entry and still prompts. Skills must
  run inspection commands as separate invocations; this is the most common reason a
  repo that looks allowlisted still asks for approval.

## 3.6.0

- **Fixed:** `/steer:tracker-sync`'s native-issue-field recipes described a stale
  GraphQL shape that no longer matches GitHub's now-public-preview issue fields, so
  an agent following them verbatim built an invalid request and Priority/Effort/date
  values silently failed to write. `field-set` documented `setIssueFieldValue` as
  flat `issueId` + `fieldId` + value; the live mutation nests them in an
  `issueFields: [IssueFieldCreateOrUpdateInput!]!` list (`{ fieldId,
  singleSelectOptionId | dateValue | numberValue | textValue | multiSelectOptionIds
  | delete }`), with the single-select value passed as an option **id**. `field-get`
  now names the correct read connection **`issueFieldValues`** (the previously-vague
  "field-values connection" invited the non-existent `fieldValues` on `Issue`), its
  typed value variants, the `IssueFields` definition union, and `viewerCanSetFields`
  as the capability probe. The REST fallback path is corrected to
  `/repos/{owner}/{repo}/issues/{n}/issue-field-values` (was the legacy
  `/repositories/{repo_id}/...`, dropping the repo-id lookup) and now warns that the
  single-field write must use **POST**, never `PUT` (which replaces *all* of an
  issue's field values).

- **Fixed:** `template-reconcile.sh` (consumed by `/steer:adopt`, `/steer:build`,
  `/steer:spec-scaffold`) no longer reports the `### Q-001 - [...]` open-question
  seed as a "missing" anchor when a completed intent has filled it in or deleted
  it. Lines carrying the `steer:placeholder` marker are now stripped from both
  files before the structural diff, so finished `intent.md` / vision specs stop
  re-firing a false-positive reconciliation notice (issue #231).
- **Added:** `license` field (`Apache-2.0`) to the steer plugin manifest, matching
  the repository `LICENSE` now that the marketplace is published publicly.
- **Changed:** the marketplace repo `element22llc/e22-plugins` is now **public**,
  so the shipped `claude.yml` no longer needs a credential to clone it. Removed
  the GitHub App token-minting steps (`actions/create-github-app-token` +
  the `insteadOf` clone-auth rewrite) from `templates/github/workflows/claude.yml`;
  the `plugin_marketplaces` fetch now clones anonymously and `ANTHROPIC_API_KEY`
  is the workflow's only required secret. Updated the scaffold `README.md`,
  `MANIFEST.md`, `CAPABILITIES.md`, the `sync` skill's capability model
  (`in-ci-plugin-loading` no longer reports `wired-pending-secret` for a missing
  marketplace App), the docs `github-integration.md` and `launch-checklist.md` to
  match. Existing product repos keep working unchanged (the marketplace path is
  identical; their App credential, if set, still clones a now-public repo); the
  org `STEER_APP_ID` / `STEER_APP_PRIVATE_KEY` variable+secret and the shared
  GitHub App can be retired at the org's convenience.
- **Fixed:** bootstrapping an `app`-profile repo with a Python `apps/api` backend
  produced a circular, duplicated task graph - the root `package.json` carried a
  `dev:api` that shelled out to `uv run uvicorn`, the same `dev`/`dev:api`/`build`/
  `test` tasks were defined again in `mise.toml`, and `mise run dev` -> `pnpm dev`
  -> `pnpm dev:api` -> `uv run` looped between the two entrypoints (#222). The
  task-running convention is now explicit that delegation is **one-way** (a mise
  task may wrap a `package.json` script, never the reverse), that a `package.json`
  script never shells out to `uv`/Python, and that no task is defined in both
  files. A polyglot app's Python backend is a mise/`uv run` task, composed with a
  `[tasks.dev]` `depends = ["dev:*"]` fan-out - mise is the single, polyglot entry
  point. Tightened `rules/10-stack` (and the regenerated
  `copilot-instructions.md`), documented the pattern with a worked example in
  `CONVENTIONS.md`, extended `/steer:init` step 6, and shipped a commented
  `[tasks.dev]` orchestration block in the scaffold `mise.toml` so the bootstrap
  copies the correct shape instead of inventing a root-`package.json`
  `concurrently` script.

## 3.5.0

- **Fixed:** `/steer:build` (the non-technical PO flow) silently defaulted a solo
  PO with no developer into `pr-flow` on a `feat/*` branch, never offering
  `solo trunk (pre-MVP)` - the exact case the standards reserve solo-trunk for
  (#220). The PO flow had baked in the assumption that a separate developer would
  review the v0 PR; when the PO *is* the sole contributor that reviewer never
  exists and the v0 PR sits unmergeable. Step 1 now **asks the delivery mode**
  instead of assuming one: if the PO is the sole contributor with no MVP or
  deploy yet, it offers and recommends solo trunk (commit straight to `main`, set
  the `<!-- steer:delivery-mode=solo-trunk -->` marker, graduate via
  `/steer:protect`), mirroring the offer `/steer:init` Path B already makes. The
  choice now threads through the rest of the flow: prototype-mode builds commit
  to `main` with no `feat/*` branch in solo trunk (step 6), the step-10 handoff
  has no v0 PR (graduation is the gate), and the next-actions table recommends
  graduating rather than opening a PR. The standards floor (tests, contracts,
  Definition of Done) is unchanged in both modes.
- **Fixed:** SessionStart hooks and other surfaces told users to "Run
  `/steer:questions`" (and `/steer:roadmap`, `/steer:init`, ...) even though those
  skills were `user-invocable: false` - typing them was rejected by the harness
  (#219). The eight skills a user legitimately starts directly - `init`, `adopt`,
  `sync`, `questions`, `roadmap`, `doctor`, `tidy`, `reference` - are now
  **user-invocable** (a front door still auto-routes to them, so the slash menu
  stays intent-led). Only the two true internal gateways a parent always drives
  with context the user can't supply - `tracker-sync` and `spec-scaffold` - stay
  `user-invocable: false`; their stray user-facing mentions now route to a callable
  front door (`/steer:spec`). A new `check_standards.py` gate fails CI if any
  `user-invocable: false` skill is presented to a human as a bare imperative in a
  user-facing surface (hook notices, installed scaffold/spec docs). Copilot prompt
  files are generated for the eight newly-invocable skills; router/AUTHORING/README
  docs updated to match.
- **Fixed:** `/steer:build` no longer leaves the root living docs as template
  stubs after building a v0 (#221). Step 5 (scaffold the real app) now fills
  `ARCHITECTURE.md` (stack table + apps/packages map) and retires the
  `apps/README.md` "starts empty" line in the same change that establishes the
  stack; step 6 seeds and grows `DESIGN.md` from the implemented visual identity;
  and the step-10 handoff adds a doc-reconciliation backstop that confirms
  `ARCHITECTURE.md` / `DESIGN.md` / `apps/README.md` carry no leftover
  placeholders before the PR reaches the dev reviewer. The `Living docs` rule
  gains `DESIGN.md` as a tracked artifact and an explicit "retire now-false
  scaffold placeholder prose" clause, so the same upkeep holds across
  `/steer:init` and `/steer:work` too.

- **Changed:** Windows support is now **surface-aware** - native Windows + Git for
  Windows is a first-class path, **no WSL2 required**. `/steer:doctor` no longer
  treats `os = windows` as an unsupported host: when Git Bash is live it confirms
  the setup (the **Claude Desktop Code tab** runs steer's `sh`-invoked hooks and
  builds locally there - add Docker Desktop for services), and when no POSIX shell
  is found it points to **Git for Windows** for the Desktop path or **WSL2** for
  CLI/IDE development. The `Stack` rule's blanket "Windows -> develop in WSL2" is
  reworded to that split. New `docs/getting-started/windows-setup.md` (in nav),
  cross-linked from `installation.md` and `team-onboarding.md`.

- **Added:** AI-slop guardrails, split prevention/detection. **Prevention:** a new
  baseline pattern in `rules/85-practices.md` - *every import resolves to a declared
  dependency* (a plausible package name that isn't in the manifest is a hallucinated
  import, not a working one); the comment-slop side (decorative banners, restating
  comments) was already covered by `rules/87-output-discipline.md`. **Detection:** an
  **advisory** `ai-slop` job added to the scaffold CI (`templates/github/workflows/ci.yml`)
  that runs [`aislop`](https://github.com/scanaislop/aislop) (pinned `0.12.1`) and
  publishes findings to the Security tab as SARIF - `continue-on-error`, PR-only, never
  a required check. New scaffold config `aislop/config.yml` -> `.aislop/config.yml`
  (+ MANIFEST row) keeps the differentiated `ai-slop/*` rules on and turns down the
  security/complexity rules that duplicate the `ci` job's ruff/bandit/Biome/audit gates.
  Promote to a blocking gate (swap `scan` for `aislop ci`, set `ci.failBelow`) only once
  the tool earns trust / hits 1.0.

- **Scaffold fix:** the bundled `pnpm-workspace.yaml` now sets
  `confirmModulesPurge: false`. `mise deps` runs `pnpm install` non-interactively
  (no TTY), so whenever pnpm needed to rebuild `node_modules` from scratch - e.g.
  it was first created by a stray global pnpm of a different major than the
  mise-pinned one, or the store version changed - it aborted with
  `ERR_PNPM_ABORTED_REMOVE_MODULES_DIR_NO_TTY` instead of prompting, breaking
  `mise deps` on a fresh checkout. Auto-confirming lets the deps provider
  self-heal and converge `node_modules` onto the mise-pinned pnpm. The same file
  also gained a comment explaining pnpm 11's `minimumReleaseAge` supply-chain
  default (`ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION`) and how to regenerate a
  lockfile pinned under an older pnpm - both surface through `mise deps` because
  it auto-runs `pnpm install` before every task.
- **Guardrail:** stop a global version manager (nvm/asdf/volta/fnm) from silently
  shadowing mise's pinned runtimes - the root cause of the wrong-pnpm
  `node_modules` above. `/steer:doctor` (`scan-prereqs.sh`) now reports a
  `shadowed` status when `node`/`pnpm`/`uv` resolves to a non-mise path while mise
  is present, naming the conflicting manager and the fix. The always-on command
  rules and the scaffold README/quickstart no longer teach a bare `pnpm install`
  (which resolves to whatever is first on `PATH`): they route a manual install
  through `mise exec -- pnpm install`, lean on `[deps]` auto-install, and require
  `mise activate` to be sourced **after** any other version manager so mise wins
  `PATH`. `/steer:init` and the Copilot instructions were updated to match.
- **Docs:** named the **Claude Cowork no-install sandbox** limitation. Cowork runs
  in an Anthropic-managed Linux VM that can't install docker/mise/`gh` and doesn't
  read the plugin `.mcp.json`, so the shipped `${GITHUB_PAT}` `github` and
  local-process `markitdown` MCP servers don't work there - the "GitHub connector
  isn't working" symptom. `/steer:tracker-sync` now documents that on Cowork its
  MCP path only succeeds through the surface's **built-in GitHub connector**
  (Customize -> Connectors, repo-scoped: triage/label/comment/state work, org-level
  Issue Types and Priority/Effort fields degrade), with no `gh` fallback. New
  `docs/reference/known-limitations.md` -> "Claude Cowork's sandbox" section,
  cross-linked from `mcp-servers.md`; `CROSS-SURFACE.md` matrix/recommendations
  corrected (§4a) and its MCP verification item resolved.

- **Changed:** the scaffold `.claude/settings.json` now pre-authorizes the **full
  autonomous issue path**, not just the `gh` write verbs. `tracker-sync` is
  MCP-first, so the *preferred* create/manage path is the `mcp__github__*` issue
  tools - previously unlisted, so every autonomous create/update/comment prompted
  even though the `gh` equivalents were allowed (issue #180). The `allow` list gains
  the MCP issue tools (`create_issue` / `update_issue` / `add_issue_comment` /
  `get_issue` / `list_issues` / `search_issues` / `add_sub_issue`) plus the `gh`
  dedup/capability **reads** that run before every find-or-create
  (`gh issue list` / `gh issue view` / `gh search issues` / `gh auth status`). Net
  effect: an explicit "create an issue for..." / "add to the backlog" no longer
  prompts on each call, on whichever path the host takes. Delivery stays human-gated -
  `git push`, `gh pr create`/`merge` remain under `ask`, and `gh api`/`gh api
  graphql` (the mutation vector for fields/milestones/relationships, repo-delete, PR
  merge, branch protection) stays **prompted by omission**; `check_standards.py` now
  enforces both halves of this contract (the autonomous metadata surface present in
  `allow`, `gh api`/`gh:*` absent from it). Existing repos pick the new entries up
  additively via `/steer:adopt` reconcile (`scaffold_reconcile.py` unions permission
  lists).
- **Fixed:** `/steer:tracker-sync` `field-get` no longer claims native issue fields
  have "no REST path" - a stale absolute that contradicted the REST write recipe the
  sibling `field-set` op now documents. `field-get` keeps `gh api graphql` as its
  read path and points to `field-set` for the REST write.
- **Fixed:** the native-issue-field vs Projects-board-column trap is now named, and
  PO-directed field seeding has a documented route. When a Project v2 board surfaces
  Priority/Effort/dates, they appear as single-select **columns that look like
  editable Project custom fields but are API-locked** - `updateProjectV2Field` /
  `gh project item-edit` fail with `Only custom fields can be updated ...` and expose no
  option ids. `ISSUE-SCHEMA.md` (Projects-v2 boundary) and `/steer:tracker-sync
  field-set` now call this out explicitly and point all Priority/Effort writes at the
  **native issue field**, never the Projects API (the reverse - a genuine `Size`/
  `Iteration` custom field - stays on `gh project item-edit`). `field-set` gains a
  copy-paste **write recipe**: read options from `gh api /orgs/{org}/issue-fields`,
  then write via GraphQL `setIssueFieldValue` **or** the REST equivalent
  (`POST /repositories/{repo_id}/issues/{n}/issue-field-values`, value = option name,
  `X-GitHub-Api-Version: 2026-03-10`). `/steer:issues` triage and board now route an
  explicit PO "set/seed Priority/Effort" request straight to `field-set` (a human
  value, no floor ledger line, no escalate-only guard) - separate from the mechanical
  escalate-only floor. Closes a discoverability gap in PR #186, not a missing
  capability.

## 3.4.0

- **Added:** an Epic tier above features. A new `steer:kind=epic` parent tracking
  issue groups child features (and, transitively, their tasks/bugs) via native
  sub-issue links, so a goal spanning several features is one visible
  `Epic -> Feature -> Task` hierarchy in a Projects v2 view. `Type=Epic` is set only
  when the org enables that issue type; otherwise the epic stays a normal issue with
  the `steer:kind=epic` marker and its Type left unset (capability degradation,
  reusing the existing `set-type` pattern). Milestones remain release grouping - an
  orthogonal axis, not the epic aggregator. Adds the `epic` value to the
  `issue_kind` enum, a new `/steer:issues epic` mode (`--new` / `#E --add`),
  epic-aware `status`/`board`/`reconcile`, an `epic.md` issue-body template, and the
  epic lifecycle (`inbox -> exploring -> in-progress -> validate -> done`, completion
  derived from child rollup under PO confirmation). Epics are excluded from
  `/steer:next` arbitration (you act on their child features). `/steer:roadmap`
  notes epics are orthogonal to release milestones; `set-type` accepts `Epic` with
  per-Type-name detection.
- **Added:** issue-creation contract guard - a new `check-issue-create-contract.sh`
  PreToolUse hook that, in a `system: github` repo, nudges when an agent opens an
  issue with a raw create (`gh issue create`, `gh api ... POST .../issues`, a
  `gh api graphql` `createIssue` mutation, or an MCP create-issue tool) instead of
  routing through `/steer:tracker-sync create`. Non-blocking, fires once per
  session+repo, and stays silent when the payload already carries `steer:` markers
  (the contract-render path) or in the plugin's own source repo. Closes the gap
  where the issue-first nudge was blind to Bash and to issue creation.
- **Added:** `/steer:issues reconcile --all` now detects **contract-less issues** -
  open issues missing the machine-readable contract (no `steer:` markers and no
  `steer:managed` block, hence no `source:*` label and the default Type) - and
  reports them with a retrofit action, so a raw create that bypassed the
  point-of-action guard is still recoverable after the fact.

## 3.3.0

- **Changed:** the bundled scaffold `mise.toml` now declares task ordering with
  `depends` instead of a `run = ["mise run ..."]` chain - `dev:setup` -> `db:seed`
  -> `db:migrate` -> `docker:up`, so the chain runs in order and fails fast. The
  `15-commands` and `10-stack` rules gained a lean "mise is the single task entry
  point; declare ordering with `depends`/`depends_post`, never `mise run` chains"
  bullet, and the infra-profile `mise.toml` replaces its placeholder `echo`
  `dev:setup` with a real `terragrunt run-all init` plus a commented
  `[deps.ansible-galaxy]` provider example.
- **Added:** lockfile-aware auto-install of workspace dependencies in the
  scaffold - `[settings] experimental = true` plus `[deps.pnpm]`/`[deps.uv]`
  (`auto = true`), which run `pnpm install` / `uv sync` before any `mise run` /
  `mise x` but only when the lockfile changed, and only when the lockfile exists
  (so a single-language repo's other provider no-ops). Replaces hand-rolled
  install tasks. `CONVENTIONS.md` -> "Standard mise tasks" gains sections on
  declaring task ordering (`depends`/`depends_post`/`wait_for`), `[deps.*]`
  auto-install (incl. the `experimental` trade-off and `--no-deps` escape hatch),
  `sources`/`outputs` for file-producing tasks, and file tasks vs `scripts/`;
  the "why mise not package.json" prose is reframed as mise being the single
  entry *surface* (app scripts stay in `package.json`; mise tasks delegate).
- **Added:** knowledge-work mode for the always-on ruleset, hardening steer for
  Claude Cowork product-owner use. A new `steer_work_mode` classifier (in
  `hooks/lib/scope.sh`) detects a confidently non-code folder - no git work tree
  and no code/config markers within `maxdepth 2` (the typical Cowork case: a
  connected folder of specs/docs) - and classifies it `knowledge`; anything else,
  or any doubt, stays `code` (fail-safe - never silently drops a rule). In
  `knowledge` mode `inject-standards.sh` injects only the lean, always-on
  PO-relevant core and **skips every `inject-when`-marked rule** (none of the
  code/infra/tracker-scoped rules apply there), reclaiming context budget and
  cutting noise. The code-only rules `10-stack`, `15-commands`, `20-layout`,
  `22-housekeeping`, `24-worktrees`, `40-testing`, `41-coverage`,
  `45-commit-autonomy`, `50-definition-of-done`, `55-drift-gates`,
  `80-change-size`, `85-practices`, `99-end-of-session` gained an
  `inject-when=code-project` marker; the spec-workflow, decision-capture,
  living-docs, roles, issue-tracker, secrets, compliance and output rules stay
  always-on. Classification keys on a git work tree or any code/config/source
  marker within `maxdepth 2`, so `code`-mode behavior in a git repo is unchanged.
- **Added:** plain-language "standards are active" confirmation for non-technical
  Cowork users. In `knowledge` mode `orient-session.sh` (which fires on `startup`
  only, so it never re-fires on resume/clear/compact) tells the model to confirm,
  in one or two jargon-free sentences, that the org standards are loaded and that
  the user can just describe a goal rather than memorize `/steer:*` commands -
  closing the silent-injection trust gap where the rules load but a PO has no
  signal anything happened.
- **Changed:** make the guided PO build flow the reliable default for a
  non-technical owner who never types a skill name. `orient-session.sh` now
  steers deterministically back into `/steer:build` when an in-progress build is
  detected (a `spec/BUILD-STATUS.md` with an open handoff gate), so a returning PO
  resumes the flow instead of getting a blank "what do you want to do?"; it falls
  silent once the build is handed off (every gate box checked). `05-roles.md` now
  treats build as the PO **default posture** (not an opt-in) and names
  `/steer:spec` as the plain-language "work on the spec before building" step;
  `00-router.md` routes a non-technical owner's idea straight to `/steer:build`
  (bootstrap-inclusive) rather than raw `/steer:setup`.
- **Added:** the `/steer:build` flow gained an in-flow spec-iteration step - when
  the PO wants to sharpen a feature's spec before building it (explore edge cases,
  drive open questions down), the build skill runs `/steer:spec <id>` to iterate
  `intent.md`/`contract.md` in the same spec-only loop (no code written) and tells
  the PO plainly they can just say "let's work this out more first" without typing
  the command (`skills/build/SKILL.md`).
- **Fixed:** `check-unmanaged-repo.sh`'s greenfield nudge led a non-technical
  owner to raw `/steer:init`; it now leads with `/steer:build` (which runs `init`
  itself) and reframes `init`/`adopt` as the developer/existing-code paths. Added
  hook-test coverage for both hooks (the suite previously never exercised
  `check-unmanaged-repo.sh`).

## 3.2.0

- **Fixed:** rule `52-deployment.md` was gated `inject-when=has-iac`, so an
  app/service repo that deploys via GitHub Actions but has no `/infra` dir never
  received it - a dangling cross-reference from always-on `10-stack.md`, which
  tells the agent the promotion / prod-branch-gate rules "live there." The gate
  is now `has-iac|has-apps`: `inject-when` markers gained `|`-separated **OR**
  semantics (a rule injects when **any** listed predicate holds), so deployment
  rules now reach infra **and** app/service repos.
- **Fixed:** the `tracker-sync` skill `description` advertised a bare `link`
  operation its body never defines; replaced with the real ops it does
  (`link-parent`, `link-pr`, `link-related`, `link-blocked-by`).
- **Fixed:** scaffold `MANIFEST.md` pointed at nonexistent README "migration
  notes"; dropped the dangling phrase.
- **Fixed:** scaffold `CLAUDE.md` "New repo?" block omitted `context-hygiene`
  from the `/steer:reference` topic list - the fifth hand-maintained surface
  missed by the 3.1.0 menu sweep; now lists all four topics.
- **Fixed:** always-on `00-router.md` said `/steer:setup` hands off to
  `/steer:doctor` directly; `setup` actually reaches doctor via `init`/`build`
  when prerequisites are missing. Reworded the router line to match.
- **Added:** `check_standards.py` now walks `scaffold/` in reverse - every
  bundled file must appear in `MANIFEST.md`'s install-map, so a new scaffold file
  omitted from the map fails CI instead of silently never being installed.
- **Fixed:** the core bundled scaffold `mise.toml` carried a stale comment block
  instructing consumers to commit a placeholder `mise.lock` and "never delete
  it" - left over from before the placeholder lock was dropped, and a direct path
  into the mise-action@v4 placeholder-lock trap that breaks `mise install
  --locked` in a consumer's CI. The version-strategy comment now mirrors
  `profiles/infra/mise.toml` and `MANIFEST.md`: the scaffold ships **no**
  `mise.lock`, and `/steer:init` / `/steer:adopt` create and commit it on first
  run (`touch mise.lock && mise install && mise lock --platform ...`) - never an
  empty placeholder.
- **Changed:** single-sourced two cross-cutting rule concepts to cut the
  always-on token and per-change maintenance tax (#164). **solo-trunk** mechanics
  stay canonical in `45-commit-autonomy`; the full re-explanations in
  `30-spec-workflow` and `36-issue-first` collapse to a one-line pointer plus the
  single fact each adds, and `50-definition-of-done` trims its PR-gate exception to
  a pointer. **prototype-never-waives-scaffold/spine** stays canonical in
  `30-spec-workflow`; `00-router` keeps the routing imperative but drops the
  scaffold enumeration and hand-writing argument, pointing to Spec workflow. The
  `99-end-of-session` checklist cue and `36`'s prototype sentence are kept
  self-contained by design (acted on in isolation). No behavior change.

## 3.1.0

- **Fixed:** the `/steer:reference` topic menu omitted `context-hygiene` (the
  topic added this release) from four hand-maintained surfaces - the always-on
  `00-router.md` pointer, the `standards` skill's manual-load fallback,
  `README.md`, and `docs/reference/skills.md`. All four now advertise the full
  `conventions | traceability | design-sources | context-hygiene` set.
- **Changed:** **Lean two-layer scaffold (Core + Profile overlay).** The bundled
  scaffold is now organized **additively** instead of "install the flat app
  monorepo, then omit app-only files." `templates/scaffold/` root holds only the
  profile-agnostic **Core** (docs, dotfiles, `.claude`/`.vscode`, `policy/`, the
  version-pin scripts, the `/spec` spine, `mise.toml`, and - deliberately for
  every profile - `compose.yaml` + `scripts/worktree-env.sh`, the
  containerize-by-default surface). The Node project files (`package.json`,
  `pnpm-workspace.yaml`, `biome.json`, `configs/`, `packages/`) move to a shared
  **Layer 1** `profiles/_node/` baseline; per-type structure (`apps/`, `DESIGN.md`)
  moves to **Layer 2** `profiles/<type>/`. `node`/`python`/`uv` are now mandatory
  in the core `mise.toml` for **every** profile (the `infra` mise pins `node` too
  and sources `worktree-env.sh` - agent tooling needs the runtimes). Every Node
  profile is a pnpm workspace (monorepo-by-default), so `library`/`cli` get the
  workspace too. `/steer:init` and `/steer:adopt` now compose Core -> `_node`
  (Node stacks) -> profile overlay. The **installed** repo layout is unchanged, so
  no migration is required.
- **Added:** **Typed-by-default** is now a first-class always-on practice
  (`rules/85-practices.md`): static typing wherever the language supports it
  (`TS strict` / Python type hints + a checker), not just a default-stack detail
  buried in the conventions reference.
- **Changed:** The boundary-validation practice is now stated **language-
  agnostically** and the JS-only `Zod` name is removed from all rules and
  templates - validation is "every external input through a **defined schema**,"
  explicitly covering **config and data files (JSON/YAML)** alongside requests,
  API responses, and env vars. Default-stack tools (Drizzle, Next.js, Pydantic
  for the Python path) are still named where they belong; only the implication
  that Zod is the universal answer is gone. Touches `85-practices.md`,
  `templates/github/copilot-instructions.md`, `templates/reference/CONVENTIONS.md`,
  `templates/scaffold/CLAUDE.md`, `templates/spec/productionization.md`,
  `skills/adopt/PROCEDURE.md`, and `skills/reference/SKILL.md`.
- **Added:** **Repo profiles** - steer no longer assumes every managed repo is a
  Node/TS app monorepo. A repo now carries a `<!-- steer:profile=app -->` marker
  (or `infra`/`service`/`library`/`cli`) on the `CLAUDE.md` `## Profile` section,
  sibling of the delivery-mode marker; absent => `app` (back-compat). The
  **universal core** - mise toolchain pinning, the `/spec` spine, and
  stack-agnostic CI hygiene - is now installed for **every** profile, so a non-app
  repo (e.g. an Ansible/Terraform repo) is never skipped at bootstrap; only the
  stack-specific extras vary. `/steer:init` and `/steer:adopt` detect, confirm,
  and stamp the profile; `/steer:sync` back-fills `=app` when missing (idempotent
  ledger entry).
- **Added:** **`infra` profile** - Terraform/OpenTofu/Ansible/Pulumi repos get a
  tofu/terragrunt/ansible-flavored **root** `mise.toml`
  (`templates/scaffold/profiles/infra/mise.toml`) instead of
  `package.json`/`compose.yaml`, plus CI that auto-detects `*.tf`/`*.hcl` and
  Ansible layouts and runs `tofu fmt`/`ansible-lint` (no cloud credentials
  needed). New always-on rule fragment `rules/12-stack-infra.md` (injected when
  the repo does IaC). Dependabot gains a commented `terraform` ecosystem block.
- **Added:** rule-injection trait predicates `has-apps`, `has-compose`, and
  `has-iac` in `hooks/lib/scope.sh` (joining `has-infra`/`tracker-github`), and a
  `steer_repo_profile` reader in `hooks/lib/repo-root.sh`. Always-on rules gate on
  filesystem **traits**, never on the profile marker, so a repo's rule context
  always matches what is on disk (a monorepo with a nested `/infra` gets the infra
  fragment automatically).
- **Changed:** the bootstrap nudges (`check-unmanaged-repo.sh`,
  `check-code-before-spec.sh`) no longer frame the scaffold as `package.json` /
  build config - they state the universal core applies to every profile including
  infra/IaC, libraries, and CLIs, and that `/steer:init` picks the matching
  profile. Stack/layout/commands rules (`10`/`15`/`20`/`24`) note their defaults
  are the app/service profile's biases.
- **Added:** `/steer:sync` now detects an **undeclared delivery mode** via a new
  `delivery-mode-declared` capability in the capability map
  (`scan-capabilities.sh` + `CAPABILITIES.md`). A repo bootstrapped before
  solo-trunk existed (≤ 2.11.0) carries no `steer:delivery-mode=` marker on its
  `CLAUDE.md`, so the commit-autonomy and issue-first hooks silently fail open to
  `pr-flow` and a solo, pre-MVP dev never discovers solo-trunk - the solo-trunk
  offer lived only in `init`'s run-once interview, and `sync` carried the spine
  forward without re-asking. The scan reports `present-wired` when the marker is
  explicit, `mis-wired` when `CLAUDE.md` exists without it, `absent` when there is
  no `CLAUDE.md`. Repair is a **human decision** (like `backing-services-compose`):
  `sync` proposes splicing the scaffold's `## Delivery mode` section defaulting to
  `pr-flow` (matching the hooks' fail-open, so behaviour is unchanged) and
  surfaces the solo-trunk option, recommending it for a solo PO+dev with no
  MVP/deploy yet - it never picks the mode itself, and never edits an existing
  `## Delivery mode` section. Closes #193.
- **Added:** New always-on rule `26-context-hygiene` and a matching
  `/steer:reference context-hygiene` topic - guidance to delegate heavy, multi-phase,
  or search-heavy runs to subagents (a fresh context window by construction) and to
  persist durable run-state and task constraints in `/spec/**` files so they survive
  compaction, with a fallback recommendation to `/compact` or start a fresh session
  (with a pre-composed hand-off) only when the thread is genuinely overloaded. Honest
  about the boundary: a plugin/model cannot see context usage, trigger `/compact`, or
  start a session - only the user can. AUTHORING gains a matching skill-authoring note.

## 3.0.1

- **Fixed:** `hooks/lib/spine.sh` `steer_spine_state` misclassified a fully
  managed repo as `damaged` under zsh. The required-files loop relied on
  word-splitting an unquoted `${STEER_SPINE_REQUIRED}`, which POSIX sh does but
  zsh does not - so under macOS's default zsh the loop ran once over the whole
  string and the `[ -f ]` test failed. The `/steer:setup` skill sources this
  helper and runs it in the host shell, so the misfire routed healthy repos to
  the repair/sync path. Replaced the loop with shell-agnostic parameter
  expansion that behaves identically in sh, bash, and zsh.

## 3.0.0

- **Changed (breaking):** Merged the three reference-prose loader skills
  (`conventions`, `traceability`, `design-sources`) into one topic-driven
  `/steer:reference [conventions | traceability | design-sources]` skill (hidden,
  reached via `/steer:standards` or the model, as the originals were). Each topic
  loads the same bundled `templates/reference/*.md` as before. The three
  standalone skills are **removed**; use `/steer:reference <topic>`.
- **Changed (breaking):** Merged the `drift` skill into `/steer:audit` as a
  `spec` mode. `/steer:audit` now takes `[code | spec | all]`: `code` (default) is
  the existing whole-repo code-vs-standards health sweep, `spec` is the as-built
  `/spec`-vs-tracker-intent conformance audit (the former `drift`), and `all` runs
  both. The standalone `/steer:drift` is **removed**; use `/steer:audit spec`. All
  cross-references and the publish-drift handoff are rewired accordingly.
- **Changed (breaking):** Merged the `deliver` skill into `/steer:work` as a
  `--reviewed` flag. The standalone `/steer:deliver` is **removed**; run
  `/steer:work --reviewed` to wrap issue execution in the same review-gated loop
  (independent plan-gate review -> implement -> `/code-review` gate -> bounded fix).
  `deliver` already delegated governed implementation to `work`, so this drops the
  duplicate entry point; the shared protocol still lives in
  `templates/reference/REVIEW-LOOP.md`.
- **Added (ranking + roadmap dates):** `/steer:next` now reads each candidate's
  native **Priority** field and blocked-by edges during state reconstruction and
  orders within a safety level by the composite sort key (Priority first), saying so
  when issue fields are unavailable. `/steer:roadmap` now writes the human-confirmed
  **Start/Target date** native issue fields (via `field-set`) so a Projects v2
  roadmap lays out per-issue Gantt bars without Project-item mirroring - still never
  fabricating a date, capability-degrading to Milestone grouping alone when fields
  are unavailable.
- **Added (auto-set):** `/steer:issues triage` now **escalate-only auto-sets** the
  native Priority field from a closed, mechanical floor table (`risk:security` ->
  `Urgent`; an open blocking question gating the issue -> `High`; live-feature
  `spec-drift` -> `High`; blocks a `ready-for-dev` issue -> `Medium`). It sets
  `max(current, floor)` - never downgrades a human value, idempotent, and suppressed
  when the value differs from the agent's own `steer:priority-floor` **ledger** line
  (a human touched it) - a guard computable from the ledger + `field-get`, needing
  no field-change-actor read (the gateway exposes none). Effort/dates stay human-set
  (surfaced as
  field gaps, never auto-filled). `publish-audit`/`-drift`/`-findings` set the same
  floor on creation.
- **Added (board view):** `/steer:issues board` - a read-only backlog overview that
  shows the open issue set as one ranked (composite sort key from `NEXT-ACTIONS.md`),
  relationship-clustered, dedup-flagged, hygiene-flagged view. It ranks *issues* and
  defers the cross-workflow "single most critical thing" to `/steer:next`; it never
  writes (every fix routes to `triage`/the owning skill).
- **Added (gateway):** `/steer:tracker-sync` gains native issue-field + relationship
  ops - `field-get` / `field-set` (Priority/Effort/Start/Target date via the
  `setIssueFieldValue` GraphQL mutation; GraphQL-only, no `gh` REST path),
  `bootstrap-fields` (detect-and-report the org-level field definitions, never
  fabricate options - reports a `P0/P1`-style option mismatch and stops), and
  `link-blocked-by` (native issue dependency; degrades to a `depends-on` managed-block
  line, writing **one** representation so ranking never double-counts; informs but
  never sets `steer:state=blocked`). `link-related` now prefers the native edge for
  `depends-on`/`blocks`. `/steer:init` runs `bootstrap-fields` alongside
  `bootstrap-labels`. Field writes are GraphQL and remain host-gated (not added to
  the scaffold allow-list).
- **Added (foundation):** GitHub **native issue fields** are now first-class in the
  issue model. `issue_priority=Urgent|High|Medium|Low` joins the enum registry
  (`enums.registry` + `ENUMS.md`); `ISSUE-SCHEMA.md` reframes the Projects-v2
  boundary so Priority/Effort/Start/Target date are **writable issue attributes**
  (distinct from Project-*item* fields), documents the field-value-vs-managed-block
  **ledger** provenance and the no-managed-block-guard concurrency note, and
  `ISSUE-WORKFLOW.md` adds *issue fields* as a third capability-degrading axis
  (alongside Issue Types and native sub-issues). `LABELS.md` reverses the former
  "priority and effort are not tracked" stance - they are native fields, **never**
  `priority:*` labels. `NEXT-ACTIONS.md` defines the **composite sort key** (safety
  level first, then the Priority field as a *within-level* tie-break, then derived
  signals), and `/steer:next` golden fixtures pin that Priority never crosses the
  safety precedence. (Gateway ops, auto-set, board view, ranking, and roadmap dates
  land in follow-up changes.)
- **Added:** `/steer:setup` - one front door for getting a repo onto the
  standards. It detects the `/spec` spine state (via `hooks/lib/spine.sh`) and
  routes to the right path instead of making the user choose: greenfield
  `/steer:init`, existing-code `/steer:adopt`, or steady-state `/steer:sync`
  (running `/steer:doctor` first if the toolchain is missing).
- **Changed:** Decluttered the slash menu so the front doors are obvious. Eight
  skills are now `user-invocable: false` (hidden from the menu, still
  model-callable, reached through a front door): `init`/`adopt`/`sync`/`doctor`
  via `/steer:setup`; `tidy` via `/steer:audit`; `roadmap` via
  `/steer:issues`; `questions` via `/steer:spec`/`/steer:issues`; and the merged
  `/steer:reference` loader. The declutter itself removed no skills and broke no
  `/steer:<name>` reference - it is reversible.
- **Changed:** `rules/00-router.md` reorganized around the ~11 front doors with a
  compact "reached through a front door" note, and bootstrap precedence now routes
  through `/steer:setup`. `/steer:audit` now hands off to `/steer:tidy`, and
  `/steer:issues` surfaces `/steer:roadmap` for release sequencing.
- **Docs:** `AUTHORING.md` gains a "Skill vs. mode - hold the line on surface area"
  principle and the `/new-skill` helper gates new skills on it; `docs/` reference
  and getting-started pages lead with `/steer:setup`.
- **Changed:** Root housekeeping now **moves** a confidently-classified stray to
  its `/spec` home immediately, instead of waiting for a yes. Rule 22, the
  `/steer:tidy` skill, and `HOUSEKEEPING.md` reframe the policy: confident
  classification is the gate on the automatic move (`git mv`, filename
  preserved); **renames, deletes, and anything ambiguous stay gated** behind a
  confirmation. This removes the friction of being asked to approve obvious moves
  (the case that prompted it) while keeping the human boundary exactly where loss
  or judgment is at stake.
- **Added:** Specification / requirements documents (`.pdf`, `.docx`, decks -
  specs, briefs, RFP/SOW) are now named explicitly in the housekeeping taxonomy
  as source material destined for `/spec/reference/`, so a spec doc dropped at the
  repo root is reliably recognized and relocated rather than read as ambiguous.

- **Fixed:** Issue-first no longer dead-ends when the host blocks autonomous issue
  creation (#180). The bundled scaffold now pre-authorizes the tracker-metadata
  write verbs (`gh issue create`/`edit`/`comment`) under `.claude/settings.json` ->
  `allow`, so the documented find-or-create path is reachable in default-permission
  sessions; delivery (push/PR/merge) stays human-gated under `ask`/`deny`. Rule 36
  and `ISSUE-WORKFLOW.md` now name the host-gating case and route it gracefully
  (confirm with the user, or `!gh issue create` under their identity) instead of
  looping, and the `reconcile-issue-first.sh` Stop advisory acknowledges that a
  blocked create is a host gate, not a skipped step. `check_standards.py` locks the
  new allow-list entries.

## 2.14.0

- **Added:** `/steer:roadmap` - generates a release-milestone timeline for the
  `/spec` spine, viewable as a GitHub Projects v2 roadmap. It turns
  intended-but-unshipped work into milestone-grouped GitHub issues from two
  front-doors: `from-features` (target `intent.md`s not yet `live`) and `from-gap`
  (the expected-unbuilt `Missing`/`Partial` units `/steer:drift` separates from
  Done-but-Missing defects); plus a `sync` mode that reconciles the plan
  create-or-leave. A thin orchestrator - it delegates issue creation to
  `/steer:issues`, gap detection to `/steer:drift`, and routes all GitHub I/O
  through `/steer:tracker-sync`. It writes only native issue attributes (Milestone,
  links, labels, Type), proposes a dependency-ordered plan, and **never fabricates
  a date** - dates are human-confirmed. Per-issue Gantt bars via Project-side
  GraphQL fields are a deliberate future phase, out of scope here.
- **Added:** `/steer:tracker-sync milestone-ensure <title> [--due <date>]` -
  create-if-missing for a repo Milestone so `/steer:roadmap` can fill a release
  before attaching issues. The only op that creates a milestone; **strictly
  confirmation-gated**, never invents a due date, and **create-or-leave** on re-run
  (never overwrites a human-edited title/date).
- **Added:** `ISSUE-SCHEMA.md` now documents the **GitHub Projects v2
  compatibility boundary**. Native issue attributes - Issue **Type**, labels,
  assignees, milestone, and native parent/sub-issue links - are the surface a
  Projects board/roadmap reads, so steer issues are Projects-v2-compatible by
  construction. Project *custom* fields (Status, dates, iteration, priority,
  size) live on the Project **item**, set Project-side, and are never written
  into the issue; body markers are invisible to Projects, so `steer:state` stays
  canonical and is mirrored at most one-directionally by a Project Status field.
  `known-limitations.md` is reconciled (steer still does not automate a board).
- **Added:** `/steer:tracker-sync set-milestone #N <title>` sets or clears an
  issue's native GitHub **Milestone** for release grouping (MCP-first ->
  `gh issue edit --milestone`/`--remove-milestone` -> manual floor). The milestone
  must already exist - never fabricated; assignment is **on-demand**, not
  auto-managed. Milestone joins the tracker-metadata gateway boundary, and the
  `tracker.md` template documents the release-grouping convention.
- **Added:** `/steer:deliver` - runs a task through a review-gated execution loop
  (plan -> independent plan-gate review -> sign-off -> implementation
  **delegated to `/steer:work`** in GitHub-adopted repos, or direct in
  prototype/local mode -> independent `/code-review` code-gate -> bounded ≤2-round
  fix loop -> report). It orchestrates and reviews rather than owning a second
  governed-implementation path. New reference
  `templates/reference/REVIEW-LOOP.md` documents the protocol; `steer-reviewer`
  gains `/steer:deliver` as an explicit (never auto-delegated) caller for the
  optional code-gate standards check.
- **Fixed:** `/steer:work` pr-flow and the commit-autonomy rule now direct the
  first push of a new `issue/<n>` branch to set the upstream
  (`git push -u origin <branch>`), avoiding the `no upstream branch` failure
  (issue #172).
- **Fixed:** the bundled scaffold `claude/settings.json` now allowlists
  `Bash(git rev-parse:*)` (issue #170). Steer machinery runs `git rev-parse`
  constantly - `worktree-env.sh` (`--show-toplevel`, `--git-dir`,
  `--git-common-dir`) and the `work`/`report`/`protect`/`sync` skills all invoke
  it - but it was absent from the default allow list, so consumers hit a
  permission prompt on routine steer operations. `git rev-parse` is read-only and
  side-effect-free, so it joins `git add`/`git commit` in the pre-approved set.
- **Changed:** the point-of-action bootstrap nudge (`check-code-before-spec.sh`)
  now treats **scaffold** and **/spec spine** as two independent dimensions with
  different cadences (issue #171). The `/spec` spine is product-dependent, so its
  reminder still fires **at most once per session+repo**. The bundled **scaffold**
  (`mise.toml`, CI, PR template, `compose.yaml`, `.gitignore`) is
  product-*independent*, so its reminder is now **sticky**: it re-fires on each
  **new** feature file written while the repo has no root `mise.toml`, dedups
  per file so re-editing the same file never re-nags, and **self-clears** the
  instant a `mise.toml` lands (or the spine becomes managed). The scaffold clause
  names the concrete cost ("zero toolchain/CI/PR-template") so proceeding bare is
  unmistakable. Writing `mise.toml` itself is never scaffold-nudged. Previously a
  single non-blocking once-per-session nudge let a greenfield build proceed with
  none of the bundled scaffold; the nudge stays non-blocking but is now much
  harder to silently skip.
- **Changed:** the scaffold no longer ships placeholder `mise.lock` files, and
  the bundled CI workflow drops its "Drop placeholder mise.lock" step (issue
  #159). That step silently `rm`'d any lock failing a `grep` heuristic, which
  could degrade a real-but-malformed lock to an unpinned `latest` install - the
  exact non-reproducible state pinning exists to prevent. New model: a repo has
  **no `mise.lock` until `/steer:init`/`/steer:adopt` pins the toolchain**
  (`touch mise.lock` -> `mise install` -> `mise lock --platform ...`) and commits a
  *populated* lock. mise-action runs a plain unlocked `mise install` while no
  lock exists, and `--locked` (fails loudly on a bad lock) once one does - the
  comment-only placeholder state simply never occurs. `init`, `adopt`,
  `conventions`, CAPABILITIES, CONVENTIONS, the scaffold README/MANIFEST, and the
  toolchain-pin e2e assert are updated accordingly; never commit an empty /
  comment-only lock.
- **Changed:** the SessionStart ruleset is now **scope-aware**. A rule may
  declare `<!-- steer:inject-when=<token> -->` on its first line, and
  `inject-standards.sh` injects it only when that scope holds for the consumer
  repo - reclaiming context budget for rules that are dead weight where they
  can't apply. Applied to `36-issue-first` (injected only when `/spec/tracker.md`
  declares `system: github`) and `52-deployment` (only when an `/infra` directory
  exists); every other rule stays always-on, and the marker line is stripped
  before injection. **Fail-open:** a missing signal or an unknown token still
  injects the rule, so a typo never silently drops one. GitHub-tracker detection
  is now a single shared helper (`hooks/lib/scope.sh`), reused by the issue-first
  hooks (`check-issue-before-mutation`, `reconcile-issue-first`).
- **Added:** test **coverage** as a first-class standard, complementing the existing test-presence rules. New always-on rule `41-coverage` frames coverage as a *signal to find untested behavior, not a target* - cover the code you touch (critical paths, branches, error handling), keep it measured and visible, and treat a coverage drop on changed code as drift for human review; deliberately **no** global vanity threshold (ties to `95-not-the-gate`). `CONVENTIONS.md` gains a Coverage subsection with per-stack tooling (Vitest `--coverage` / `@vitest/coverage-v8`, `pytest-cov`, language-agnostic `diff-cover` for changed-line regression), replacing the dangling "coverage expectations are in the Testing rules" reference. The scaffold `ci.yml` now emits coverage when the tooling is wired and gates only the **changed lines** against the PR base via `uvx diff-cover` (fail-open when no report or base branch is available; floor tunable via `COVERAGE_DIFF_MIN`); `mise.toml` documents the coverage deps. Coverage lines added to the Definition of Done (`50`), the scaffold PR template, and the `productionization` gap-analysis table.

## 2.13.0

- **Fixed:** solo-trunk delivery mode no longer collides with issue-first. A managed repo can be solo-trunk **and** GitHub-adopted at once (`/steer:init` recommends solo trunk for solo greenfield *and* can configure a GitHub tracker), but rule 36, the Definition of Done, and the two issue-first hooks were blind to delivery mode - so a declared-trunk repo got every-session advisories telling it to open a PR / create an `issue/<N>` branch that solo-trunk explicitly relaxes, and the DoD required a PR that does not exist. Resolved by a single source of truth: a machine-readable marker (`<!-- steer:delivery-mode=solo-trunk|pr-flow -->`) on the product `CLAUDE.md` `## Delivery mode` section. `/steer:init` writes it, `/steer:protect` flips it to `pr-flow` at graduation, and a new `steer_delivery_mode` hook helper reads it (fail-open to `pr-flow`). In solo-trunk, issue-first **still holds** (the issue stays the audit-evidence anchor) - only the branch/PR ceremony relaxes: the PreToolUse and Stop issue-first hooks now keep requiring the issue but tell you to close it from the trunk commit (`Closes #N`) instead of opening a PR or an issue branch. Rules `36-issue-first`, `50-definition-of-done`, `45-commit-autonomy`, `30-spec-workflow`, and `00-router` reworded to match; calling work a "prototype" no longer purports to waive the per-feature issue - declaring solo-trunk mode is the only durable opt-out, and it drops the PR/branch, not the issue.
- **Fixed:** `/steer:work` and `/steer:build` are now delivery-mode aware, completing the solo-trunk thread that previously reached only the rules, hooks, `/steer:init`, `/steer:protect`, and `/steer:audit`. The router sends all "implement now" work to `/steer:work`, but `work` was unconditionally pr-flow - create an `issue/<N>` branch, write a `spec/.work` marker, open a PR - directly contradicting rules `36-issue-first`/`45-commit-autonomy`, which say a declared solo-trunk repo commits straight to `main` with no branch and no PR. `work` now reads the `## Delivery mode` marker once and, in solo-trunk, skips the branch/marker/PR and closes the issue from the trunk commit (`Closes #N`) while keeping issue-first, validation, managed-block progress, and the Definition of Done intact; completion semantics and the next-action recommendations read the trunk commit in place of the PR. `/steer:build`'s governed-mode delegation to `/steer:work` no longer presumes a per-slice PR. Deploy stays human-gated in both modes, and graduation to the PR flow remains `/steer:protect`'s job.
- **Changed:** router Intent->skill table disambiguates `/steer:work` vs `/steer:issues` - implementing a change *now* (with or without an issue number) routes to `/steer:work` (find-or-creates the issue, then implements); pure backlog management routes to `/steer:issues` - and adds a routable row for `/steer:doctor` ("command not found", mise/docker errors, fresh-machine setup), which previously had no entry in the routing table.
- **Added:** new always-on rule `52-deployment` - deployment & environments as a first-class standard. Defines branch-driven promotion (merge to `main` auto-deploys non-prod; a reviewed PR from `main` into a long-lived `prod` branch is the production approval gate and auto-deploys prod on merge), a review app per feature PR, an observability baseline (logs, metrics + alarms, error tracking, health checks, alerting), and rollback + expand/contract migrations. Detail in the scaffold `infra/README.md` and `/steer:conventions`.
- **Added:** `/steer:protect` and `policy/branch-protection.yml` now cover **additional protected branches** beyond the default (schema bumped to 2, additive - v1 policies stay valid). Ships a `prod` entry (required PR review, no direct push, no admin bypass) so the production gate is enforceable without GitHub Enterprise deployment-environment approvals. The skill protects the default branch plus each declared branch, reads/diffs/applies per branch, and reports a not-yet-created `prod` as informational rather than drift.
- **Changed:** secrets-at-rest default is now **SSM Parameter Store (`SecureString`)** - cheaper than Secrets Manager and sufficient for most needs - with Secrets Manager reserved for rotation / cross-account / large-or-binary values. Updated across `70-secrets`, `10-stack`, `60-high-risk`, `CONVENTIONS.md`, `TRACEABILITY.md`, and the scaffold (`infra/README.md`, `env.example`, `compose.yaml`, `gitignore`, `mise.toml`).
- **Changed:** scaffold `infra/README.md` release-flow section rewritten for the branch-based promotion model + review apps + an Observability baseline section; `ARCHITECTURE.md` cross-cutting concerns now enumerate the observability baseline, the deployment/environments shape, and the Parameter-Store secrets default for products to fill in.
- **Fixed:** `/steer:sync` no longer trips the issue-first hooks on its own
  sanctioned flow. The skill reconciles the materialized spine + scaffold (CI,
  `mise.toml`, `compose.yaml`, version-pin scripts, ...) on its own `feat/sync`
  branch - operations-class files that, on any other branch, the issue-first
  point-of-action nudge (`check-issue-before-mutation`) and the end-of-turn
  reconciliation advisory (`reconcile-issue-first`) both flag as needing a GitHub
  issue (rule `36-issue-first`). Both hooks now recognize `feat/sync` (and
  `feat/sync-<ver>` / `feat/sync/*`) as a plugin-maintenance branch and stay
  silent there - same rationale as the existing `/spec`-spine exemption, since
  sync carries the scaffold forward identically. The exemption is **flow-scoped,
  not path-scoped** (so a hand-edited `compose.yaml` on a feature branch still
  nudges) and is **withdrawn if app source changes** on `feat/sync`, surfacing a
  sync that violated its "structure only, never app code" contract. Rule
  `36-issue-first` documents the carve-out.

## 2.12.0

- **Added:** solo **trunk mode** for greenfield. `/steer:init` now offers it when one person is both PO and dev with no MVP yet - commit directly to `main` (no `feat/*` branch, no per-feature PR) until graduation, declared in the product `CLAUDE.md` `## Delivery mode` section. The scaffold, spine, tests, Definition of Done, and CI-on-push are unchanged; only the branch/PR ceremony relaxes (there is no second reviewer yet, so the PR gate has nothing behind it). **Graduate** to the normal `feat/*` + PR flow by running `/steer:protect` - which raises the server-side PR wall and ends the mode - the moment the MVP works, you first deploy, or a second contributor joins. `/steer:protect` (verify) and `/steer:audit` treat a declared-trunk unprotected `main` as intentional, not drift.
- **Added:** new always-on rule `31-decision-capture` - durable design decisions (stack, auth, data model, a locked MVP scope) belong in `/spec` (intent/contract/ADR), the single source of truth a teammate inherits; conversation and assistant memory are working notes, never the record. On a repo with no `/spec` spine, bootstrap (`/steer:init` / `/steer:adopt`) **before** persisting a decision, so it lands traceable in the bootstrap PR rather than memory- or chat-only.
- **Changed:** router bootstrap-precedence now directs that bootstrap be the **first move, announced up front** on a spineless repo - not a closing offer after a long scoping pass; the scoping dialogue folds into `/steer:init`'s own interview and durable decisions wait for the spine.
- **Changed:** `/steer:init` Path B step 1 now states that scoping a brief/spec happens **as the setup interview** and its decisions are captured into the just-created spine (ADR / `vision.md`), never left chat- or memory-only.
- **Added:** per-worktree runtime isolation so parallel Claude Code worktrees of
  the same repo don't collide on Docker containers/volumes or host ports. New
  scaffold `scripts/worktree-env.sh`, sourced by `mise.toml` (`[env]._.source`),
  derives a unique `COMPOSE_PROJECT_NAME` and a stable per-worktree host-port
  offset for `POSTGRES_PORT`, `WEB_PORT`, and `DATABASE_URL`; the primary checkout
  gets offset 0 (ports unchanged), so single-checkout dev is unaffected. Two
  agents can each `mise run docker:up` without clashing. Wired into `compose.yaml`,
  `env.example`, `.worktreeinclude`, and `MANIFEST.md`.
- **Added:** `docker:clean` mise task (down + volumes + orphans, scoped to the
  worktree's `COMPOSE_PROJECT_NAME`) for end-of-worktree teardown, and a new
  always-on rule `24-worktrees.md` that requires isolating runtime resources and
  tearing down services/dev servers before a worktree is closed - no leaked
  containers, volumes, or held ports. Added to the end-of-session checklist.
- **Added:** `worktree-port-isolation` capability to `reference/CAPABILITIES.md`
  and `scripts/scan-capabilities.sh`, so `/steer:sync` detects and repairs the
  deriver + mise wiring in already-adopted repos (applicable when the repo has a
  compose.yaml or a Node/Python stack).

## 2.11.0

- **Changed:** version-pin policy floors raised to track upstream end-of-life (automated by `version-policy-refresh.yml`): mongo 6->7, node 20->22, nginx 1.26->1.30. EOL floors only - what to pin (current stable) is still chosen live per the versioning rule; this just stops dead majors.
- **Added:** the **`context7`** MCP server now ships with the plugin
  (`plugins/steer/.mcp.json`), giving every steer session up-to-date,
  version-accurate library/API documentation on demand. It uses context7's
  **hosted HTTP transport** (`https://mcp.context7.com/mcp`) - like the `github`
  server there is no local process, package fetch, or runtime dependency, so it
  connects out of the box with **no token** (the anonymous free tier). A
  `CONTEXT7_API_KEY` is optional and only raises rate limits; export it and add an
  `Authorization` header in your own project `.mcp.json` (which merges additively)
  if you hit them. Documented in `reference/mcp-servers.md` and the scaffold
  `README.md`. It complements `markitdown`/`Read` (document conversion) by
  covering live library docs, not files you hand over.
- **Changed:** the `github` + `markitdown` MCP servers now ship with the
  **plugin itself** (`plugins/steer/.mcp.json`) instead of being scaffolded as a
  per-repo `.mcp.json`. Every repo that enables steer picks them up centrally and
  they refresh on `/plugin update` - no frozen per-repo copy to drift or
  reconcile. Each server still goes through Claude Code's per-server approval, and
  a repo may still add its own project `.mcp.json` for product-specific servers
  (it merges additively with the plugin's). Removed `templates/scaffold/mcp.json`
  and its `MANIFEST.md` row; updated `/steer:init`, `/steer:adopt`,
  `/steer:tracker-sync`, the scaffold `README.md` / `mise.toml`, and the docs
  `reference/mcp-servers.md`. A **v2.11.0 migration** (`MIGRATIONS.md`) has
  `/steer:sync` remove the now-redundant repo-local `.mcp.json` (or just the
  duplicated `github`/`markitdown` keys, preserving product-specific servers) from
  repos bootstrapped before this change.
- **Fixed:** corrected the Cowork hook-firing guidance in the `standards` skill,
  the `00-router` rule, and the scaffold `copilot-instructions.md` template. They
  no longer claim plugin hooks "don't fire in Cowork" (the superseded position,
  which cited a since-closed upstream issue). The scope now matches
  `known-limitations.md` / `CROSS-SURFACE.md`: hooks run on Claude Code (CLI, IDE
  extensions, Desktop *Code* tab) **and in Cowork**; only the Desktop *Chat* tab
  and claude.ai web chat lack them - which is where `/steer:standards` remains the
  load-by-hand fallback.
- **Fixed:** reconciled the branch-naming guidance in the `45-commit-autonomy`
  rule with `/steer:work` - the rule now points to the repository's configured
  convention and the issue-first `issue/<number>-<slug>` default instead of
  asserting `feat/*` / `fix/*` flatly.

## 2.10.0

- **Added:** documented **VS Code as the default editor** and the
  extension-driven workflow for adjacent activities (database browsing/queries,
  Terraform/HCL, GitHub Actions, ShellCheck, `.env`). The scaffold already
  shipped `.vscode/extensions.json` + `settings.json`, but the standards prose
  was silent on the convention. A lean pointer now lives in the always-on Stack
  rule (`10-stack.md`), the full rationale in the Conventions reference
  (`CONVENTIONS.md` -> "Editor & IDE", surfaced via `/steer:conventions`) - framed
  as a default bias, not a mandate, and clarifying that an editor DB extension is
  for ad-hoc dev browsing, not a second app data-access path (the ORM still owns
  that).
- **Fixed:** bootstrap now commits a `mise.lock` that passes CI on the first run.
  Previously `/steer:init` / `/steer:adopt` / `/steer:build` told the dev to run
  `mise install` and commit the lock, but `mise install` only records asset URLs +
  checksums for the **host** platform. A repo bootstrapped on macOS therefore
  committed a lock with no `linux-x64` entries, and the very first CI run failed at
  `Setup mise` with *"No lockfile URL found ... on platform linux-x64 (--locked
  mode)"* - mise-action enables `--locked` whenever a lock exists. The pin step in
  all three skills (plus the reference `CONVENTIONS.md`, `/steer:conventions`, and
  the scaffold `mise.toml` / `mise.lock` / `README.md` / `infra/*` / `MANIFEST.md`)
  now runs **`mise lock --platform linux-x64,macos-arm64`** after `mise install`
  (linux-x64 mandatory for CI; add `macos-x64` / `linux-arm64` / `windows-x64` for
  other dev platforms) and verifies the lock holds a `platforms.linux-x64` `url` +
  `checksum` block - not just `[[tools.*]]` version entries, which still fail
  `--locked`. (#122)
- **Fixed:** `/steer:init` no longer mislabels the greenfield bootstrap PR as
  "the productionization gate." A greenfield bootstrap ships scaffold + an empty
  spec spine with no app to harden, so its dev-review PR is the **bootstrap/setup
  gate** (brings the repo under the standards, lets spec-first work begin on
  `main`), not productionization. Productionization stays a later, per-app event -
  the `/steer:build` v0 handoff or `/steer:adopt`, where real code is triaged
  into `/spec/PRODUCTIONIZATION.md` before a production deploy. Path B step 7 now
  says so explicitly and tells init to frame the PR body / HISTORY entry as the
  bootstrap gate. (`/steer:build` and `/steer:adopt`, which inherit real code,
  are unchanged - their productionization framing is correct.)
- **Changed:** normalized the bullet markers in the `SPEC-FRAMEWORK.md` reference
  template to dashes, so the whole `templates/reference/` set uses one consistent
  list style. Prose-only; no behavioral change.
- **Added:** GitHub Copilot support now covers **VS Code**, not just the CLI. The
  always-on standards already reached VS Code via the same
  `.github/copilot-instructions.md` (read natively); the skills now ship too, as
  generated `.github/prompts/steer-<skill>.prompt.md` prompt files, surfaced in
  Copilot Chat as `/steer-<skill>` slash-commands. Generated from `skills/` by
  `mise run gen:copilot` (new `scripts/gen_copilot_prompts.py`), kept honest by a
  drift gate (`scripts/check_copilot_prompts.py`, in `plugin-check`), installed by
  `/steer:init` / `/steer:adopt`, and mapped in the scaffold `MANIFEST.md`. The
  bundled `.vscode/settings.json` enables instruction- and prompt-file reading
  explicitly. Prompt files are intent capsules (purpose / when-to-use / arguments),
  not verbatim skill bodies - the authoritative procedure stays in the plugin. Docs,
  manifests, and the scaffold MANIFEST are reframed from "Copilot CLI" to
  "Copilot (CLI + VS Code)".
- **Fixed:** the Copilot manifests (`.github/plugin/plugin.json` and
  `.github/plugin/marketplace.json`) had drifted to `2.8.1` behind the plugin's
  `2.9.0`. Both are realigned, and `check_plugin.py` now gates their version
  against `.claude-plugin/plugin.json` (the release helper bumps all three) so the
  Copilot marketplace can no longer silently lag a release.
- **Added:** `/steer:doctor` - a prerequisite detector + confirmation-gated
  installer that takes a blank or half-set-up machine to the point where
  `/steer:init`, `/steer:build`, and `mise run dev:setup` work. It runs a new
  read-only `scripts/scan-prereqs.sh` (detects host OS and git / mise / Docker /
  the mise-managed node/pnpm/uv, with `compose.yaml`- and stack-aware
  conditionality), reports status plainly, and installs the scriptable tools
  (mise, then the runtimes via `mise install`) on the user's yes - handing over
  manual instructions for the GUI/host steps a skill cannot script (Docker
  Desktop, Windows->WSL2). `/steer:build` and `/steer:init` now delegate their
  toolchain setup here instead of carrying their own copies, closing the
  dev-path gap where `/steer:init` previously assumed `mise` was already
  installed. `rules/15-commands.md` and the scaffold README dev quickstart now
  point at it.

## 2.9.0

- **Changed:** hardened greenfield bootstrap precedence so a **prototype** can no
  longer be read as an escape hatch from the bundled scaffold and `/spec` spine.
  The observed failure: a brand-new repo with the plugin active, asked for a
  "quick prototype", got a from-scratch `package.json` / `vite.config` / `tsconfig`
  and **no** `mise.toml` / `compose.yaml` / CI / PR template and no `/spec` - the
  session treated its own "quick prototype" framing as license to skip bootstrap
  entirely. Both bootstrap hooks had fired correctly; the gap was that nothing
  refuted the "prototypes are exempt" reading, and every nudge framed the harm as
  "skipping the spec" rather than "hand-rolling scaffold-equivalent files instead
  of installing the bundled scaffold." Now the router rule (`00-router.md`) and
  the Spec-workflow rule (`30-spec-workflow.md`) state explicitly that
  "prototype" / "quick" / "throwaway" relax spec *depth* and *ceremony*, never
  *whether* the bundled scaffold and `/spec` spine exist; both bootstrap hooks
  (`check-unmanaged-repo.sh`, `check-code-before-spec.sh`) now name the scaffold
  dimension and the prototype non-exemption in the context they inject; and the
  `build` skill's "Prototype/local mode" bullet spells out that it relaxes only
  issue/PR/approval ceremony, not the scaffold or spine.
- **Added:** GitHub Copilot CLI target - skills + a gate hook (Phase 2). A
  Copilot-specific plugin manifest (`plugins/steer/.github/plugin/plugin.json`,
  which Copilot prefers over `.claude-plugin/`) loads steer's skills via the
  cross-tool `SKILL.md` standard and points hooks at a Copilot-native
  `hooks/copilot-hooks.json` - so Copilot no longer falls back to Claude's
  `hooks/hooks.json` (whose fail-closed `preToolUse` semantics could otherwise
  block edits). The version-pin policy gate is ported as a soft `ask`:
  `check-version-pins.sh` emits Copilot's flat `permissionDecision` envelope when
  invoked with `STEER_HOOK_TARGET=copilot`, leaving the Claude `deny` path
  untouched. Skill tool-permission scoping (`allowed-tools`/`disallowed-tools`)
  is inert on Copilot and skill bodies remain Claude-centric - documented in
  `docs/concepts/copilot-support.md`. Subagents are not ported.
- **Added:** GitHub Copilot CLI target (prototype, standards-only). The org
  engineering standards now reach Copilot CLI users as a generated
  `.github/copilot-instructions.md`, concatenated from the same
  `plugins/steer/rules/` that Claude Code receives via the SessionStart hook -
  Copilot has no context-injecting hook, so the rules ship as its primary
  always-on custom-instructions file (chosen over `AGENTS.md`, which Copilot
  merges with `CLAUDE.md` and which Claude Code ignores). New
  `scripts/gen_copilot_instructions.py` (+ `mise run gen:copilot`) builds the
  committed artifact under `templates/github/`; `scripts/check_copilot_instructions.py`
  (wired into `plugin-check`) fails the build if it drifts from the rules.
  `/steer:init` and `/steer:adopt` install it (overwrite-managed); a Copilot
  marketplace manifest lands at `.github/plugin/marketplace.json` (steer only).
  Skills, gate-hooks, and agents are deferred to later phases.
- **Added:** `/steer:issues brainstorm` and `capture` now treat the **existing
  issue corpus as required context**. Before synthesizing, both search open *and*
  closed issues (via `/steer:tracker-sync search`, by topic and its alternatives)
  for issues the current one **overlaps, depends on, or conflicts with** - the
  case a relationship-blind brainstorm misses (e.g. a Cognito-hosting discussion
  that ignores a pending `better-auth` migration issue). Discovered connections
  are surfaced in the AI-synthesis comment and recorded as cross-links; conflicts
  and supersessions are flagged for a human, never auto-resolved. Previously the
  only guidance was a single "find overlapping features/issues" clause with no
  mandate to search the corpus and nowhere to record what it found.
- **Added:** a `Related issues` managed-block heading (feature / task / bug) in
  `ISSUE-SCHEMA.md` and the issue-body templates, holding `#N - <relationship>
  (why)` lines. The `#N` mention auto-creates GitHub's native backlink, so the
  relationship is honest about GitHub having no typed relationship beyond
  parent/sub-issue. Omitted entirely when there are no related issues.
- **Added:** `issue_relationship` controlled vocabulary (`relates-to` ·
  `depends-on` · `blocks` · `conflicts-with` · `supersedes` · `superseded-by`) in
  `enums.registry` + `ENUMS.md`, and a `link-related #N <other> <relationship>`
  operation in `/steer:tracker-sync` that records the cross-link (with optional
  reciprocal line on the other issue) idempotently, MCP-first -> `gh` -> manual.
- **Changed:** `/steer:work finish` now watches CI to conclusion after pushing
  (`gh pr checks --watch`) and fixes a red build as part of the same unit of work,
  rather than stopping at PR-open. The agent hands the reviewer a green PR instead
  of a running or red one. Previously nothing instructed the agent to monitor CI,
  so a failing build sat unnoticed until a human poked it. The post-push CI watch
  is reflected in the `## Recommended next actions` table (new `CI running` /
  `CI red` / `CI green, awaiting review` rows), in the Commit-autonomy and
  Definition-of-Done rules, and in `NEXT-ACTIONS.md` (active CI-watch is now a
  concrete agent step with a command, distinct from the passive "wait for a human
  to merge" non-command step).
- **Added:** the `work` skill pre-approves read-only CI-status commands
  (`gh pr checks`, `gh run view`, `gh run watch`) so the post-push watch runs
  without a permission prompt per poll. `git push`, `gh pr create/edit/merge`,
  `gh api`, and destructive git stay human-gated exactly as before - watching CI
  and fixing red is finishing the work, not crossing the merge gate. The detached
  case (user stepped away) is documented as an opt-in `/loop` over `gh pr checks`;
  steer ships no background poller.

## 2.8.1

- **Fixed:** `/steer:build` referenced the spec-framework reference with a
  lowercase filename (`templates/reference/spec-framework.md`); the file on disk
  is `SPEC-FRAMEWORK.md`. The link resolved on case-insensitive macOS but broke
  on Linux/CI - i.e. in the consumer repos the skill targets. Corrected both
  occurrences to the canonical uppercase name.
- **Fixed:** the four read-only Tier-1 skills `conventions`, `traceability`,
  `standards`, and `design-sources` were missing the `disallowed-tools: Edit,
  Write, NotebookEdit, EnterWorktree` declaration that `AUTHORING.md`'s Tier-1
  list requires (and that `audit`/`drift`/`next` already carried). Added it to
  all four so the read-only permission boundary is declared consistently.
- **Fixed:** the `/steer:standards` `when_to_use` claimed plugin hooks "do not
  fire" on Claude Cowork and the desktop app. Per the June-2026-validated surface
  map, Cowork *does* run hooks and only the chat-only surfaces (Desktop Chat tab,
  web chat) don't. Corrected the trigger guidance to match.
- **Fixed:** `/steer:sync` (and `/steer:adopt`) no longer produces a
  contradictory `.claude/settings.json` where the same permission pattern lands
  in two precedence tiers - e.g. `Bash(git push)` in both `allow` and `ask`.
  The `scripts/scaffold_reconcile.py` JSON merge unioned each permission list
  independently, so when a repo had locally allow-listed `git push` and the
  template carries it in `ask`, the merge appended to `ask` while leaving the
  `allow` copy in place. The reconcile now de-conflicts the `permissions`
  block after merging: each pattern is kept only in its most-restrictive tier
  (precedence **deny > ask > allow**) and dropped from the others. This both
  prevents a sync from manufacturing the contradiction and heals one already on
  disk; effective behavior is unchanged because the surviving tier is the one
  that already governed.
- **Fixed:** the bundled `scripts/scan-version-pins.sh` no longer fails an
  adopting repo's own `ci` shellcheck step. The policy-violation message embeds
  the literal markdown `` `# steer:allow-pin <reason>` `` whose backticks tripped
  ShellCheck **SC2016** in consumer repos (which carry the verbatim script and the
  scaffold's shellcheck step but not this repo's `.shellcheckrc`). Added a
  targeted `# shellcheck disable=SC2016` directive on that one line - scoped to the
  single false positive so every other check stays on - rather than a repo-wide
  `.shellcheckrc` or a severity downgrade that would weaken the gate. Synced
  byte-identically into the scaffold copy.

## 2.8.0

- **Fixed:** low-severity audit nits. The no-jq `steer_field` fallback in
  `hooks/lib/json.sh` now mirrors jq's precedence - it searches the post-`tool_input`
  slice before the whole document, so a same-named top-level decoy field can't be
  picked (now covered by the hook suite, which forces the no-jq path). The
  `check-version-pins` hook sanitizes the one interpolated value before embedding
  it in its JSON reason, matching the sibling point-of-action hooks. Scaffold docs
  fixed: the markitdown server is attributed to `uvx markitdown-mcp` (not a
  non-existent bundled `packages/markitdown-mcp`), and the `spec/design/README.md`
  template is retitled "Design exports" so it no longer collides with the
  `source.md` provenance file (both were titled "Design source").
- **Fixed:** the `/steer:standards` skill's rule enumeration was missing
  `36-issue-first`, `87-output-discipline`, and `97-self-report` - three always-on
  rules a reader of the list would have believed weren't part of the operating
  manual. Resynced to all 24 `rules/*.md` files. (Repo-side, a new
  `check_standards.py` guard now fails CI if this list - or the CLAUDE.md skill
  list or CROSS-SURFACE.md's rule count / SessionStart hook roster - drifts from
  disk, so the class of bug can't recur.)
- **Added:** new always-on rule `87-output-discipline.md` curbing generated noise -
  comments are the exception (reserved for the non-obvious *why*), and prose
  responses stay tight (lead with the result, skip self-narration). Backed by a
  matching "comments carry weight" pattern and a "noise comments" anti-pattern in
  the `/steer:conventions` reference prose. Reins in Claude's default verbosity,
  which steer's standards previously never governed.
- **Changed:** standardized file naming so one convention governs each file class.
  Renamed `scripts/scaffold-reconcile.py` -> `scaffold_reconcile.py` (Python is
  `snake_case`) and the reference doc `spec-framework.md` -> `SPEC-FRAMEWORK.md`
  (reference prose is `UPPERCASE.md`, matching its siblings), updating every
  `${CLAUDE_PLUGIN_ROOT}` invocation, markdown link, and prose path reference.
  Both are **plugin-internal** - `scaffold_reconcile.py` runs from the plugin
  root and `SPEC-FRAMEWORK.md` is read in place - so neither is materialized into
  product repos and `/steer:sync` needs no migration entry. The convention is now
  documented in `AUTHORING.md` (Cross-cutting conventions). (Repo tooling
  `scripts/delivery_gates.sh` -> `delivery-gates.sh` rides along; not shipped.)
- **Changed:** bumped the GitHub Actions pinned in the scaffold workflow templates
  to current majors - `actions/checkout` `@v6` -> `@v7` (`ci.yml`, `claude.yml`) and
  `dependabot/fetch-metadata` `@v2` -> `@v3` (`dependabot-auto-merge.yml`). Both are
  runtime-only majors (Node 24 runner); no input/output contract change, so
  consumer repos that re-scaffold pick up supported action versions. (`mise-action@v4`,
  `create-github-app-token@v3`, and `claude-code-action@v1` were already current.)
- **Changed:** the version-pin policy is now a pure **EOL floor**. Dropped the
  `recommended` field from `policy/versions.yml` and the advisory ("supported but
  behind the target") verdict from the hook and `version-policy.sh`. The
  `recommended` tier duplicated the live versioning rule (verify current stable
  in-session) and silently rotted - nothing checked it against latest stable. The
  policy now carries only `minimum_supported` + `denied`, and the hook is
  deny-or-silent. **What** to pin is still decided live; the file only blocks dead
  majors. No new deny: a pin that was merely "advised" before is now silent.
- **Changed:** `version-policy-refresh.yml` now **opens a PR that raises stale
  floors** instead of filing an advisory issue. `check-policy-freshness.sh` gained
  a `--write` mode that computes each floor as the lowest cycle still supported
  upstream (endoflife.date), at the floor's existing granularity, **bump-up-only**
  (a deliberately stricter-than-EOL floor is preserved), and edits both
  byte-identical `versions.yml` copies idempotently. The workflow appends a
  `CHANGELOG` entry and opens/updates a human-reviewed PR (`contents: write` +
  `pull-requests: write`). endoflife.date is still consulted *only* here, off the
  enforcement path. (Caveat: token-opened PRs don't auto-run CI; the reviewer
  re-triggers it before merge.)
- **Fixed:** stale `CONVENTIONS.md` enforcement prose - it still described the old
  design that "resolved current stable from the endoflife.date API at write time."
  Rewritten to describe the deterministic floor, the live rule as the version
  *chooser*, the `# steer:allow-pin` marker (was `# pin-ok`), and the auto-refresh PR.
- **Added:** an optional `created: YYYY-MM-DD` field on the `### Q-NNN`
  open-question contract (spec-framework, `feature-intent.md` / `vision.md`
  seeds, `ENUMS.md`). It records when a question was raised so staleness can be
  measured; it stays optional - when absent, the SessionStart hook ages the
  question from its heading's `git blame` date instead.
- **Changed:** the `check-open-questions.sh` SessionStart hook now **escalates a
  stale question** - a `blocking`, still-open, un-promoted question older than 14
  days gets its own loud line naming the feature, `Q-NNN`, owner role, and age,
  so it can't rot unseen. Age math runs in awk (days-from-civil) so it never
  depends on GNU-only `date -d`; `STEER_TODAY` overrides "today" for tests. The
  hook only *detects* staleness - issue creation stays on the human-gated
  `/steer:questions -> /steer:issues` path.
- **Changed:** promoting a spec question now resolves its `owner:` role to a
  GitHub assignee via a new `owners:` map in `spec/tracker.md` (`shared` -> product
  **and** development; a blank row -> unassigned + `needs:triage`). `/steer:questions`
  treats hook-flagged staleness as a promotion trigger; `/steer:spec validate`
  fails a malformed `created:` and warns on a stale un-promoted blocking question.
- **Fixed:** the scaffold's `policy/branch-protection.yml` is now byte-locked to
  the plugin's bundled copy. It was already shipped as a verbatim duplicate but,
  unlike `policy/versions.yml` and the two version-pin scripts, was missing from
  the `check_standards.py` sync check (`_SCAFFOLD_COPIES`) - so the scaffold seed
  and the plugin default could silently drift. Added it to the check; no behaviour
  change for consumers, the two files are identical today.

## 2.7.0

- **Scaffolded repos now ship Dependabot, and steer manages the PRs.** New
  `.github/dependabot.yml` (`github-actions` live; `npm`/`pip`/`docker` blocks
  commented for `/steer:init`/`/steer:adopt` to uncomment per detected stack,
  grouped, majors ignored) plus a `dependabot-auto-merge.yml` workflow that
  **auto-approves and auto-merges patch/minor Dependabot PRs** once the required
  `ci` check is green. This is a **deliberate, documented exception** to the
  human-review gate: dependency bumps don't touch application logic, so the human
  *review* is waived - but the workflow waits for green CI before it merges, so a
  bump that breaks tests/lint/the version-pin scan never lands. Auto-merge is
  **scoped to Dependabot by the workflow's `dependabot[bot]` guard** - it does NOT
  enable GitHub's repo-wide `allow_auto_merge` setting (which would expose an
  auto-merge button to every PR); the workflow merges the single Dependabot PR
  directly once `ci` passes. **Major** bumps are never auto-merged (they can break
  and may need a `policy/versions.yml` decision) and get a "left for a human"
  comment instead. The exception is documented in `policy/branch-protection.yml`
  and the scaffold `README.md` branch-protection section. `/steer:protect` now also
  enables the repo settings the exception needs - Dependabot alerts and security
  updates - alongside secret scanning, and the new `dependency-automation`
  capability lets `/steer:sync` wire and repair both files. protect configures
  settings only; it never opens PRs or merges.

## 2.6.0

- **`/steer:work start` now self-assigns the issue to you.** Claiming an issue
  assigns the invoking GitHub user (self-assign) alongside the existing
  `steer:claimed-by` marker and `in-progress` transition, so the accountable
  human is visible on the tracker without a manual `gh issue edit`. The
  `tracker-sync` `assign/claim` op makes this explicit: the default subject is
  the invoking user (`@me` on the `gh` path / the authenticated login on MCP),
  and it **adds** rather than replaces assignees - an existing assignee is
  preserved and a conflicting claim is still reported, never auto-overridden.

## 2.5.0

- **steer now reports its OWN defects upstream.** New `/steer:report` skill files
  a bug about the plugin itself in `element22llc/e22-plugins` - it gathers the
  defect (a recorded hook fault, a contradictory skill/rule instruction, or a
  missing/broken template or script), **scrubs** it of secrets/absolute-paths/
  product-code, **deduplicates** against existing upstream issues by a stable
  `steer:fault-fingerprint`, renders the body for review, and only on explicit
  confirmation files via `gh` (read-only `allowed-tools`; the upstream write stays
  permission-prompted, with a paste-ready issue-form URL fallback when access is
  missing). Detection feeds it from two sides: hooks record their own
  malfunctions network-free via the new `hooks/lib/report-fault.sh`
  (`steer_record_fault`, deduped, fail-soft) to a git-ignored
  `.claude/steer-faults.log`, and the new `surface-faults.sh` SessionStart hook
  raises any *unreported* faults once (tracked by a `.surfaced` marker, never a
  per-session nag). `inject-standards.sh` records a fault when its rules dir is
  missing. New always-on rule `97-self-report.md` tells the model to treat steer's
  own misbehaviour as a reportable defect and offer `/steer:report` rather than
  silently work around it - strictly steer defects, not product-code bugs. Ships a
  `steer-bug` issue-body template, a repo `.github` self-report issue form, and
  `.claude/steer-faults.*` gitignore entries in the scaffold.
- **Bootstrapped repos now work in Claude Code worktrees out of the box.** The
  scaffold ships a `.worktreeinclude` (installs at the repo root) listing the
  git-ignored local config - `.env` / `.env.local` / nested `apps/*/.env` /
  `infra/.env`, `.mise.local.toml`, `.claude/settings.local.json` - that Claude
  Code copies into each `claude --worktree`. Worktrees start from git refs only,
  so without it the app couldn't boot in a worktree (no `DATABASE_URL`, no local
  secrets). The scaffold `.gitignore` now also ignores `.claude/worktrees/` so
  those linked working trees don't show as untracked in the parent repo, and the
  "Secrets handling" rule notes that `.worktreeinclude` is what preserves the
  git-ignored-`.env` boot guarantee under `--worktree`. `MANIFEST.md` maps the
  new file, and `scaffold-reconcile.py` now recognizes `.worktreeinclude` as a
  line-based file so an existing one is merged additively (append missing
  patterns, never clobber) - same as `.gitignore`.

- **New read-only `steer-reviewer` subagent hardens large-repo fan-out in
  `/steer:audit` and `/steer:drift`.** Both skills already described fanning out
  one reviewer per dimension/feature, but that was loose prose and a generically
  spawned worker wasn't guaranteed to inherit each skill's read-only contract.
  `plugins/steer/agents/steer-reviewer.md` ships a worker with a `Read`/`Grep`/
  `Glob`-only allowlist (no shell, no edits - read-only *by construction*), and
  the two skills now invoke it **explicitly** (not via auto-delegation, the
  failure mode that retired the earlier `steer-analyzer`) above a size gate -
  audit per applicable dimension, drift per feature - while keeping vetting,
  ranking, and tracker I/O in the lead. Below the gate the skills review inline.
  The subagent grants **no new authority**: its tools are strictly narrower than
  the skills that call it. `scripts/check_plugin.py` now validates `agents/*.md`
  frontmatter (requires `name`/`description`, rejects the plugin-ignored
  `hooks`/`mcpServers`/`permissionMode` fields); `scripts/validate_docs.py` keeps
  `docs/reference/agents.md` in sync with the shipped subagents.
- **Work markers now carry Claude Code session breadcrumbs.** `/steer:work`
  records its local marker as `spec/.work/<branch>.md` (was an extensionless,
  content-free file) with a newest-first list of the Claude Code session(s) that
  worked the branch. The `reconcile-issue-first.sh` Stop hook keeps the head
  current each turn - a single fail-open, idempotent, atomic update that never
  rewrites the `issue:`/`branch:` header - and `/steer:work resume` surfaces a
  prior session as a context source (`claude --resume <id>` + the transcript path)
  before continuing. Session ids stay in the git-ignored marker and never reach
  tracker metadata. The hook honours legacy extensionless markers, so repos mid-
  transition keep working (no migration needed; markers upgrade on the next
  `start`/`resume`).
- **`/steer:sync` now repairs pre-2.0.0 rebrand tokens left in materialized
  files.** A repo bootstrapped under the old `e22-standards` name kept stale
  `/e22-*` command refs, the dead `e22-standards@e22-plugins` settings/CI marker,
  and `e22:` spec markers - sync left them untouched because the migration ledger
  had no rebrand entry and additive reconciliation never rewrites an existing line.
  Added a v2.0.0 in-file token-rewrite entry to `MIGRATIONS.md` that rewrites those
  tokens to the `steer:` forms under read-then-propose/never-clobber, while leaving
  the intentionally-unchanged `e22-plugins` marketplace id alone. Widened the ledger
  preamble + new-entry template and `sync` step 4 so an in-file token rewrite is a
  first-class ledger action alongside `git mv` / `git rm`, and noted in
  `CAPABILITIES.md` that the dead settings key is removed by this migration (not by
  the additive `plugin-enabled-local` repair).

## 2.4.0

- **`/steer:protect` now emits a copy-paste-safe branch-protection command.** The
  apply example used a quoted heredoc (`<<'JSON'`) whose closing delimiter is
  indented because the code fence sits inside a numbered list; a heredoc
  terminator must be at column 0, so the command Claude handed devs hung at the
  shell's `heredoc>` prompt and never ran. The example now pipes single-quoted
  JSON from `echo` into `gh api --input -` - no terminator, so it pastes safely
  at any indentation - and the skill instructs Claude to substitute resolved
  `OWNER`/`REPO`/`BRANCH` and the real CI context inline rather than leaving
  `${...}` placeholders or a heredoc in the command it hands over.
- **`/steer:sync` now repairs capability-blocking scaffold drift, not just
  template drift.** Additive reconciliation only splices into files that already
  exist and the migration ledger only transforms files that exist - so a repo
  adopted before a capability shipped (or that lost a wiring file) silently
  lacked it (no `.claude/settings.json` enabling steer, no `claude.yml` loading
  the plugin in CI, drifted version-pin scripts, missing `branch-protection.yml`)
  and sync still reported "current." Sync now walks a new capability map
  (`templates/reference/CAPABILITIES.md`) via a read-only detector
  (`scripts/scan-capabilities.sh`) after migrations + reconciliation, and
  proposes the missing/mis-wired wiring - create-from-scaffold, additive-splice
  the named marker, or verbatim-recopy the version-pin scripts (diff shown
  first). It is **presence + wiring only**: conditional files (Node tooling,
  Issue Forms, `compose.yaml`) are skipped when their stack/tracker predicate
  doesn't apply, a `"steer@e22-plugins": false` is respected as a deliberate
  opt-off, and follow-ups it can't do itself (`/steer:protect`,
  `/steer:issues bootstrap-labels`, the org `STEER_APP_ID` secret) are surfaced
  in the next-actions block rather than run. A new read-only **`--check`** mode
  prints the capability status table with no branch or PR. Read-then-propose,
  never clobber, never commits to `main`, PR targets `BASE` - all unchanged.
- **Structured-config scaffold files now reconcile mechanically, additively, and
  never-clobber.** Merging the scaffold into a repo that already has its own
  `.gitignore` or JSON configs (`.claude/settings.json`, `.mcp.json`,
  `biome.json`, `tsconfig`) was prose-only: the existing `template-reconcile.sh`
  diffs Markdown heading/checklist anchors and cannot parse those formats, so
  `/steer:adopt` and `/steer:sync` relied on the model eyeballing the merge - the
  highest "break the user's working repo" risk in the bootstrap path. A new
  `plugins/steer/scripts/scaffold-reconcile.py` (stdlib-only, the structured-config
  sibling of `template-reconcile.sh`) does a deep **additive** merge: JSON objects
  recurse, arrays union, existing scalars/lines are **never overwritten, reordered,
  or removed**, and an unparseable existing file is refused (exit 3) rather than
  clobbered. Default check mode is read-only and mirrors `template-reconcile.sh`'s
  exit-code contract; `--apply` writes the merge. `/steer:sync`,
  `/steer:adopt`, and `/steer:init` now invoke it for those files, and the
  scaffold `MANIFEST.md` per-file notes point at it. Complements the
  capability-repair pass (presence + wiring): this handles additive content
  inside files that already exist; capability repair handles missing/mis-wired
  whole files.
- **In-CI Claude now runs under the same steer standards as a local session.**
  The shipped `.github/workflows/claude.yml` (the `@claude` mention workflow) was
  the stock Anthropic template, so the in-CI agent ran as a standards-less Claude -
  no stack defaults, no Definition of Done, no spec/drift discipline. It now loads
  the `steer` plugin via `anthropics/claude-code-action@v1`'s purpose-built
  `plugins` / `plugin_marketplaces` inputs (a settings.json `enabledPlugins` block
  does **not** work in headless CI - it is trust-dialog gated and fails silently),
  so steer's SessionStart hook injects the same `rules/*` it does locally. Because
  the org marketplace repo is private, the workflow mints a short-lived,
  repo-scoped token from a shared **GitHub App** (org-level `STEER_APP_ID`
  variable + `STEER_APP_PRIVATE_KEY` secret) via `actions/create-github-app-token` -
  one org-controlled credential rather than per-repo PATs (the default
  `GITHUB_TOKEN` cannot reach another org repo). The scaffold README (with the
  one-time org App setup), MANIFEST, and a new docs page document the credentials
  and how to verify the plugin actually loaded.
- **Optional `gh aw` (GitHub Agentic Workflows) lane - opt-in, not scaffolded.**
  Ships one example agentic workflow, `templates/github/agentic/triage.md`
  (scheduled issue triage that classifies against the steer label taxonomy and
  Issue Types, advisory-only via `safe-outputs` - never closes issues or resolves
  product/technical questions, preserving the human gate). It is deliberately
  **not** installed by `/steer:init`/`/steer:adopt` and **not** in `MANIFEST.md`:
  gh-aw is a research demonstrator and overlaps with `/steer:issues` triage, so
  teams opt in consciously. A new docs page (Reference -> GitHub Actions
  integration) carries the recipe and the rationale for keeping it out of the
  default scaffold.
- **Scaffold ships a `markitdown` MCP server for local document ingestion.** The
  bundled `.mcp.json` now wires Microsoft's markitdown MCP server (via
  `uvx markitdown-mcp`) alongside the GitHub one, so bootstrapped repos can
  convert stakeholder-provided Office documents (`.docx`/`.xlsx`/`.pptx`, plus
  HTML/EPUB/CSV/...) into clean Markdown locally instead of choking on raw zip+XML.
  PDFs and images still use Claude's native `Read` (no conversion needed). It
  needs only `uv` on `PATH` - no token. Relatedly, the scaffold `mise.toml` now
  groups `node` + `python` + `uv` as an **agent-runtime baseline** installed in
  every repo regardless of product stack (separate from stack-specific tools you
  prune): AI agent tooling and MCP servers run packages on demand via `npx`/`uvx`,
  so these runtimes must always be present. markitdown therefore works out of the
  box after `mise install` rather than degrading to a disconnected server.
  Documented in the scaffold README next to the GitHub MCP section.

## 2.3.0

- **Make GitHub branch protection - the real PR gate - reliable instead of a
  manual README step.** steer stays advisory in the local session (rule 95, "you
  are not the gate"); the hard wall against direct-push-to-`main` is GitHub branch
  protection, which until now was only prose in the scaffold README that a human
  set up by hand. New machine-readable policy `policy/branch-protection.yml` (bundled
  default + scaffold-installed copy, resolved consumer-first then plugin default -
  same precedence as `policy/versions.yml`) is the single source of truth for the
  required rules: a PR, 1 approval, dismiss-stale, the `ci` status check, linear
  history, no admin bypass, secret-scanning push protection. New skill
  **`/steer:protect`** reads that policy, diffs it against the repo's live settings
  via `gh api`, reports a per-rule compliant/drifted/absent table, and - only on the
  dev's explicit confirmation - applies the gap (verify-only by default; the
  privileged `gh api` write is never auto-run, no broad `gh`/`git` permission globs;
  surfaces the manual Settings steps when the token lacks admin). `/steer:init` and
  `/steer:adopt` recommend it as the final bootstrap step, `/steer:audit` routes a
  missing/drifted-protection finding to it, and the scaffold README §Branch
  protection now points at the policy + skill rather than restating the values.

## 2.2.0

- **The router is now an intent dispatcher, not a menu the user has to read.**
  `rules/00-router.md` was rewritten from a paragraph-per-condition list framed at
  the user ("New repo? -> run `/steer:init`") into a directive framed at the model:
  *you are the router* - when the user describes a goal in plain language, map it to
  the owning skill and invoke it yourself, lead with a one-line heads-up, and don't
  make anyone remember a `/steer:` command. The verbose per-skill rationale (which
  duplicated each skill's own `description`/`when_to_use`) is dropped in favour of a
  compact *intent -> skill* table, trimming the always-on context. **Plain language
  is now the only entry point a user needs; no command to memorize.**
- **Clarify-when-unsure, and bounded auto-continue.** The directive tells the model
  to ask exactly one compact clarifying question when intent is genuinely ambiguous
  or underspecified (rather than guessing or stalling), and - once a skill finishes -
  to continue automatically to its single recommended next action **only when that
  action is non-gated**. Human decision gates (Issue-first creation, ADR
  ratification, push / PR / merge / deploy / real secrets) still stop and wait:
  auto-routing moves *navigation*, never *authority*.
- **Non-technical owners are auto-routed into the build flow.** `rules/05-roles.md`
  now starts the guided idea->working-app flow (`/steer:build`) on PO signals with a
  one-line heads-up, instead of handing the PO a command to type.
- **New SessionStart orientation nudge - `hooks/orient-session.sh`.** On a fully
  managed spine (and only there - the unmanaged/foreign/damaged cases stay owned by
  `check-unmanaged-repo.sh`, so the two never stack), it injects a single
  high-salience line reminding the model to surface the "just say what you want"
  affordance to an unsure user. Wired into `hooks.json` for `startup` only;
  covered by new cases in `hooks/tests/run.sh`.
- **`/steer:next` now triggers on "where do I start?" / "I'm lost"**, not only
  "what should I do next?", so the cross-workflow navigator is reachable by a lost
  user's own words.

## 2.1.0

- **Prescribed, auto-maintained home for tech-stack + architecture docs - root
  `ARCHITECTURE.md`.** New scaffold template
  (`templates/scaffold/ARCHITECTURE.md`, installed at the repo root next to
  `DESIGN.md`): the engineer's system model - tech-stack table, apps/packages
  map, how-it-fits-together, cross-cutting concerns - that links to `/spec/design/`
  diagrams and `/spec/decisions/` ADRs rather than duplicating them. `/steer:init`
  fills it from the confirmed stack and `/steer:adopt` reverse-engineers it from
  the as-built code (Phase 6 inventory), both with the `DESIGN.md` "never clobber
  a populated doc" discipline, so it doesn't rot into an unfilled stub the way a
  bare `/spec/app/` can. Kept current by a new drift-gate class
  (*architecture/stack drift*) in the PR template + Definition of Done + living-docs
  rule, and an `/steer:audit` "DX & docs" check that flags the stack table or
  apps/packages map drifting from `package.json` / `mise.toml` / the real
  directories. Audience split is now explicit in the layout rule: `README.md`
  (front door) -> `ARCHITECTURE.md` (how it's built) -> `/spec/app/` (how to
  use/operate) -> `/spec/decisions/` (why).
- **One home per template topic - `templates/github/` is now the single source
  of truth for GitHub templates.** The shipped Issue Forms, CI workflows, and PR
  template moved out of `templates/scaffold/github/` (now removed) up into
  `templates/github/`, alongside the agent-authored `issue-bodies/` that already
  lived there. The scaffold `MANIFEST.md` installs them via a new
  *GitHub templates (instantiate from `../github/`)* section - the same
  install-via-`../` pattern the spec spine already uses - so `scaffold/` no
  longer carries a second copy of template content. The Issue Forms (`.yml`,
  human capture UI) and issue bodies (`.md`, agent contract) remain distinct
  artifacts for distinct runtimes; this only removes the directory split, not
  that layering (see `reference/ISSUE-SCHEMA.md`). Path references in
  `init`/`ISSUE-SCHEMA.md` updated; the brand-leak guard
  (`check_standards.py`) now also scans `templates/github`.
- **Design-dir guidance rehomed.** `scaffold/spec/design/README.md` moved to
  `templates/spec/design-readme.md` (installed as `spec/design/README.md` via
  the spec spine), so all spec template content lives under `templates/spec/`
  and `scaffold/spec/` holds only the `features/`/`decisions/` placeholders.
- **Dropped GitHub Project (board) bootstrapping/sync.** Testing showed no real
  gain from a Project board per repo, so the optional Project overlay is removed
  in favor of clean, well-maintained GitHub Issues. Gone: the
  `/steer:issues project [bootstrap|sync]` mode, `tracker-sync`'s
  `add-to-project` operation and its `steer:state` -> Project `Status` mirror, the
  `project:` and `fields:` blocks in the `tracker.md` template, the "Suggested
  Project" section of `ISSUE-WORKFLOW.md`, and the `project.owner`/`number` setup
  prompts in `init`/`adopt`. The `steer:state` issue-body marker remains the base
  source of truth; labels and the issue lifecycle never depended on Projects.
- **Priority and effort are no longer tracked.** They previously existed only as
  Project fields; with Projects gone they are not reintroduced as labels.
  `LABELS.md` and `ISSUE-WORKFLOW.md` state this explicitly.
- **`/steer:issues triage` is stronger.** The mode now keeps the backlog clean
  and correctly labelled: dedup by marker/title, label correctness for
  human-created issues (`source:*`/`needs:*`/`risk:*` + inferred `steer:kind`
  marker and Issue Type when missing), single managed comment for missing
  required info, cleanup signals (stale `needs:triage`, orphaned sub-issues,
  conflicting labels), and a `--all` sweep that emits a summary and takes one
  batch confirmation before writes. All GitHub I/O still routes through
  `/steer:tracker-sync`.
- **`publish-adoption` routing is now explicit.** The productionization template
  carries a canonical "What publishes, and where" map (gap-analysis actions ->
  findings; dependency table -> one upgrade finding, not per-package; bad practices
  -> findings only where not already a gap row; architectural-choice *decisions* ->
  `/steer:adr` or `/steer:questions`, never findings; secrets -> rotate; questions
  -> `/steer:questions`), and `issues/SKILL.md` states the dedup-by-work-shape
  principle (findings are not 1:1 with sections/rows/bullets) and points to it.
- **Analysis skills can no longer edit files via native tools.** `audit`, `drift`,
  and `next` declare `disallowed-tools: Edit, Write, NotebookEdit, EnterWorktree`, so
  the read-only analysis cannot mutate code or spec through the editing tools. This is
  not full immutability - Bash mutations stay governed by permissions/hooks - and the
  restriction clears on the next message, so confirmed follow-up writes (drift's
  optional `/spec/DRIFT-REPORT.md`) and `/steer:issues publish-*` still run as their own
  steps. Each skill's body now states the boundary honestly instead of only claiming
  "read-only" in prose.
- **`/plugin` picker now shows a human-readable name.** The manifest adds
  `displayName: "Steer - Engineering Standards"` (Claude Code ≥ 2.1.143); the
  invocation prefix stays `/steer:*`. A new `plugins/steer/README.md` records why
  `defaultEnabled` is intentionally omitted (org standards stay enabled by default).
- **`/steer:work` prompts less for routine git, without widening the human gate.**
  The skill now pre-approves (via `allowed-tools`) only read-only git inspection
  (`status`/`diff`/`log`/`show`/`rev-parse`), branch create/switch
  (`checkout -b`/`switch`), and the Rule-45-autonomous `git add`/`git commit`. It
  deliberately does **not** pre-approve `git push`, `gh pr create/edit/merge`,
  `gh api`, `gh workflow run`, or destructive git (`reset --hard`, `clean -fdx`,
  `branch -D`) - those keep prompting. No `gh` access is granted (tracker I/O still
  routes through `/steer:tracker-sync`). `tracker-sync` and `issues` were deliberately
  left unchanged: `tracker-sync` is MCP-first and its only `gh` reads
  (`gh auth status`, `gh issue list`) are low-volume, so pre-approval is deferred
  pending evidence it helps; `issues` never touches `gh` directly.
- **`/steer:next` now applies an explicit user-constraint precedence.** Before
  safety arbitration it drops or down-ranks candidates that conflict with a user
  constraint, by precedence: current invocation (`$ARGUMENTS` + this turn) > prior
  explicit constraints, newest first > repository defaults. Repository content
  never overrides an explicit user constraint; irreconcilable explicit constraints
  are surfaced, not silently resolved; and when a constraint removes the action
  safety precedence would otherwise pick, it says so. (A `steer-analyzer`
  delegation subagent was trialed for this in the same cycle and removed after
  interactive validation showed it never fired in practice; the precedence rule
  above is what was kept.)

## 2.0.1

- **Scaffold de-branded (client-agnostic).** The bundled
  `.github/ISSUE_TEMPLATE/config.yml` no longer ships a hardcoded
  `element-22` discussions URL - its contact link is now commented out by
  default, with init/adopt offering to point it at the team's own
  discussions/chat. The `MANIFEST.md` per-file note records this.
- **New CI guard against brand leaks in installed payload.**
  `check_standards.py` now fails if any company-specific brand (`element-22` /
  `Element 22`) appears under `templates/scaffold`, `templates/spec`, or
  `templates/reference` - the dirs copied verbatim into consumer repos. The
  marketplace org `element22llc` and repo `e22-plugins` are unaffected (no
  separator), and the retained author email in the manifests is out of scope.
- **Doc fix.** `CLAUDE.md`'s skill list named the meta-skill `steer`; it is
  `standards`, invoked `/steer:standards`.
- **Version-pin bypass marker now honors multi-segment pins.** The same-line
  `steer:allow-pin` boundary check in `check-version-pins.sh` excluded `.`, so a
  3-segment pin (e.g. `node:18.20.1`) ignored its justification marker; the
  boundary now excludes only digits while still blocking partial-major matches.

## 2.0.0

**Client-agnostic rebrand - `e22-standards` -> `steer` (breaking).** The plugin is
renamed and de-branded so it can be used by any org without "Element 22"/"e22"
woven through it. The standards *content* is unchanged; this is a naming + branding
change.

- **Plugin renamed `e22-standards` -> `steer`.** The plugin directory, the
  `marketplace.json` plugin entry, and `plugin.json` `name` all change. The
  marketplace id (`e22-plugins`) and the GitHub repo (`element22llc/e22-plugins`)
  are intentionally **unchanged** - install is still `...@e22-plugins`.
- **Skills drop the redundant prefix.** `/e22-standards:e22-<skill>` -> `/steer:<skill>`
  (e.g. `/e22-standards:e22-init` -> `/steer:init`). All 19 skill directories and
  their `SKILL.md` `name:` fields are renamed.
- **Branding neutralized.** "Element 22" / "E22" company wording in rules, skills,
  templates, scaffold, and the injected SessionStart header is replaced with
  brand-free phrasing ("engineering standards", "org-wide standards", "managed
  repo"). The authoring `owner`/`author` metadata is retained.
- **Markers, env vars, internal identifiers renamed.** HTML markers
  (`<!-- e22-standards: ... -->`, `e22:modes|state|source|kind`) -> `steer:` /
  `<!-- steer: ... -->`; shell env vars `E22_*` -> `STEER_*`; internal shell
  functions `e22_*` -> `steer_*`; the CHANGELOG section heading `## e22-standards`
  -> `## steer`.
- **Lint guard updated.** The command-reference check now (a) verifies every
  `/steer:<skill>` resolves to a real skill and (b) rejects any stale `/e22-*`
  reference, replacing the old bare-prefix check (skill names no longer carry a
  distinctive prefix).
- **Migration (clean break).** Existing bootstrapped repos must update
  `.claude/settings.json`: change `"e22-standards@e22-plugins": true` to
  `"steer@e22-plugins": true`, then `/plugin update` and `/clear` (or restart).
  Skill invocations change from `/e22-standards:e22-*` to `/steer:*`. See the
  "Upgrading from e22-standards" section in `README.md`.

This is a **breaking** change, released as the `2.0.0` major.

## 1.52.0

Workflow + authorization coherence - one git-authorization model and one
implementation-execution owner.

- **Single git-authorization model (commit autonomy preserved).** Rule 45 is
  unchanged - branch + local commit are autonomous; **publishing waits for the
  dev**. The contradictory "nothing is committed until the dev approves" wording
  is removed from `init` and `adopt` (SKILL + PROCEDURE); they now commit
  the bootstrap/spine as coherent units and gate only push + PR. The scaffold
  `claude/settings.json` enforces the gate: `git push` (all forms) and
  `gh pr create` / `gh pr merge` move from `permissions.allow` to
  `permissions.ask`; `git add` / `git commit` stay autonomous; force/delete/mirror
  push stay denied.
- **build orchestrates, work executes.** `build` now has two explicit
  modes: a **prototype/local** mode (the default - greenfield with no GitHub
  tracker; build the v0 locally, no per-feature issue ceremony, one v0 handoff PR)
  and a **governed** mode (repo already `system: github`) that materializes/reuses
  an issue per delivery slice and delegates each to **`/steer:work`**,
  invisibly to the PO. `work` stays the sole owner of
  claim -> branch -> implement -> test -> PR -> transition; no build<->work
  recursion. `spec` handoffs point implementation at `work`
  (after `issues decompose`) or `build`, never a "just implement it" path.
- **Issue-governed branch marker.** `work` records a local
  `spec/.work/<branch>` marker (git-ignored) naming the claimed issue; the
  Stop-hook reconciliation prefers it over branch-name inference, so an
  unconventional but properly-claimed branch is recognized as governed.
- **`init` "already initialized" predicate** now tests the spine marker
  (`spec/.version` + spine files), not a bare `spec/` directory, so a foreign or
  half-migrated `spec/` routes to repair (`sync`) instead of being treated as
  done.
- `check_standards.py` gains an authorization/ownership check: Rule 45 states the
  model, init/adopt don't contradict it, the scaffold settings gate push under
  `ask`, and `build` documents both modes + delegates to `work`.

Runtime hook correctness - fixes silent-failure modes in the always-on hooks
without changing the workflow model.

- **Standards survive context compaction.** The SessionStart hook group is split
  so `inject-standards.sh` now also matches `compact` (in addition to
  `startup|resume|clear`); the drift / update / open-questions / unmanaged-repo
  notices keep their prior cadence and do **not** re-fire on compaction. Long
  sessions no longer continue without the org rules after a compaction.
- **Open-questions hook understands the structured contract.**
  `check-open-questions.sh` now parses the `### Q-NNN` blocks the current
  templates use (`status:` / `impact:` / `required_before:`) instead of only
  legacy `- [ ]` checkboxes - which silently counted nothing on real specs. It
  classifies each open question as **blocking now** vs **blocking a later
  transition** vs **non-blocking backlog** using the shared lifecycle ordering
  (`lib/lifecycle.sh`, sourced from `enums.registry`), flags **malformed** blocks
  instead of dropping them, and still detects legacy checkboxes and a retired
  `spec/SPEC-QUESTIONS.md` for one deprecation window. The bundled templates mark
  their seed question `<!-- steer:placeholder -->` so a fresh scaffold stays silent.
- **A bare `spec/` no longer counts as an initialized spine.** A new
  `lib/spine.sh` predicate keys "managed" off `spec/.version` **plus** the
  required spine files; `check-unmanaged-repo.sh` and `check-code-before-spec.sh`
  now distinguish unmanaged (no `spec/`) / foreign (`spec/` without `.version`) /
  damaged (`.version` but missing files) / managed, and route each to the right
  first move. An empty, foreign (e.g. OpenAPI), or half-migrated `spec/` stops
  silencing the bootstrap nudges.
- **Hooks work from subdirectories.** A shared `lib/repo-root.sh` resolves the
  work-tree root by walking up to the nearest `.git` (handling subdirs, worktree
  `.git`-files, and symlinked cwd), so the point-of-action and Stop hooks keep
  applying when the session cwd is `apps/web`, `infra`, etc.
- **NotebookEdit is governed like other writes.** The spec-first / issue-first
  PreToolUse matcher now includes `NotebookEdit`, and `lib/json.sh` gains
  `steer_target_path` (file_path, else notebook_path) so notebook mutations are
  classified the same as ordinary file writes.
- **Stop-hook accuracy + safety.** `reconcile-issue-first.sh` now prefers an
  explicit `spec/.work/<branch>` work marker over branch-name inference, tightens
  the issue-branch heuristic so a date branch like `release/2026-06` is no longer
  treated as issue-governed, and parses `git` output NUL-delimited
  (`diff --name-only -z` + `ls-files -z`) instead of `status --porcelain | sed`
  so renames and unusual filenames are handled safely. Its wording (and the code
  comments) now describe the `decision:block` mechanism accurately: for a Stop
  hook that is the only channel to surface a reason and it lets the model
  **continue** - it is the delivery path for a one-shot advisory, not a gate.
- Expanded the POSIX hook fixture suite (59 -> 75 cases) covering the structured
  question parser + gate classification, the spine-state predicate, subdirectory
  resolution, NotebookEdit, and the tightened Stop-hook branch/marker logic.

Deterministic version governance - replaces the live-API version-pin check with a
policy file + a real CI backstop.

- **Policy is the source of truth (`policy/versions.yml`).** A static,
  version-controlled file encodes the approved major-version floors
  (`minimum_supported` / `recommended` / `denied`) for common backing-service and
  runtime images. Both the interactive hook and the CI scanner enforce it
  deterministically - **no network call, no jq** - so a build is reproducible and
  the gate never fails open for lack of a tool. (This fixes the prior behavior
  where the "hard deny" silently degraded to advisory without jq, and removes the
  endoflife.date call from the write path.)
- **The CI backstop now exists (`scripts/scan-version-pins.sh`).** A conservative
  literal-pin scanner walks a repo's infra/config/script files
  (compose/Dockerfile/mise/`.tf`/`.sh`/`.yml`) and fails the build on a pin below
  policy - catching the Bash-mediated / committed pins the interactive hook can't
  see (e.g. `docker run postgres:11`, generated Compose). It does not resolve
  variables/interpolation (no false positives), skips dependency trees, honors a
  `# steer:allow-pin <reason>` suppression, and exits `0`/`1`/`2`
  (clean/violation/config-error). Wired into the plugin CI (`mise run ci`) and
  shipped into the scaffold CI so consumer repos run it too.
- **Live EOL is separated from enforcement.** A scheduled, non-blocking workflow
  (`version-policy-refresh.yml` + `check-policy-freshness.sh`) compares the policy
  floors against upstream endoflife.date and opens an issue when they lag -
  proposing policy bumps without ever gating a build or calling the network from
  the enforcement path.
- The scaffold ships `policy/versions.yml`, `scripts/scan-version-pins.sh`, and
  the shared `scripts/version-policy.sh`; `check_standards.py` asserts the scaffold
  copies stay byte-identical to the plugin sources so consumer CI runs the same
  scanner and policy.

Consumer scaffold correctness - CI tells the truth, and bootstrapped dirs survive.

- **Stack-detection CI (replaces the contradictory "commented out" claim).** The
  scaffold `ci.yml` always runs stack-agnostic hygiene, then auto-detects the
  stack from manifests (`package.json`/`pnpm-workspace.yaml` -> Node/TS;
  `pyproject.toml` -> Python) and runs its checks. A detected stack with **no test
  contract fails** (no more silent `--if-present` no-op to green); with no app
  stack, only hygiene runs and the job reports that application validation isn't
  active yet. The previous file claimed to run "only stack-agnostic checks" while
  actively running Node steps - `ci.yml`, `MANIFEST.md`, and the scaffold README
  are now mutually consistent.
- **Bootstrapped dirs survive the first commit.** `spec/features/.gitkeep` and
  `spec/decisions/.gitkeep` are now bundled in the scaffold (an empty dir doesn't
  survive git); `init` installs them instead of `mkdir`-ing empty dirs, and
  `MANIFEST.md` maps them.
- **Scaffold README matches the shipped workflow.** Verification now says to
  comment `@claude` on a PR/issue (the shipped `claude.yml` is the `@claude`
  mention workflow) rather than waiting for a non-existent automatic
  "Claude Code Review" comment.

Marketplace + release integrity.

- **Dropped the custom plugin-update freshness hook.** `check-plugin-updates.sh`
  compared the marketplace clone's git HEAD against the remote - producing false
  positives (doc-only/frontend-design commits, pinned refs) and false negatives
  (clone updated but `plugin.json` not bumped -> stale cache, no notice), and its
  HTTPS call was unbounded. Removed it and its SessionStart registration; rely on
  Claude Code's native plugin-update mechanism (resolved-version based).
- **Release/changelog CI gates (`scripts/check_changelog.py`).** A release
  validator (run in `mise run ci`) asserts `plugin.json`'s version equals the
  newest *released* `CHANGELOG.md` heading and that releases descend in semver
  order; a `### [Unreleased]` section is allowed above them. A PR-only behaviour
  gate asserts that any change under
  `plugins/steer/{skills,hooks,rules,templates,scripts,policy}` or
  `plugin.json` is accompanied by a `CHANGELOG.md` change (tests/ exempt).
- **Validator pinned + dual-scope.** `mise run ci` now validates **both** the
  marketplace manifest (`claude plugin validate .`) and the plugin
  (`claude plugin validate plugins/steer`). The required CI job installs a
  **pinned** Claude Code version (single source of truth: `STEER_CLAUDE_CODE_VERSION`
  in `mise.toml`) so the authoritative result can't drift without a repo change; a
  separate **non-blocking** job runs `latest` as an early compatibility signal.
- **Root README corrected.** It no longer claims the marketplace "hosts a single
  plugin" - it states `steer` plus the re-listed (not vendored, not
  auto-enabled) `frontend-design` - and the trust prompt names the real
  marketplace, `e22-plugins` (not `e22`).
- **Skill invocation matrix** documented (`templates/reference/INVOCATION.md`):
  safe-to-infer (read-only) vs. requires-explicit-intent (side-effecting) vs.
  internal-only, with the rationale for **not** broadly setting
  `disable-model-invocation` yet.

## 1.51.2

- `sync`: the sync PR now targets the branch the dev invoked the sync from
  (`BASE`, captured before branching), not the repo's default `main`. The skill
  records the checked-out branch in step 1, branches `feat/sync` off it, and
  opens the PR with `--base "$BASE"` so the sync rejoins the work it continues.
  Only when the dev runs sync from `main` does the PR target `main`. The skill no
  longer asks the dev which base to use.

## 1.51.1

- `adr`: ensure `spec/decisions/` exists (`mkdir -p`) before copying the ADR
  template, so the skill no longer fails in a repo where the dir was never
  created (e.g. an adopted repo or a cleaned tree).
- Scaffold docs: `env.example` now flags that `DATABASE_URL`'s host port must
  track `POSTGRES_PORT`; `MANIFEST.md` notes that the per-feature and
  per-decision spec templates are instantiated on demand, not at bootstrap.

## 1.51.0

Pre-pilot coherence and safety hardening - makes five workflow guarantees
consistent and executable before other developers rely on the plugin. No
lifecycle enum, tracker marker, or managed-block contract changes.

- **One canonical `draft -> approved` transition.** `/steer:spec
  approve` is now marked (hidden `steer:transition-owner` comment) as the **single
  owner and only writer** of the feature approval transition.
  `/steer:build`'s PO validation gate **delegates** to it on explicit
  PO approval instead of editing the `## PO acceptance` boxes, `> Approved by:` /
  `> Approved at:`, the `Status:` flip, or the HISTORY entry itself - so approval
  authority lives in exactly one place and the approve-time validation gate
  always runs.
- **Issue-first scope made precise + a Stop-time backstop.** Rule 36 and
  `ISSUE-WORKFLOW.md` now scope the requirement to an **implementation-affecting
  mutation** (code/config/infra/behavior) and state explicitly that editing the
  `/spec` spine, docs, generated output, and lockfiles is exempt - no claim that
  *every* repository change needs an issue. A new **`Stop` hook**
  (`reconcile-issue-first.sh`) reconciles the working tree at end-of-turn and
  reports implementation-affecting changes left on a branch that does not
  reference an issue - catching **Bash-mediated** mutations the PreToolUse editor
  nudge never sees. It shares the classifier with that nudge, stays silent on
  issue branches and exempt-only changes, fires at most once per session+repo,
  and carries a `stop_hook_active` loop guard. Non-blocking and POSIX-sh,
  fail-open, no `jq`/network - it reports, it does not enforce.
- **Internal skill invocation boundaries.** `/steer:tracker-sync`
  (the GitHub tracker-metadata gateway) and `/steer:spec-scaffold`
  (template instantiation) are now `user-invocable: false` - still callable by
  Claude as orchestration helpers, but hidden from the slash menu so they don't
  compete with the high-level entry points (`issues`/`work` and
  `spec`/`build`). Router and rule prose reframed to reach them through
  the orchestrators rather than advertising them as direct commands.
- **`adopt` split for compaction resilience.** The skill's detailed
  thirteen-phase runbook moves to a co-located `PROCEDURE.md`; `SKILL.md`
  (21.6 KiB -> 7.1 KiB) becomes a lean spine that hoists the **non-negotiable
  guardrails** (no fabricated ADRs, humans decide intent, never clobber working
  code, secrets are stop-and-rotate, reconcile-on-resume) to the top and maps each
  phase to its procedure - so the critical guards survive context compaction.
- **Workflow-authority fixtures.** `check_fixtures.py` gains a semantic contract
  group that fails CI if approval authority re-scatters (more than one
  transition-owner, or `build` stops delegating), the issue-first scope
  wording drifts, or the Stop reconciliation hook loses its registration or loop
  guard - protecting lifecycle *behavior*, not just vocabulary and file shape.

## 1.50.0

Audit-mitigation series tail - closes the two residual findings left after
rev. 2, plus an `build` onboarding-accuracy fix and a small reconciliation-
tooling refactor. No change to hook behavior.

- **build onboarding accuracy + shared reconciliation helper.**
  `/steer:build`'s "PO needs only Claude Code and Docker Desktop" line
  now states the PO installs those two on a *supported machine* (macOS / Linux /
  Windows-via-WSL2, per the `Stack` rule) while Claude verifies and drives the
  rest. The duplicated `comm -13 <(...)` process-substitution reconciliation
  snippet (the canonical *Template reconciliation* convention plus the
  `build`, `adopt`, and `spec-scaffold` skills) is replaced by one
  bundled POSIX-sh helper, `scripts/template-reconcile.sh` - read-only, with a
  documented contract (inputs, what it compares, exit codes) and fixture
  coverage in the hook test suite.
- **Initialization ADR status (audit F17).** `/steer:init` step 4 now
  states that the initial-stack ADR's status follows who decided: an *explicit*
  stack choice in the interactive setup is authored `Accepted` with the dev as
  named Decider + date, while a Claude-recommended default with no explicit
  choice stays `Proposed` until a named decider accepts it (generic bootstrap-PR
  approval does not ratify). Mirrors the `/steer:adopt` ADR policy into
  greenfield init, where the dev is the decider in the room.
- **Read-only write-scope precision (audit F15).** `/steer:audit` and
  `/steer:drift` reword "read-only" as **repository-read-only**: they
  propose spec changes and never edit code/spec or commit, and their only writes
  are tracker issues. Removes the tension between "routes results into /spec" and
  "never edits spec."

## 1.49.0

Audit-mitigation series (rev. 2) - corrects the spec/issue state model, removes
the legacy command shims, adds a canonical enum registry plus a standards
validation gate, formalizes the productionization lifecycle and a single
authorization authority, and hardens the point-of-action hooks.

- **Lifecycle coherence (audit F2, F3, F7, F8, F19).** Corrects the spec/issue
  state model before it is canonicalized:
  - **F2** - materialized intents are written as `Status: draft` (not
    `proposed`); only `/steer:spec approve` flips to `approved`. Prose aligned in
    `issues`, rule `30-spec-workflow`, and `ISSUE-WORKFLOW.md`.
  - **F3** - new **`/steer:spec approve <feature-id>`** subcommand with an explicit
    transition contract: `draft -> approved` only (refuses to downgrade
    `implemented`/`validated`/`live`; idempotent on `approved`); an exact
    blocking-question predicate (blocking impact ∧ unresolved status ∧
    `intent-approval` gate); and structural approval evidence (`> Approved by:` /
    `> Approved at:` added to the intent template) plus one HISTORY entry.
  - **F7** - lifecycle-aware production categories replace the single "Required
    before production": **Required before initial production**, **Required before
    next production release**, and **Urgent live-system remediation**, so an
    already-live system never gets a pre-launch instruction. Updated across
    `NEXT-ACTIONS.md`, `spec`/`build`/`drift`/`adopt`/`next`,
    and the next-action fixtures.
  - **F8** - closure **reason**, not mere closure, decides the terminal state:
    new `cancelled` state added to the issue-state enum; `validate -> done` only
    when closed as `completed`; `rejected`/`duplicate`/`obsolete`/`not-planned`/
    `superseded` -> `cancelled`. Wired into `ISSUE-WORKFLOW.md`, `ISSUE-SCHEMA.md`,
    `work`, and `next`.
  - **F19** - **contract readiness** is a mechanically-derived signal
    (`ready | incomplete | missing`, never `approved`) defined in
    `spec-framework.md`; `/steer:issues status` and the `decompose` precondition
    share the one derivation so they cannot disagree.

- **Remove command shims; correct invocation syntax (audit F4).** A runtime
  smoke test confirmed plugin skills are invoked **only** as
  `/steer:<skill>` - Claude Code always namespaces plugin skills, so the
  bare `/e22-*` form never worked for a user. The 13 thin `commands/*.md` shims
  (which only restated skill semantics and produced the same namespaced
  invocation) are deleted, and every `/e22-*` reference across rules, skills,
  reference prose, templates, scaffold, hooks, README, and CLAUDE.md is rewritten
  to the namespaced form. CLAUDE.md's "every skill is invokable as `/<skill-name>`"
  claim is corrected. (Branch names like `feat/adopt` and tracker markers like
  `steer:state` are unaffected - they are not slash commands.)

- **Canonical enum registry + standards validation (audit "automated validation",
  F1-secondary, F5).**
  - **`templates/reference/enums.registry`** - a strict line-oriented,
    shell-AND-python-parseable file is now the single source of truth for every
    controlled vocabulary (feature status, question status/impact,
    required_before, issue kind/state/source, ADR status, next-action category).
    **`ENUMS.md`** documents them for humans; CI asserts the two agree.
  - **`scripts/check_standards.py`** (wired into `mise run check`/`ci`) adds eight
    semantic checks: when_to_use formatting (a restricted-grammar check, *not* a
    YAML parse - F1-secondary); bidirectional declared-mode markers
    (`<!-- steer:modes ... -->` <-> argument-hint <-> body <-> cross-references);
    `commands/` is gone; every `/e22-*` reference is namespaced and resolves to a
    real skill; every Status/state/source/required_before/next-action token is a
    registry member (the deprecated "Required before production" is forbidden);
    MANIFEST sources exist; README skill inventory is complete; cross-field
    invariants. `check_fixtures.py` now derives its category/state sets from the
    registry too (no drift).
  - **F5** - README skill inventory completed (adds `issues`, `work`,
    `spec`, `next`, `sync`, `tracker-sync`), grouped by area.
  - `check_plugin.py` loses its now-dead `commands/` handling; the live plugin
    passes the full gate (`mise run check`) and the expanded test suite.

- **Productionization lifecycle + single authority rule (audit F6, F16).**
  - **F6** - `productionization.md` gains a parseable `> Lifecycle:` field
    (`active-adoption` -> `published-snapshot` -> `superseded`, with
    `> Published findings:` / `> Superseded by:` pointers). `/steer:adopt`
    writes `active-adoption`; `/steer:issues publish-adoption` is
    **partial-publication safe** - it flips to `published-snapshot` only after
    *all* intended findings are filed, else stays `active-adoption` and records
    the published refs (rerun reconciles by `finding-key`, never duplicates).
    `/steer:next` and `/steer:questions` honor the field:
    a `published-snapshot` brief's checkboxes are historical evidence, not active
    work.
  - **F16** - one labelled **Authorization & confirmation** block in
    `ISSUE-WORKFLOW.md` is the single source for when an agent acts without asking
    vs confirms (explicit request -> no ask; bulk finding-publish -> one batch
    confirmation; unsolicited idea -> confirm before external publish;
    managed-block update in an active workflow -> no repeat). `/steer:issues`
    now references it instead of restating the semantics.

- **Hook hardening + fixture suite (audit F9-F13).** The three `PreToolUse` hooks
  are rebuilt on two shared POSIX-sh libraries and gain a deterministic fixture
  suite, so hook behaviour is defined by tests rather than asserted in prose.
  - **Shared field extraction (`hooks/lib/json.sh`, F11).** One best-effort
    extractor replaces the hooks' ad-hoc `sed` field grabs: `jq` when present, else
    a narrow grep/sed fallback that tolerates escaped quotes/backslashes and picks
    the *first* `tool_input` field, so a value buried in a later `content` string
    cannot shadow the real one. Adds tool-aware `steer_mutation_content` (the new
    text a Write/Edit/MultiEdit introduces).
  - **Shared path classifier (`hooks/lib/classify.sh`, F9/F10).** One classifier
    (spec / documentation / implementation / operations / generated / lockfile /
    unknown) is shared by both point-of-action nudges, so they can no longer
    disagree about what a path *is*; coverage broadens past the old source-code
    allowlist so config/infra writes (compose, Dockerfile, `*.tf`, CI workflows, ...)
    now nudge, while spec/docs/generated/lockfiles stay exempt.
  - **Three-tier version-pin policy (F12).** `check-version-pins.sh` no longer
    denies every older major. It reads endoflife.date per cycle: a cycle past its
    EOL (date in the past, or `eol: true`) is **denied**; a still-supported cycle
    behind current stable gets a non-blocking **advisory**; the latest stable (or
    newer) is **silent**. EOL responses are cached per slug per UTC day (atomic
    write; failures never cached), and the date comparison is portable POSIX
    (`sort`, not the `<` operator that `test` leaves undefined).
  - **Tool-aware content inspection (F13).** Only the *introduced* text is checked -
    `Write.content`, `Edit.new_string`, every `MultiEdit` `new_string` - never
    `old_string`, so bumping an image tag upward is not blocked by its old value;
    Bash command text is intentionally skipped (documented bypass; the CI repo-scan
    is the backstop).
  - **Fixture suite + CI wiring (`hooks/tests/run.sh`).** 42 hermetic cases assert
    each hook's decision (deny / advisory / silent) plus the extraction and
    classification helpers, stubbing the network via `STEER_EOL_FIXTURE_DIR`. Wired
    into `mise run ci` as the new `hooktests` task, and the `shell` lint gate now
    also covers `hooks/lib` and `hooks/tests`.

## 1.48.0

- **New `/steer:next` - read-only workspace navigator.** Delivers the cross-workflow
  arbitrator that 1.47.0 deferred. Where each workflow skill's
  `## Recommended next actions` block is locality-bound (it recommends only from
  its own invocation), `/steer:next` is the one tool that reconstructs the **whole
  workspace state cold** and arbitrates the single best action across *unrelated*
  workflows.
  - **Reconstructs** branch/PR + CI/merge state, `/spec` feature `Status`, open
    questions (`impact`/`required_before`), `Proposed` ADRs, tracker issue
    lifecycle states (via `/steer:tracker-sync`, MCP-first/`gh` fallback), work
    claims (`steer:state`/`steer:branch`), and `spec/.version` drift - then emits a
    state-reconstruction summary plus the standard `## Recommended next actions`
    block ending in one `Current recommended action`.
  - **Reuses, never forks, the contract** in `templates/reference/NEXT-ACTIONS.md`
    (same five categories + shared safety precedence). It carries its own
    workspace-level dimension table and defers *how* to resolve each state to the
    owning skill (`/steer:work`, `/steer:spec`, `/steer:questions`, ...); it never edits,
    commits, publishes, merges, or advances state. No `/spec` spine -> the only
    action is bootstrap (`/steer:init`/`/steer:adopt`).
  - **New `templates/reference/next-fixtures/`** - prose golden scenarios (not
    executable) pinning the cross-workflow arbitration: secret > PR review,
    blocking question > ready work, stale-reconcile > new work, the human-decision
    tie-break, release-gating > optional bookkeeping, all-clean, and the
    no-spine short-circuit.
  - Wired into the router (`00-router.md`) and surfaced as the `/steer:next`
    command; the 1.47.0 "not yet built" forward-reference in `NEXT-ACTIONS.md` now
    points at the shipped navigator.

## 1.47.0

- **Standardized "Recommended next actions" handoff.** Every major workflow now
  ends with a deterministic, read-only `## Recommended next actions` block that
  derives the next step from observed repo/spec/tracker state - so a workflow
  reconnects its artifacts to the next human or agent action instead of just
  stopping.
  - **New shared convention** `templates/reference/NEXT-ACTIONS.md` owns all the
    shared logic: the five categories (`Blocking now`, `Human decision required`,
    `Required before production`, `Recommended`, `Complete`), a two-level
    precedence (universal safety + skill-local lifecycle), the derivation rule
    (reuse existing state enums; never "always run X"), the output format, and the
    **read-only + locality** rules. The canonical field is `Current recommended
    action` (an *action*, not a command); a `Suggested command` is offered only
    when a real command applies, and `No action is currently required.` is allowed.
  - **New `templates/reference/next-actions-fixtures/`** - prose golden scenarios
    (not executable) that pin the intended arbitration and guard against drift.
  - **Wired into ten skills**, each with its own domain state->action table:
    `/steer:adopt`, `/steer:audit`, `/steer:spec`, `/steer:work` (Phase 1) and
    `/steer:build`, `/steer:drift`, `/steer:questions`, `/steer:init`, `/steer:sync`,
    `/steer:issues`, `/steer:adr` (Phase 2). `/steer:audit` keeps its boundary (routes
    *potential* concerns to specialists; only a confirmed secret is a stop), and
    `/steer:work` post-merge reconciliation is owned by `resume` (no redefinition of
    `finish`).
  - A repo-wide `/steer:next` navigator that arbitrates across unrelated workspace
    state is intentionally **deferred** to a later release.

## 1.46.0

- **Backlog producers - findings flow into the backlog.** Closes the loop so the
  backlog is fed from every source, not just PO capture.
  - **`/steer:issues publish-adoption`** - reconciles selected
    `spec/PRODUCTIONIZATION.md` gaps into `kind=finding` + `source:adoption`
    issues (stable `finding-key`; reconcile, don't duplicate). After publication
    the **GitHub issue is canonical** for ownership/lifecycle/closure;
    `PRODUCTIONIZATION.md` stays an assessment snapshot + evidence source that
    records the issue ref but does not track its status. Pointer added to
    `/steer:adopt`.
  - **`/steer:issues publish-findings --source code-review|security-review`** -
    files `kind=finding` issues with the matching `source:*` from a review pass.
    **Security findings redact secrets / exploit detail** and default to human
    review before public disclosure. Pointer added to `/steer:audit`.
  - **CI-failure policy** in `ISSUE-WORKFLOW.md` - transient -> none; reproducible
    on the default branch -> create/reconcile a `bug` with `source:ci` (stable
    key); recurring flake -> one keyed issue; PR-specific -> comment on the PR
    unless it outlives the PR.
  - (Implementation-discovered work and the closed `steer:kind`×`source` taxonomy
    were already established in 1.44.0 / 1.43.0.)

## 1.45.0

- **Repository bootstrap for the issue-first backlog.** Makes a GitHub-adopted
  repo actually carry the contract: real Issue Types, an existing label
  taxonomy, a Project owner, and honest Project-bootstrap claims.
  - **Issue Forms set the GitHub Issue Type** - `bug.yml` -> `type: Bug`,
    `feature.yml` -> `type: Feature`, `product-question.yml` -> `type: Task`;
    `improvement.yml` sets no Type (classified at triage into Feature/Task/Bug).
    Dropped the duplicate `bug`/`feature` kind labels; reconciled `source:po` ->
    `source:human` to match the canonical `steer:source` vocabulary.
  - **`/steer:issues bootstrap-labels`** (new) - idempotently creates/reconciles the
    canonical `source:*` / `needs:*` / `risk:*` set (`gh label create --force`)
    so form and agent labels actually apply (GitHub silently drops a label that
    doesn't exist). The canonical list lives in `templates/reference/LABELS.md`.
    `/steer:init` and `/steer:adopt` now run it when the tracker is GitHub Issues.
  - **`tracker.md` gains `project.owner`** (Project numbers are owner-scoped) and
    documents the `Status`-mirrors-`steer:state` relationship; the `labels:` map is
    reconciled to the canonical `source:*` vocabulary.
  - **Project bootstrap is honest** - `/steer:issues project bootstrap` creates/
    reconciles fields + options and **outputs manual view-creation instructions**
    (`gh` has no saved-view API) rather than claiming to have created views.
    `sync` is specified deterministically: discover field/option IDs from names
    at runtime, add the issue if absent, mirror `steer:state` -> `Status`, report
    missing/renamed fields, and degrade when the `project` scope is missing.

## 1.44.0

- **Local execution workflow - issue-first routing and the `/steer:work` skill.**
  Builds on the issue contract (1.43.0) to make the local, issue-first model
  operational. `/steer:issues` owns the backlog; the new `/steer:work` owns execution.
  - **New always-on rule `36-issue-first`** - in a GitHub-adopted repo
    (`system: github`), every code/config/infra/behavior change has a GitHub
    issue before the first repository mutation; explicit fix/implement/add
    requests create without confirmation, capture-only/ambiguous language does
    not. Scoped to GitHub-adopted repos; non-GitHub and pre-`/spec` repos keep
    today's flow.
  - **Router** now sends bare issue work ("work on #123", "fix #123", "implement
    #123 and #124") to `/steer:work`, and unissued mutations through find-or-create
    then `/steer:work`; capture-only -> `/steer:issues capture`, backlog list ->
    `/steer:issues status`.
  - **New `/steer:work` skill + command** - `start` / `resume` / `status` /
    `finish` with distinct, idempotent semantics: validate -> claim (refusing to
    override a conflicting claim/branch) -> branch (repo convention, else
    `issue/<n>-<slug>`) -> load specs -> implement -> test -> update the managed
    block -> open the PR -> transition. Completion is explicit (PR opened ->
    `validate`, never `done`); one branch/PR per issue by default; discovered
    out-of-scope work becomes a separate linked issue. A CLI implement request
    authorizes local edits + tests; commit/push/PR follow autonomy rules;
    merge/deploy are never implied.
  - **`/steer:tracker-sync` is now the generic tracker-metadata gateway** - adds
    `search`/`get`/`find-or-create`/`create`/`update`/`comment`/`set-type`/
    `label`/`transition`/`assign`/`link-parent`/`link-pr`/`close`/`add-to-project`
    as the single low-level layer `/steer:issues` and `/steer:work` call. The boundary
    is tracker metadata only - **git and PR delivery are not gateway operations**.
    `set-type` degrades when org Issue Types are unavailable. Fixed the tracker
    detection to read the `system: github` frontmatter key (not the old
    `System: GitHub Issues` prose).
  - **Intent-aware confirmation** replaces the blanket "creating issues is
    outward-facing -> confirm" in `/steer:issues` and `/steer:tracker-sync`.
  - **Definition of Done, End of session, and Commit autonomy** updated for the
    issue-first model (issue exists before first mutation; `steer:state` reflects
    reality; PR references the issue; discovered work filed separately).
  - **New safety-net hook `check-issue-before-mutation.sh`** - a non-blocking,
    once-per-session POSIX-`sh` nudge (no `jq`) that fires on the first
    source-code write in a `system: github` repo. Primary enforcement stays in
    routing + skills.

## 1.43.0

- **Issue contract v2 - the schema groundwork for an issue-first, local-first
  backlog.** This is the normative-contract PR; no rule or skill behavior depends
  on it yet (routing, `/steer:work`, and bootstrap land in following changes). The
  machine-readable issue format in `ISSUE-SCHEMA.md` and the lifecycle in
  `ISSUE-WORKFLOW.md` now describe a backlog where every repository mutation has
  a GitHub issue first.
  - **Closed `steer:kind` enum** - `feature · bug · task · finding · spec-question ·
    spec-drift · audit-run`. The former `audit-finding` kind is replaced by a
    generic `finding` keyed by `finding-key` + `steer:source`; parsers still accept
    `audit-finding` as a prior alias and migrate it.
  - **New canonical markers** - `steer:state` (base lifecycle source of truth, with
    a Project field mirroring it when enabled), `steer:source` (canonical origin;
    the `source:*` label is derived), `steer:dedupe-key` (generic conceptual
    identity), plus optional `steer:claimed-by` / `steer:branch` / `steer:pull-request`.
    `steer:schema` is bumped to `2` and documented as the schema-version marker
    (no second marker introduced - one source of truth).
  - **Marker requirement matrix** - which markers are required for agent-created
    vs human issues before/after first agent touch.
  - **Lifecycle is a closed enum with per-kind readiness** - `inbox · exploring ·
    ready-for-spec · ready-for-dev · in-progress · validate · blocked · done`
    (no standalone `ready`). Bugs/tasks/deterministic findings skip the spec
    gates; questions/drift need a human decision first. Completion is explicit:
    opening a PR -> `validate`, never `done`; `done` ⇔ a closed issue; a PR closed
    without merge returns to `in-progress`/`blocked`; `blocked` is reachable from
    any non-terminal state and returns to the prior state.
  - **Concurrency-safe managed-block protocol** - re-fetch-before-write, recompute
    once on a detected change, stop and report on a second change, never overwrite
    unseen edits; duplicate/malformed blocks **fail closed** (body unchanged +
    proposed repair). Original human Issue-Form content is immutable - agents
    append a managed block, never rewrite form responses.
  - **Taxonomy table** - GitHub Issue **Type** × `steer:kind` × `source:*` as three
    orthogonal axes, with capability degradation when org-level Issue Types are
    unavailable (continue on `steer:kind`, no duplicate kind-labels).
  - **Exact-only deduplication** - explicit `#N` -> `finding-key` -> `feature-id`+kind
    -> `question-id` -> `dedupe-key` auto-reuse; semantic title search yields
    candidates only; searches all states, scoped to the current repo; multiple
    exact matches stop and report.
  - **New/updated body templates** in `templates/github/issue-bodies/` -
    `feature`, `bug`, `spec-question`, `generic-task`, and `finding` (migrated
    from `audit-finding`); existing templates carry `steer:state`/`steer:source` and
    `schema=2`. **Normative conformance fixtures** added under
    `templates/reference/fixtures/managed-block/` (paired input/expected - not a
    test runner). Fixed the stale `../github/issue-forms/` link to the real
    `../scaffold/github/ISSUE_TEMPLATE/` path.

## 1.42.0

- **`/steer:adopt` no longer manufactures ADRs from inference.** Adoption used to
  reverse-engineer an `Accepted` ADR for each hard-to-reverse as-built choice -
  inventing the context, "alternatives considered," and approval status from the
  code alone. The code proves a choice *exists*, not *why* it was made or that
  anyone ratified it, so this could silently launder a standards violation (e.g.
  raw SQL stamped `Accepted` while the same run flagged it as a gap) into an
  approved exception.
  - **Governing rule: no ADR from inference.** Step 6 now *inventories* as-built
    architectural choices as **facts + evidence + conformance + disposition + a
    decision candidate** in `PRODUCTIONIZATION.md`. An ADR is authored only when a
    **human makes an explicit forward decision** during adoption (retain, replace,
    rewrite, reject), and stays `Proposed` until a named decider accepts it -
    generic adoption-PR approval does not ratify it.
  - **New `PRODUCTIONIZATION.md` section** - *Architectural choices requiring
    decision* - preserves choices the gap table doesn't capture (auth model,
    tenancy, deployment platform, db engine, ...) without fabricating rationale.
  - Updated `skills/adopt/SKILL.md`, `commands/adopt.md`, and
    `templates/spec/productionization.md` (the adoption-progress checklist + the
    new section). `audit` remains the defense-in-depth net that later flags
    architectural choices still lacking an ADR.

## 1.41.0

- **Skill discovery metadata.** Frontmatter housekeeping across all skills - no
  workflow-body changes.
  - **`when_to_use` split.** Separated each skill's capability `description` from
    its automatic-invocation triggers using the supported `when_to_use`
    frontmatter field, across all 17 skills. Cleaner classification; the combined
    `description` + `when_to_use` stays under Claude Code's 1,536-char listing cap.
  - **Removed nonexistent aliases.** Dropped `/e22-idea` and `/e22-prototype` from
    `build`'s metadata - they were never real commands (skill command names
    are structural, derived from the directory, not from prose).
  - **`argument-hint` autocomplete.** Added `argument-hint` to the arg-taking
    skills (`build`, `spec`, `spec-scaffold`, `issues`,
    `tracker-sync`) using their actual accepted argument values.

## 1.40.0

- **GitHub Issues lifecycle - Phase 3: reconciliation and Projects.** Completes
  the integration on top of Phases 1-2 (v1.38.0, v1.39.0).
  - **Reconciling audit.** `/steer:audit` now defines the full cross-run lifecycle:
    findings are keyed by a stable, never-line-based **`finding-key`** (the
    conceptual defect) with a separate **`evidence`** fingerprint for the observed
    lines, so moving code updates evidence rather than forging a new finding.
    Re-runs reconcile - same key -> update; gone -> comment + close; changed ->
    update evidence; new -> create; false positive -> stays closed. Auto-close is
    gated by a confidence rule (**`resolution_mode: deterministic`** may
    auto-close; **`reviewer-confirmed`** judgment calls need a human yes).
    **Audit-run records are immutable history** - one per run (`audit-id`), never
    re-edited. Schema + `audit-finding` template gain the `evidence` marker.
  - **Repo-wide reconcile.** `/steer:issues reconcile --all` sweeps the spine +
    tracker and reports every disagreement (dangling refs, closed-feature/open-
    issue mismatches, approved specs missing a tracker ref, drift issues that no
    longer reproduce, parentless sub-issues, stale `Status` after merge, closed
    question issues with a still-`open` `Q-NNN`). Bounded single-issue reconcile
    stays the Phase 2 behavior.
  - **Optional Projects.** New `/steer:issues project [bootstrap|sync]` creates the
    recommended fields/views and sets item field values via `gh project`, gated
    on `project.enabled` in `tracker.md` and **degrading gracefully** when
    Projects / org-level issue fields (public preview) are unavailable - the base
    lifecycle never depends on them.
  - **Sub-issue fallback** is explicit in `decompose`: native GitHub parent/
    sub-issue links when available, else `Parent: #N` + `<!-- steer:parent-issue=N -->`
    and a generated checklist.

## 1.39.0

- **GitHub Issues lifecycle - Phase 2: the `/steer:issues` orchestrator + safe local
  lifecycle.** Builds on the Phase 1 contracts (v1.38.0).
  - **New skill `/steer:issues`** - the PO-facing lifecycle workflow above the
    low-level `/steer:tracker-sync` gateway. A **thin orchestrator**: delegating
    modes (`brainstorm`/`materialize` -> `/steer:spec`, `publish-audit` ->
    `/steer:audit`, `publish-drift` -> `/steer:drift`) and net-new modes (`capture`,
    `triage`, `decompose`, `status`, bounded `reconcile #issue|feature-id`). All
    GitHub reads/writes route through `/steer:tracker-sync`; issue updates touch
    only the `steer:managed` block; creates are idempotent (find-by-marker).
    `materialize` sets `Status: proposed` only - approval stays a separate
    explicit step; `decompose` requires an approved intent unless `--prototype`.
    Ships a `/slash` alias.
  - **`/steer:spec validate [feature-id|--all]`** - a local, GitHub-independent
    structural check over the open-question contract: open blocking question in
    an approved intent, deferred missing `owner`/`required_before`, closed-issue
    but still-`open` question, promoted-without-ref, resolved-without-resolution.
    Runs at `/steer:spec approve` (a blocking question **blocks approval**) and is
    called by `/steer:issues` and `/steer:drift`. Defense in depth: correctness holds
    even when the tracker is unreachable.
  - **Question-reconciliation floor** - enforced from this release so the
    per-feature lifecycle can't silently lose a promoted-then-answered question
    before implementation proceeds on stale intent.
  - **Wiring.** `/steer:audit` now emits the two-level audit-run + finding-key
    children; `/steer:drift` emits decision-checklist `spec-drift` bodies and
    reaffirms it never auto-resolves; `/steer:questions` applies the keep-vs-promote
    test, keeps the structured `Q-NNN` and sets its `tracker:` field on promotion;
    `/steer:spec` gates approval on `validate`. The router lists `/steer:issues`.

## 1.38.0

- **GitHub Issues lifecycle - Phase 1: contracts and scaffold.** Lays the
  machine-readable foundation for an issue-driven product lifecycle, ahead of the
  `/steer:issues` orchestrator skill (Phase 2) and repository-wide reconciliation
  (Phase 3).
  - **Machine-readable issue contract.** New `templates/reference/ISSUE-SCHEMA.md`
    defines hidden identity markers (`steer:schema`, `kind`, `feature-id`,
    `finding-key`, `audit-id`, ...), stable section headings, **managed-block
    boundaries** (`<!-- steer:managed:start/end -->` so agent updates never clobber
    human edits), idempotency rules, and a schema-compatibility policy.
  - **Lifecycle reference.** New `templates/reference/ISSUE-WORKFLOW.md` owns the
    capture -> brainstorm -> validate -> materialize -> shape -> implement lifecycle,
    the `Status` state model + **authority table** (which transitions an AI may
    propose vs perform), the small label taxonomy (`source:*`/`needs:*`/`risk:*`),
    issue types, and optional GitHub Project field/view guidance.
  - **Structured open questions.** `spec-framework.md` now defines a normative
    machine-readable question format - stable `Q-NNN` IDs with
    `status`/`impact`/`owner`/`required_before`/`tracker` - plus the
    `/steer:spec validate` contract (the GitHub-independent floor that blocks an
    approval while a blocking question is open). Adopted in the `feature-intent.md`
    and `vision.md` templates.
  - **Agent issue-body templates** (plugin-internal, not installed):
    `templates/github/issue-bodies/{audit-run,audit-finding,spec-drift,technical-task}.md`,
    each managed-block-wrapped with identity markers - including the stable,
    never-line-based audit `finding-key`.
  - **YAML Issue Forms.** The bundled scaffold's Markdown issue templates are
    replaced by PO-friendly forms (`feature.yml`, `bug.yml`,
    `product-question.yml`, `improvement.yml`); forms are human UI only - agents
    render the same semantic fields into the issue contract, never submit a form.
  - **`tracker.md` frontmatter.** A deterministic config block (system,
    repository, ref format, optional `project`/`workflow`/`labels`/`fields`) with
    **safe unset defaults** - no fabricated repository or project number.
  - **Wiring.** Rules `35-issue-tracker` (keep-vs-promote, names `/steer:issues`)
    and `30-spec-workflow` (capture-first -> materialize path) updated; `MANIFEST`
    and a `MIGRATIONS` ledger entry cover the form swap + frontmatter splice for
    existing repos via `/steer:sync`.

## 1.37.1

- **Docs: de-dup open-questions placement between reference files.** The
  `intent.md`-vs-`vision.md` placement rule for `## Open questions` was stated in
  both `spec-framework.md` (canonical, under Structure) and re-derived in
  `TRACEABILITY.md`'s routing table. The routing-table row now points to
  `spec-framework.md` instead of restating the split, keeping a single source of
  truth. No behavior change.

## 1.37.0

- **New skill `/steer:spec` - brainstorm a feature spec without building it.** The
  no-build counterpart to `/steer:build`: it scaffolds the feature spine, drives
  the intent interactively (problem -> users -> outcome -> acceptance criteria),
  sweeps open questions to resolution, and **stops at an approved intent**. Its
  defining guardrail is that it never creates or edits anything under `/apps` or
  `/packages` - if asked to build, it points to `/steer:build` rather than crossing
  the line. Fills the gap where the only way to "just think about the spec" was
  to chain `/steer:spec-scaffold` + `/steer:questions` while dodging `/steer:build`.
- **New skill `/steer:tracker-sync` - GitHub Issues pull/push for the `/spec`
  spine.** Removes the manual copy-paste at the tracker boundary. **pull**
  materializes issues as the one-file-per-issue markdown export `/steer:drift`
  consumes (and can import a ticket's acceptance criteria into an `intent.md`);
  **push** files the `spec-drift` issues `/steer:drift` previously only *described*,
  promotes `## Open questions` to issues (swapping in the ref), and opens
  feature-request issues from an approved intent. Integration is **MCP-first**
  (the GitHub MCP server already shipped in `scaffold/mcp.json`), falling back to
  the **`gh` CLI**, then to **manual export** - and it stays a GitHub-only
  accelerator: a non-GitHub tracker (Jira/Linear/...) keeps the manual export path.
  Pushes are idempotent and confirmed once before creating. It moves *pointers
  and findings*, never the spec itself - `/spec` remains the source of truth.
- **Wiring.** `/steer:drift` now offers `/steer:tracker-sync pull` instead of pasting
  (GitHub trackers) and hands its findings to `push`; `/steer:questions` delegates
  question-promotion to `push`; rule `35-issue-tracker` notes the accelerator;
  the router (`00-router`) lists both new skills. Both ship `/slash` aliases.

## 1.36.0

- **`/steer:questions` resolves settled answers in the same change instead of
  asking per item.** The skill folded *every* answer back into the spec only on
  an explicit yes - including code-facts it had just grounded from the code and
  decisions the human had already made in the session - so a sweep stalled on a
  string of "shall I apply this?" confirmations for edits that decided nothing
  new. Step 6 is now tiered: an answer that **makes no new decision** (a
  code-fact, or a decision already made) is applied in the same change - along
  with the docs that must stay consistent with it, like a `CLAUDE.md` one-liner
  or a superseding ADR - with the **PR as the gate**; only a **genuine unmade
  decision** (product/policy/architecture, or anything high-risk) is routed for
  a yes, and an unanswerable one still stays open rather than being guessed.
- **New org rule: *applying a decision already made is not a new decision*
  (`32-living-docs`).** Propagating a settled choice into the artifacts that
  should reflect it is living-docs upkeep - make the edit in the same change and
  let the PR (rule `95-not-the-gate`) be the gate. Pausing for a yes is reserved
  for an *unmade* decision, a high-risk area, or an edit that would clobber
  filled-in content. The read-only audits (`/steer:drift`, `/steer:audit`) and the
  anti-clobber sweeps (`/steer:sync`, `/steer:tidy`) are unchanged.

## 1.35.1

- **`/steer:questions` now reliably retires a legacy `SPEC-QUESTIONS.md`.** The
  skill already intended to migrate the retired standalone file into the spine
  and delete it before sweeping, but the instruction was weak enough that a run
  could treat `SPEC-QUESTIONS.md` as a live working store - answering questions
  in place and deferring the file's retirement to "a later step," leaving it on
  disk. Step 1 is now a hard gate: migration and deletion happen together,
  unconditionally, before any answering; keeping the file alive (updating it in
  place, parking resolved/deferred items in it, or deferring retirement) is
  explicitly forbidden. Added a "Done when" backstop: a run that leaves the
  legacy file behind is not done.

## 1.35.0

- **New `/steer:sync` skill - carry an already-bootstrapped repo forward to the
  current plugin.** `/plugin update` refreshes the plugin, but the `/spec` spine
  and bundled scaffold a repo *materialized* at bootstrap stay frozen at the
  version that wrote them. `/steer:sync` closes that gap: it applies pending
  structural migrations, runs the additive Template reconciliation across the
  materialized spine + scaffold, and re-stamps the spine version - read-then-
  propose, never clobbers, lands a `feat/*` PR. It is the
  repo-structure-vs-plugin-conventions axis, distinct from `/steer:drift`
  (spec-vs-tracker) and `/steer:audit` (code-vs-standards). Has a `/steer:sync`
  command alias.
- **Spec-spine version stamp (`/spec/.version`).** `/steer:init` and `/steer:adopt`
  now write the plugin version they bootstrapped at; `/steer:sync` reads it,
  applies migrations newer than it, and re-stamps. Resolved from `plugin.json`,
  never memory.
- **Migration ledger (`templates/reference/MIGRATIONS.md`).** Single source of
  truth for **non-additive** structural changes (renames/moves/deletions) the
  purely-additive Template reconciliation can't express. Each entry is keyed by
  introducing version and is idempotent + self-detecting (precondition + action).
  Seeded with the v1.22.0 `PRODUCTION-READINESS.md` -> `PRODUCTIONIZATION.md`
  rename, which `/steer:adopt` previously hard-coded inline; adopt and build now
  delegate to the ledger so future renames need no skill edits. The
  spec-framework reconciliation convention documents the additive-vs-structural
  split and the stamp.

## 1.34.0

- **The plugin replaces `repository-template` as the bootstrap source.** The
  full repo scaffold is now **bundled** at `templates/scaffold/` (mise.toml +
  standard tasks, compose.yaml, CI + `@claude` workflows, PR/issue templates,
  configs, `.env.example`, `.claude/settings.json`, editor config, infra
  conventions - dotfiles stored without the leading dot; `MANIFEST.md` carries
  the install map and per-file adapt notes). `/steer:init` Path B and
  `/steer:adopt` step 10 now instantiate from this bundle instead of fetching
  `element22llc/repository-template`; `/steer:init` Path A is reframed as the
  *legacy-fork* path and back-fills the new artifacts. The spec spine templates
  (`vision`, `users`, `glossary`, `design-source`) moved into `templates/spec/`
  alongside the per-feature ones. The starter app is deliberately **not**
  bundled - bootstrap scaffolds the real first app. README gains
  bootstrap-with-the-plugin + migration-from-the-template sections.
- **Living documentation is now an always-on rule (`32-living-docs.md`).**
  Claude's natural-language-to-spec role is explicit: the PO/dev speaks plainly;
  Claude routes each statement to its owning artifact *as the work happens*
  (intent/acceptance -> `intent.md`, decisions/trade-offs -> `contract.md`/ADR,
  ambiguity -> `## Open questions` - never guessed, usage/roles/config ->
  the app guide, what/why/who-asked -> action history) in the same PR as the
  code, in the right register per audience (PO plain-language, dev precise).
- **New `/spec` artifacts, all template-backed (`templates/spec/`):**
  `/spec/HISTORY.md` (**action history** - append-only what/why/who-asked/refs
  log for auditability, onboarding, review evidence, and drift-over-time;
  `history.md`), `/spec/tracker.md` (**client-agnostic issue-tracker
  declaration** - Jira/GitHub Issues/Linear/Azure DevOps/other; `tracker.md`),
  and `/spec/app/README.md` (**app knowledge docs** - usage, workflows, roles &
  permissions, configuration, limitations, troubleshooting, runbook, release
  notes; `app-docs.md`). `feature-intent.md` gains a `> Tracker:` header line
  and tracker-agnostic issue-ref guidance. Layout rule and spec-framework
  structure updated to match.
- **Issue-tracker integration is an always-on rule (`35-issue-tracker.md`).**
  Only `/spec/tracker.md` knows which tracker is in use; specs/PRs/history
  write refs in its declared format. Tracker-item acceptance criteria are
  copied into the intent (repo stands alone; ref points back); untracked
  questions live in `## Open questions` and are promoted to tracker items when
  they need scheduling.
- **Pre-merge drift gates (`55-drift-gates.md`) + PR-template checklist.**
  Eight review-sensitive classes - intent drift, contract drift, undocumented
  behavior change, security-sensitive, compliance-impacting, operational,
  local-setup/deployment, app-docs invalidation - must be flagged in the PR
  when noticed and block merge until the human reviewer explicitly resolves
  them (Claude may not waive its own flag). The scaffold's PR template carries
  the checklist plus a living-docs sync section; Definition of Done and the
  end-of-session checklist gain matching items.
- **Audit-aligned delivery rule (`75-compliance.md`).** The workflow is SOC 2 /
  ISO 27001-**aligned** - explicitly *not* a compliance claim - mapping the
  artifacts to traceability, review evidence, change history, access-conscious
  defaults, and human accountability (PO approves intent; dev approves the PR;
  humans own production readiness).
- **New `/steer:traceability` skill + `templates/reference/TRACEABILITY.md`.**
  The full prose behind the four new lean rules: the NL->artifact routing
  table, extraction discipline, PO-facing vs dev-facing register split, action
  history format, app-docs conventions, the tracker adapter table, drift-gate
  mechanics, the SOC 2 / ISO 27001 expectation->artifact evidence map, and
  worked PO-day/dev-day examples. Registered in the router; the `steer`
  loader skill's rule list updated (17 -> 21 files).
- **`/steer:build` bootstraps and documents like the rest of the flow.** Step 1
  now covers the no-scaffold case (plugin-driven bootstrap, PO-adapted), and
  handoff seeds the app guide from the demo-validated intents and appends the
  build to `/spec/HISTORY.md`. `check-unmanaged-repo.sh`'s nudge names the
  bundled scaffold and the living-docs spine.

## 1.33.0

- **New `/steer:audit` skill - a repeatable, read-only, whole-repo health audit.**
  Until now the standards had a one-time onboarding triage (`/steer:adopt`), a
  spec-vs-spec conformance check (`/steer:drift`), and diff-scoped reviews
  (`/code-review`, `/security-review`, `/simplify`) - but nothing that sweeps an
  already-adopted, steady-state repo across the standards dimensions and returns a
  **leverage-ranked** cleanup backlog. `/steer:audit` fills that gap. It audits nine
  dimensions anchored to the baseline (spec coverage, architecture &
  boundaries, data layer, input validation & config, error handling & escape
  hatches, testing, toolchain & dependency health, design consistency, DX & docs),
  **vets** every candidate finding against the cited `path:line` (subagents
  over-report), ranks survivors by leverage (impact ÷ effort × confidence), and
  routes results into the existing flow: `audit` issues for code-health findings,
  `/steer:adr` for architectural calls, `## Open questions` for spec gaps. It is
  **read-only** - no code/spec edits, no commit - and **defers** correctness to
  `/code-review`, security to `/security-review`, and mechanical cleanup to
  `/simplify` rather than re-implementing them. Invokable as `/steer:audit` (command
  alias) or the `audit` skill.

## 1.32.0

- **UI craft now comes from Anthropic's `frontend-design`, re-listed not
  re-authored.** Until now nothing in the standards guided *aesthetic* UI
  quality when there was no design export - Claude fell back to generic AI
  defaults. Rather than maintain our own design skill, the marketplace now
  re-lists Anthropic's official `frontend-design` plugin via a `git-subdir`
  source pinned to a SHA (`/plugin install frontend-design@e22-plugins`; bump
  the SHA to update). We carry a pointer, not the prose - zero duplicated
  content.
- **Design-source guidance reweighted toward the common case: no / partial
  export.** Rule `90-design-sources.md` and `DESIGN-SOURCES.md` previously led
  with "features originate from a Claude Design export" and framed the export as
  authoritative. Most features have **no export, or only a partial one**, so the
  guidance now leads there: build the UI deliberately with `frontend-design`
  (scoped to a professional/enterprise default, the standard Next + TS + Tailwind
  stack, and accessibility), defer to a committed export only for the screens it
  actually covers, and anchor product-wide uniformity in `DESIGN.md`.
- **`DESIGN.md` gains a third origin - "established while building without an
  export."** Joins "distilled from an export" and "reverse-engineered by
  `/steer:adopt`": when there is nothing to distill, `DESIGN.md` *is* the record of
  the design decisions made while building, seeded from the first feature and
  grown as patterns recur - the thing that stops an export-less product drifting
  into differently-styled screens. The `/steer:design-sources` skill summary and
  the reference's new "Building UI without a (full) export" section spell out the
  workflow.

## 1.31.0

- **`/steer:adopt` now captures the as-built design, not just the spec.** Adoption
  reverse-engineered `/spec`, ADRs, and a productionization brief from a
  vibe-coded app's code - but never the **design**, so an adopted repo had no
  `DESIGN.md` to iterate on (the scaffolding sync didn't even pull in the
  template's stub). A new **step 7, "Capture the as-built design,"** reverse-
  engineers a root `DESIGN.md` from the running UI - the Tailwind theme, CSS
  custom properties, fonts, the palette/spacing/radius scales in use, and
  recurring component styling - written in the `@google/design.md` format and
  linted, under the same "as-built, dev-confirms, never invent" discipline as
  the spec extraction. **Crucially, a Claude Design export is no longer a
  prerequisite** - the code itself is the source. The step is skipped (and noted
  in `PRODUCTIONIZATION.md`) for backend-only repos with no UI surface, and the
  scaffolding-sync step (now step 10) is told never to overwrite a captured
  `DESIGN.md` with the template stub. Old steps 7-11 shift to 8-12.
- **`DESIGN.md` framing decoupled from exports.** `DESIGN-SOURCES.md` now states
  `DESIGN.md` has two legitimate origins - distilled from a design export
  (Greenfield/feature) **or** reverse-engineered from the as-built UI
  (Brownfield `/steer:adopt`) - so the file is no longer presented as something
  that only exists when a design export does.

## 1.30.0

- **`/steer:questions` no longer balloons into a costly codebase sweep.** The skill
  was cheap by design (grep the `## Open questions` sections, ask a human), but it
  had a blind spot: in an `/steer:adopt`-reverse-engineered spec, most open
  questions are *factual* - "is `X` dead code?", "does the client or server
  enforce this?", "what roles exist?" - not decisions. With no guidance on that
  class, a model correctly refuses to ask the PO/dev what their own code does and
  investigates instead - reaching for the most expensive tool available (one
  Explore agent per subsystem). One real run fanned out 4 agents and burned
  ~350k tokens to answer questions a handful of greps would settle. The skill now
  closes the gap with an explicit **triage step (step 4)**: split the worklist
  into **code-fact** (ground by targeted inline reads of the named file/symbol,
  batched, proposed as dev-sign-off) vs **human-decision** (route to PO/dev as
  before). A hard cost guardrail forbids per-question / per-subsystem
  investigation fan-out - at most one bounded subagent for the *entire* batch, and
  only when a broad cross-file search genuinely can't be done inline. Questions
  too costly to ground are left open and flagged rather than swept.
- **Leaner gather.** Step 2 now treats the grep's `-A20` window as sufficient
  context and tells the skill not to read each owning file wholesale - open a file
  only for a bullet the grep didn't capture, and only its `## Open questions`
  section.
- **Aligned the "never guess" contract.** The intro and step 8 now distinguish
  *inventing a decision* (still forbidden) from *grounding a code-fact in the
  actual code* (the cheap, correct move), so the read-then-propose guarantee no
  longer reads as "never look at the code."
- Updated `skills/questions/SKILL.md`.

## 1.29.1

- **Fix: `/steer:drift` skill frontmatter failed to parse, breaking the whole
  plugin.** The `drift` `SKILL.md` description was an unquoted YAML plain
  scalar containing `Read-only:` - the colon-space made the parser treat it as
  a nested mapping key and silently drop all frontmatter, so `claude plugin
  validate` errored and the loader rejected the plugin (every skill/command,
  e.g. `/steer:questions`, showed as "command not found"). Wrapped the description
  in double quotes. Guard for the future: any skill/command `description:`
  containing `:` (colon-space), `#`, leading `[`/`{`/`*`/`&`, or a leading
  quote must be quoted.

## 1.29.0

- **`/steer:questions` now auto-heals a retired `SPEC-QUESTIONS.md`.** The
  standalone file was retired in 1.25.0 (questions moved into `## Open questions`
  sections next to their context), but a repo forked from a pre-1.25.0
  `repository-template` still carried `spec/SPEC-QUESTIONS.md` on disk - and a
  fresh greenfield build dutifully *filled the stub it found*, re-introducing the
  retired artifact. The skill no longer just *avoids* the file, it migrates it: a
  new **step 1** detects `spec/SPEC-QUESTIONS.md`, routes each `## Open` item to
  its context (feature-specific -> that feature's `intent.md` -> `## Open
  questions`; product-level -> `vision.md` -> `## Open questions`), folds any
  `## Resolved` decision into the owning spec if not already captured, then - on a
  yes - deletes the stray file. It's a **move, not an answer**: nothing is
  invented or resolved during migration, preserving the skill's read-then-propose
  contract.
- **SessionStart nudge surfaces the legacy file.** `check-open-questions.sh`
  counts `## Open questions` items, which never matched the legacy file's `##
  Open` section - so a repo carrying only `SPEC-QUESTIONS.md` got no nudge and the
  heal was never triggered. The hook now also fires when `spec/SPEC-QUESTIONS.md`
  exists (independent of the open-question count), pointing at `/steer:questions` to
  migrate it. Fail-soft, still silent once the file is gone, composes with the
  existing open-question notice. Companion fix in `repository-template` removes
  the stub from the template's spine and adds `## Open questions` to its
  `vision.md`, so new forks no longer ship it.
- Updated `skills/questions/SKILL.md` and `hooks/check-open-questions.sh`.

## 1.28.0

- **`/steer:drift` verdicts are now status-aware, and `🟠 Partial` is a first-class
  verdict.** A drift run against a tracker whose work is mostly open would
  previously flatten every unbuilt unit to `🔴 Missing` with no way to tell a real
  conformance failure from normal backlog - and reviewers smuggled in ad-hoc
  compound verdicts ("Partial / Missing") at epic grain to cope with mixed
  acceptance criteria. Both are now codified:
  - **Tracker status gates Missing.** Phase 1 captures each unit's status
    (Backlog / To Do / In Progress / Done / ...). In Phase 2, **Done-but-Missing =
    true drift / defect** (the priority signal of the audit) while
    **Backlog/To-Do-but-Missing = unbuilt roadmap, expected, not drift** - the
    latter no longer generates `spec-drift` issues. The report leads with the
    real-drift findings so expected-Missing volume can't bury them.
  - **New `🟠 Partial` verdict** for a single unit whose acceptance criteria are
    split (some met, some Missing/Diverged), naming which criteria fall on each
    side. Verdicts are assigned **per unit, not per epic** - an epic is a rollup
    reported as a *verdict spread*, never collapsed to one cell or a compound.
  - **Verdict emoji denotes *kind*, not *severity*** - don't reuse `🔴` to mark a
    "critical" Diverged finding (it collides with Missing); carry severity in a
    separate marker.
  - Coverage table gains a **tracker-status column** so Done-but-Missing reads
    differently from Backlog-but-Missing at a glance.
  - Updated `skills/drift/SKILL.md` only (no `commands/` alias change).

## 1.27.0

- **`/steer:drift` is now a spec-vs-spec diff that *consumes* `/steer:adopt`, not its
  inverse.** 1.24.0 framed drift as "the inverse of `/steer:adopt`" - a spec
  already exists, audit the code against it - and had it compare **code** against
  the `/spec` spine **plus a batch of source tickets**. That's the wrong axis for
  the actual workflow: run `/steer:adopt` to reverse-engineer the **as-built spec**
  from the code (a faithful picture of what the product *does*), then compare that
  as-built spec against the **tracker spec** (what it was *supposed* to do,
  exported as markdown from whatever issue tracker the team uses). Adopt and drift
  are **sequential stages of one flow**, not opposites - drift consumes adopt's
  output. Reworked:
  - **New comparison axis: as-built `/spec` <-> tracker spec** (pure spec-vs-spec).
    The as-built spec stands in for the code (its `contract.md` sections were
    derived from the real code and carry the `path:line` pointers), so drift cites
    that evidence rather than re-auditing code from scratch.
  - **Tracker-agnostic markdown export is a first-class input, decomposed by
    grain.** The intended spec is exported from any issue tracker - **Jira,
    Linear, GitHub Issues, ...** - as markdown; the skill never hardcodes one
    vendor. Phase 1 parses the export - **one file per epic/issue or per
    story/task** - fanning a coarse-grained file out into its constituent
    sub-items + acceptance criteria, normalizing each to an intended-behavior unit
    (tracker key/title kept for traceability).
  - **New verdicts** matched to the spec-vs-spec direction (as-built = reality,
    tracker = intent): ✅ Matches / ⚠️ Diverged / 🔴 Missing (tracker asked, not built) /
    🟡 Unspecified (built, never asked) / ❓ Ambiguous - replacing the old
    Conforms/Drifted/Missing/Extra/Ambiguous code-audit verdicts.
  - **Guard: redirect to `/steer:adopt` when there's no `/spec` spine** - there's no
    as-built spec to diff against until the code has been reverse-engineered.
  - Still **report + propose only** - no code/spec edits, Rule-5 resolution per
    finding (PO vs dev approval noted), `spec-drift` issues for decisions,
    ambiguities to `## Open questions` for `/steer:questions`.
  - Updated `skills/drift/SKILL.md`, the `commands/drift.md` alias, and the
    router (`rules/00-router.md`). The 1.24.0 entry below is left intact as a
    record of what shipped then; this entry supersedes its framing.

## 1.26.0

- **Detect greenfield repos that have no spec spine - push the bootstrap.** A
  brand-new repo with the plugin enabled but no `/spec` (code written from
  scratch with the standards active, but never forked from the template) fell
  through every existing path: the always-on rules were injected, but nothing
  *pushed* the spec-first bootstrap, so sessions silently degraded to toolchain
  conventions only - feature code written ahead of any vision/intent/contract.
  New `hooks/check-unmanaged-repo.sh` (SessionStart) fires when there's no
  `/spec` spine, presenting both bootstrap routes (greenfield `/steer:init` vs
  reverse-engineering `/steer:adopt`) rather than guessing from code volume.
  Fail-soft, silent once `/spec` exists (self-clearing), and silent in the
  plugin's own repo (`.claude-plugin/` guard). Registered after
  `check-open-questions.sh` in `hooks/hooks.json`.
- **Point-of-action nudge when source code is written ahead of a spec.** The
  SessionStart flag fires once, at startup - but a repo that's empty at startup
  can grow its first feature code mid-session, after the banner. New
  `hooks/check-code-before-spec.sh` (PreToolUse, `Write|Edit|MultiEdit`)
  re-asserts spec-first at the moment it's about to be broken: the first write
  of real source code (extension allowlist) into a repo with no `/spec` spine.
  **Non-blocking** - emits `hookSpecificOutput.additionalContext` and exits 0,
  so the write proceeds and the model just sees the reminder - and fires **at
  most once per session+repo** (marker in `TMPDIR` keyed by `session_id` + cwd),
  so it nudges without nagging. Exempts docs/config/scaffolding and anything
  under `spec/` or `.claude/` (writing those is bootstrapping), and is silent
  once `/spec` exists or in the plugin's own repo.
- **Generalized `/steer:init` to cover non-template greenfield, not just forks.**
  `init` previously bailed the moment it found no placeholders - leaving a
  from-scratch non-template repo with no working bootstrap path (the route the
  new hook points greenfield repos at). It's now a two-path skill: **Path A**
  (fresh template fork - the existing placeholder-resolution flow) and **Path B**
  (non-template greenfield - bring the spine + scaffolding in from
  `repository-template`, interview to fill `vision`/`users`/`glossary`, record
  the initial stack as the first ADR, pin the toolchain, then proceed
  spec-first). Repos with substantial pre-existing code still redirect to
  `/steer:adopt`. Updated the skill description, the `commands/init.md` alias,
  and the router (`rules/00-router.md`) accordingly.

## 1.25.0

- **New `/steer:questions` skill - stop open questions from rotting.** Open
  questions were written down once, gated at PO acceptance, then forgotten,
  spread across per-feature `intent.md` sections and a free-floating
  `SPEC-QUESTIONS.md`. The new skill sweeps every open question across the
  `/spec` spine and walks the PO/dev through answering each (read-then-propose:
  it never guesses an answer or edits without a yes), folding each decision back
  into the spec or recording an explicit deferral. Added a `commands/questions.md`
  alias and registered the skill in the router (`rules/00-router.md`) and
  spec-workflow (`rules/30-spec-workflow.md`) rules.
- **SessionStart nudge so questions can't rot silently.** A new
  `hooks/check-open-questions.sh` counts outstanding open questions across
  `vision.md`, every feature's `intent.md`, and `PRODUCTIONIZATION.md` (scoped to
  the `## Open questions` section, skipping resolved `- [x]` items and the
  template's placeholder seed) and surfaces the backlog every session, pointing
  at `/steer:questions`. Fail-soft and silent when there are none - the notice
  clears itself once questions are answered or explicitly deferred.
- **Retired `SPEC-QUESTIONS.md`; questions now live next to their context.**
  Per-feature questions live in that feature's `intent.md` -> `## Open questions`;
  product-level questions (greenfield vision interview, whole-repo adoption) live
  in a new `vision.md` -> `## Open questions` convention. Rerouted all references
  across rules 30/60/90, the spec-framework and design-sources references, the
  `productionization.md` template, and the `spec-scaffold`, `design-sources`,
  `drift`, `build`, and `adopt` skills.

## 1.24.1

- **Fix documentation drift in the `steer` loader skill.** The on-demand
  loader (`skills/steer/SKILL.md`, used on Cowork/desktop where the
  SessionStart hook does not fire) had two stale spots: its enumerated rule list
  omitted `22-housekeeping`, and its version-confirmation example hardcoded an
  old version string. Added `22-housekeeping` to the list (now matches all 17
  `rules/` files) and made the example placeholder-based (`vX.Y.Z`) so it can't
  drift again - the real version is still read from `plugin.json` at runtime. No
  behavior change.

## 1.24.0

- **New `/steer:drift` skill - audit the built app against its specs.** A manual,
  read-only conformance audit for the inverse of `/steer:adopt`: a spec exists and
  you want to confirm the code still matches it. The dev brings a batch of source
  tickets (pasted into the chat or pointed to a Jira export path); Phase 1
  reconciles those tickets against the `/spec` spine and flags spec gaps
  (proposed, not written); Phase 2 audits `/apps` + `/packages` against the spec
  plus the ticket behaviors, classifying each as Conforms / Drifted / Missing /
  Extra / Ambiguous with `path:line` evidence. Output is a drift report, a
  proposed Rule-5 resolution per finding (PO vs dev approval noted), and
  `spec-drift` issues for items needing a decision. **Report + propose only - it
  makes no code or spec edits and does not commit.** Discoverable via the router
  in `rules/00-router.md` and the `/steer:drift` command alias.

## 1.23.1

- **`/steer:adopt` resume migration: close the gap inside the skill, not just the
  command.** 1.23.0 fixed the command's resume *routing* but left the actual
  `git mv` reachable only via a fragile path: the migration line lived solely in
  `SKILL.md` step 2, while every salient resume gate in the skill keyed on the
  **new** `PRODUCTIONIZATION.md` - which is absent in a repo adopted under ≤1.21.0.
  The "## Resuming?" header (`If PRODUCTIONIZATION.md already exists...`) and step
  2's "if PRODUCTIONIZATION.md does not exist, this is a fresh adoption - skip
  ahead" gate both evaluated false/fresh against the old filename, so the agent
  could settle on the fresh-adoption branch and never reach the one buried line
  that migrates the old name. Now: the skill's resume header recognizes **either**
  filename; step 2 runs the `git mv` **before** the fresh-vs-resume decision and
  bases that decision on whether *neither* file existed; and the command inlines
  the literal `git mv spec/PRODUCTION-READINESS.md spec/PRODUCTIONIZATION.md` so
  migration no longer depends on the agent fully entering the skill.

## 1.23.0

- **`/steer:adopt` now actually migrates the old filename on resume.** The
  always-injected `commands/adopt.md` recognized only the new
  `PRODUCTIONIZATION.md` on resume and inlined a "read it first and resume from
  its unchecked items" shortcut. For a repo adopted under ≤1.21.0 - i.e. every
  existing adoption, since the rename landed in 1.22.0 - the file on disk is
  still `PRODUCTION-READINESS.md`, so the resume branch didn't match and the
  agent improvised: it read the old file and summarized status without ever
  loading the skill or running its step-2 reconcile, so the `git mv` migration
  (which lives only in `SKILL.md`) never fired. The command now treats **either**
  filename as a resume, and routes to the skill's step-2 reconcile **first**
  rather than inlining a competing shortcut - closing the gap for every repo
  adopted before 1.22.0.

## 1.22.0

- **One readiness concept, named for what it is.** `PRODUCTION-READINESS.md` is
  renamed to **`PRODUCTIONIZATION.md`** - it's the dev's standing list of
  hardening *work*, not a go/no-go *judgment*, and "readiness" collided with the
  build flow's handoff gate. `/steer:adopt` migrates an existing
  `PRODUCTION-READINESS.md` to the new name on its next run (resume-safe), so
  already-adopted repos pick it up without losing filled-in content.
- **Productionization is now a decision, not just a to-do list.** The gap
  analysis gains a **disposition** per area - **Keep / Refactor / Rewrite /
  Reject** - plus an **Overall recommendation**. `/steer:adopt` proposes
  dispositions (the dev ratifies at PR review); when most areas trend
  Rewrite/Reject it recommends **rebuilding from the now-extracted `/spec`**
  rather than hardening a mess, and escalates a project-level Rewrite/Reject to
  an ADR (`/steer:adr`).
- **`/steer:build` now leaves the same durable brief.** A PO-built v0 writes
  `/spec/PRODUCTIONIZATION.md` at handoff (the same artifact `/steer:adopt`
  produces) instead of letting the gaps evaporate with the PR description. On a
  PO build the dispositions trend Keep/Refactor - there's no legacy to triage,
  only stubs to finish.
- **Renamed the build flow's `Handoff readiness` checklist to `Handoff gate`**
  in `BUILD-STATUS.md`, matching the reference and ending the "two readinesses"
  ambiguity.

## 1.21.0

- **Repo housekeeping: a `housekeeping` rule + the `/steer:tidy` skill.** A PO
  building from the template tends to commit a pile of source material at the
  repo root - vendor metadata spreadsheets, SQL/DDL dumps, architecture and flow
  decks, system inventories, PII/CMDB docs - and nothing in the standards gave
  those a home or told Claude to keep the root clean. The layout rule defined
  where *code* and *design exports* live, but the canonical `/spec` tree had no
  slot for the research inputs the spec is built from. Added:
  - New always-on `rules/22-housekeeping.md`: the root holds scaffolding + config
    only; loose source/research materials belong in `/spec/reference/` (diagrams
    in `/spec/design/`). When Claude notices root clutter it **proposes** moving
    it - never silently moves, never auto-deletes, flags junk and duplicates for
    confirmation first.
  - `/spec/reference` added to the layout rule as the home for source material.
  - New `tidy` skill + `/steer:tidy` command and bundled
    `templates/reference/HOUSEKEEPING.md`: a sweep that lists root strays,
    classifies them against a destination taxonomy, and presents a plan table
    with a `move` / `rename + move` / `delete` action column for approval, then
    `git mv`s on a yes (so history follows). It **renames** cryptic or
    inconsistent filenames to clear ones as it moves them - a bad name is a
    reason to rename, not to bury or delete. A confusing or duplicate-looking
    name (`Copy of ...`, `(002)`, case-variant pairs) is **not** treated as junk:
    those may be the important file, so the sweep **asks the PO/dev what the file
    is for and which version is current** before deciding, then moves + renames
    or (only on confirmation) deletes. Only true OS junk (`desktop.ini`,
    `.DS_Store`, `Thumbs.db`) is ever a deletion candidate, and even that waits
    for a yes - and when junk is deleted, its pattern is added to `.gitignore`
    (broad, tree-wide, only if absent) so it can't be re-committed and
    re-introduced later.

## 1.20.0

- **`practices` rule rephrased principle-first so it applies beyond the default
  stack.** The always-on patterns read as Next.js/Drizzle/Zod-only, which made
  them feel inapplicable on other stacks. Each bullet now leads with the general
  principle (parameterized query layer, validate input at the boundary,
  server-first, domain logic in shared modules) and names the default-stack
  instance in parens - keeping the opinion actionable on the default stack while
  stating the rule any stack must satisfy. No change to what is required; only
  how it is framed.

## 1.19.0

- **`/steer:adopt` stops waving raw SQL and missing schemas through as "clean."**
  A run was observed declaring a repo's data layer "verified clean" because its
  raw SQL was *parameterized* - and never flagging that the DB schema wasn't
  defined anywhere. Both are violations of the `practices` rule (data access
  through Drizzle/SQLAlchemy only; schema defined in code and migration-tracked).
  The misfire traced to ambiguous guidance: the anti-pattern list read "raw /
  string-interpolated SQL" (taken to mean only the *non*-parameterized case), and
  nothing prompted a data-layer check at all. Fixes:
  - The adopt skill's step-8 anti-pattern list now spells out that **raw SQL is
    a violation parameterized or not** (parameterization clears injection, not the
    ORM bypass), and that **a missing/untracked schema is a flagged gap, not an
    absence of findings** - with an explicit "don't mark data-layer practices
    clean without confirming ORM access *and* a migration-tracked schema."
  - Step 7's gap-analysis prompts and the `PRODUCTION-READINESS.md` template gain
    a dedicated **Data layer (ORM, schema, migrations)** dimension.
  - `CONVENTIONS.md` anti-patterns reframed: raw SQL is the anti-pattern
    regardless of injection safety, and "no schema defined at all" is called out
    alongside ad-hoc schema edits.

## 1.18.0

- **Cowork fallback: load the standards on demand where hooks don't fire.** Some
  POs work in Claude Cowork (the desktop app) instead of Claude Code. Plugins are
  cross-compatible and the skills/commands/templates work there unchanged, but
  Cowork runs the agent in a sandbox VM that currently ignores plugin hooks
  ([anthropics/claude-code#40495]) - so the `SessionStart` auto-injection of the
  always-on rules and the `PreToolUse` version-pin guard silently no-op, leaving
  a Cowork session with none of the org standards in context. New **`/steer`**
  skill loads the same `rules/*.md` ruleset on demand; run it once at the start of
  a Cowork session. The router (`00-router.md`) and README now point to it, and
  the README documents the Cowork limitation. When #40495 ships, auto-injection
  works in Cowork with no plugin change and the skill becomes a harmless repeat.

[anthropics/claude-code#40495]: https://github.com/anthropics/claude-code/issues/40495

## 1.17.0

- **Host port bindings must be overridable, so concurrent products don't
  collide.** POs and devs routinely run several products at once; any repo
  that hardcoded `"5432:5432"` in `compose.yaml` made the second `docker compose
  up` fail with `port is already allocated`. The stack rule (`10-stack.md`) and
  the Local services reference (`CONVENTIONS.md`) now require every published
  host port to bind through an env var defaulting to the canonical port -
  `"${POSTGRES_PORT:-5432}:5432"` - with the override variable listed in
  `.env.example`. A dev hitting a collision sets `POSTGRES_PORT=5433` in their
  git-ignored `.env` and mirrors it in `DATABASE_URL`; nothing else changes. The
  guidance notes that container/network/volume *names* need no such treatment -
  Compose namespaces those per project directory. The `repository-template`
  `compose.yaml` already follows the pattern for Postgres; a paired template
  change adds the `.env.example` documenting `POSTGRES_PORT` and `DATABASE_URL`.

## 1.16.0

- **Plugin freshness check at session start.** The always-on standards only help
  if the consumer is running a current copy, but nothing nudged anyone to
  `/plugin update`, so a repo could drift versions behind unnoticed. New
  SessionStart hook `hooks/check-plugin-updates.sh` compares the installed
  marketplace clone's `HEAD` against the remote default-branch tip and, when they
  differ, injects a notice naming the installed version and the two required
  steps: `/plugin update steer@<marketplace>` to pull the new version,
  **then** `/clear` (or a fresh session) to reload - because the update only
  writes files to disk and the current session keeps running the already-injected
  (stale) rules until SessionStart re-fires.
  - Works against the **private** marketplace repo: it uses the clone's existing
    git auth via `git ls-remote` (a raw https fetch would 404), not an
    unauthenticated download.
  - Fail-soft and silent by construction - unknown install layout, no clone,
    offline, or any git error exits 0 with no output, and an up-to-date repo emits
    nothing. The network call is bounded (`ssh -o ConnectTimeout=4 -o BatchMode=yes`,
    `GIT_TERMINAL_PROMPT=0`) so it can never hang or prompt at session start.
  - Self-clearing: the notice disappears once `/plugin update` lands, the same
    self-healing shape as the template-drift hook.

## 1.15.0

- **Design exports are a spec to realize, not code to ship.** The design-sources
  standard previously told the model to *read* an export and treat it as
  authoritative for visual behavior/flow, but was silent on the delivery question:
  may you serve the prototype's runtime (UMD React + in-browser Babel + hand-rolled
  CSS) as the actual front-end? That silence let an ADR treat "serve the prototype
  as-is" as a peer to "rebuild in the stack." It is not - the delivery tech is
  disposable scaffolding; the durable artifact is the design itself.
  - `rules/90-design-sources.md` (always-on) now states the export is a **spec to
    realize in the standard stack, not code to ship**, and that serving the
    prototype runtime as a maintained surface is an **ADR-gated, kill-dated
    exception**, never the default.
  - `templates/reference/DESIGN-SOURCES.md` gains a **"Realizing the design vs.
    serving the prototype"** section with the decision rule (default: rebuild in
    Next.js + TS + Tailwind, no ADR needed; deviation: keep the prototype runtime
    only for genuine throwaways, ADR with a lifespan + named port trigger; never:
    untracked "temporary" hosting that becomes permanent). Notes that the
    rewrite-is-too-expensive objection has expired now that the port is a
    mechanical agent task with the prototype as the pixel-diff oracle.
  - The `design-sources` skill summary gains a matching key-point bullet.

## 1.14.0

- **Template reconciliation is now enforced by a hook, not skill prose.** 1.12.0
  shipped the reconcile logic and 1.13.0 added a forcing-command + resume gate, but
  both lived in `SKILL.md` - advisory context the model reliably skipped when a spec
  file looked complete (it resumed "from the checklist" and never diffed). The fix
  moves detection out of the model's discretion: a new **SessionStart hook**
  (`hooks/check-template-drift.sh`) runs the heading diff deterministically at the
  start of every session and, when an instantiated file is behind the current
  bundled template, injects a high-salience notice naming the exact missing sections
  (e.g. `## Outdated dependencies & bad practices`). Same `additionalContext` path as
  the always-on rules, so it's unavoidable - and it stays **silent when there is no
  drift**, clearing itself once the files are reconciled.
  - Covers all instantiated files: `PRODUCTION-READINESS.md`, `BUILD-STATUS.md`, and
    every feature `intent.md` / `contract.md` under `spec/features/*/`.
  - POSIX sh, no jq, no process substitution (per repo conventions); headings are the
    drift signal (checklist-item diffing over-reports and would inject false
    positives). The skills' in-prose reconcile steps (1.13.0) remain as the
    how-to-splice guidance the notice points the model toward.

## 1.13.0

- **Self-healing reconciliation now actually fires on resume.** 1.12.0 shipped the
  reconcile logic but buried it mid-list, so the model resumed "from the checklist"
  and silently skipped it - a repo adopted under an older version still missed newly
  added sections (e.g. the `## Outdated dependencies & bad practices` gate). The fix
  replaces "remember to diff" with a **forcing function**: each template-copying skill
  now runs a concrete `comm -13` diff (bundled template vs. existing file, normalizing
  `[x]`->`[ ]`) as its **first action on resume**, and acts on the printed candidate
  list. The diff over-reports (filled-in placeholders, reworded items) by design - it
  is a candidate list that guarantees the comparison happens; splicing still applies
  the additive rules with judgment (never re-add a placeholder the dev filled).
  - **Shared convention** (`templates/reference/spec-framework.md` -> *Template
    reconciliation*) now prescribes the forcing-command pattern and the "reconcile
    first, before status/next-steps" ordering rule.
  - **`/steer:adopt`** - new **Resume gate** before `## Steps`; step 2 embeds the diff
    command with imperative "run first" language; the competing "continue from
    unchecked items" framing in step 7 and the guardrail now defer to reconcile-first.
  - **`/steer:build`** and **`/steer:spec-scaffold`** - their resume/reconcile branches
    now carry the concrete diff command too.

## 1.12.0

- **Template self-healing, standardized plugin-wide.** Skills that copy a bundled
  template into the product repo now reconcile it against the current template on
  re-run instead of silently missing sections added by a later `/plugin update`.
  The convention is defined once in the shared reference
  (`templates/reference/spec-framework.md` -> *Template reconciliation*) and
  applied by every instantiating skill: on a re-run they **splice in** the `##`
  sections, checklist items, and table rows the older template lacked - matched on
  stable anchors, left unchecked/empty, with every filled-in value preserved
  (purely additive; never overwrite, reorder, or delete).
  - **`/steer:adopt`** - new step 2 reconciles `/spec/PRODUCTION-READINESS.md`
    (so e.g. the 1.11.0 dependency-freshness section is picked up by repos adopted
    under 1.10.0). Steps 2-10 renumbered to 3-11; new "Resume is additive, never
    destructive" guardrail.
  - **`/steer:build`** - reconciles `/spec/BUILD-STATUS.md` on resume.
  - **`/steer:spec-scaffold`** - reconciles an existing feature's `intent.md` /
    `contract.md` instead of clobbering it (also fixes a latent overwrite-on-rerun
    risk).
  - **Exempt:** reference prose (read in place, always current via `/plugin
    update`) and **ADRs** (immutable point-in-time records - supersede, never
    retrofit a newer template into an accepted ADR).

## 1.11.0

- **`/steer:adopt` now flags outdated deps and bad practices.** Vibe-coded apps
  pin to whatever versions the generating model knew at *its* training cutoff -
  usually a major or two behind. New step 7 has the skill query the registry
  **live** (`npm view`, `uv pip index versions`, current Node LTS) - not from
  memory, which has the same cutoff problem - and record every major-behind /
  superseded dependency plus as-built anti-patterns (raw SQL, swallowed errors,
  `any`/`@ts-ignore`, unvalidated boundaries, `process.env` reads). New
  **Outdated dependencies & bad practices** section + `Dependency freshness`
  gap-analysis row in the `production-readiness.md` template; the dev owns the
  upgrade on a clean branch with tests green (propose, don't force).

## 1.10.0

- **New: adopt an existing non-template repo - `/steer:adopt`.** Until now the
  plugin assumed every repo was forked from `repository-template` (`/steer:init`
  only resolves placeholders in an already-scaffolded fork). The new skill
  covers the "vibe-coded" case - working code, but no `/spec`, no `mise.toml`,
  no plugin install - by reversing the Greenfield flow: survey the code,
  reverse-engineer `vision.md`/`users.md`/`glossary.md` (ask, don't invent),
  extract `intent.md` + `contract.md` per feature via `/steer:spec-scaffold`,
  capture as-built choices as ADRs via `/steer:adr`, then fetch
  `element22llc/repository-template` and sync in the scaffolding it lacks (mise
  tasks, `compose.yaml`, CI, `/configs`, `.env.example`, plugin install) -
  adapting to the existing stack, reconciling rather than replacing, and never
  clobbering working code. Ends in a `feat/adopt` branch and a PR for dev
  review. (`skills/adopt`, `commands/adopt.md`)
- **New `/spec/PRODUCTION-READINESS.md` (bundled template).** The findings
  output of `/steer:adopt`: a gap analysis vs the standards (tests, lockfiles &
  pins, secrets, high-risk areas, CI, Zod/error model, layout) with a
  stop-and-rotate callout for any committed secret. Doubles as the resumable
  adoption checklist - a fresh session reads it first and continues from the
  unchecked items. (`templates/spec/production-readiness.md`)
- Router and spec-workflow rules point whole-repo adoption at `/steer:adopt`,
  distinct from a per-feature Brownfield change. (`rules/00-router.md`,
  `rules/30-spec-workflow.md`)

## 1.9.0

- **PO demo-validation gate before handoff.** `/steer:build` no longer proposes
  the handoff PR on its own judgment that the app is done - the Definition of
  Done is a precondition, never the trigger. New step 9: after the PO has
  actually used the running app and demo feedback is incorporated, the gate
  opens only on the PO's explicit "this does what I wanted" (asked plainly, or
  volunteered). Step 8 is now an explicit iterate-loop that may span many
  sessions. (`skills/build`, `commands/build.md`)
- **Build-flow state persists across sessions.** New `/spec/BUILD-STATUS.md`
  (bundled template), created at interview time and updated at every step
  transition: current step, per-feature progress, handoff-readiness checklist.
  A fresh session reads it and resumes from the recorded step instead of
  restarting the flow; the skill description now triggers on resuming too.
  (`templates/spec/build-status.md`, `skills/build`,
  `templates/reference/spec-framework.md`)
- **Per-feature demo validation is traceable.** `feature-intent.md` gains a
  `validated` status (between `implemented` and `live`) and a
  **PO validated the working demo** acceptance checkbox, checked only on the
  PO's explicit confirmation. (`templates/spec/feature-intent.md`)
- Command alias cleanup: `commands/build.md` guardrail wording aligned
  with the 1.8.0 pre-production relaxation (was still "high-risk areas
  stubbed and flagged").

## 1.8.0

- **Pre-production relaxation of the high-risk gates.** The gates exist to
  protect real systems and real data; while a product is **pre-production**
  (nothing deployed, no real users or data) high-risk areas may be built for
  real locally without prior dev scoping - document choices as you go
  (`contract.md`, ADRs, `/spec/SPEC-QUESTIONS.md`) and the dev PR review
  hardens them at productionization. Pre-production is a property of the
  *product, not the laptop* - local work in a deployed product gets no
  relaxation. Never relaxed: real secrets/credentials, `/infra`, deploys,
  real third-party calls. (`rules/60-high-risk.md`)
- **PO mode unblocked for exploration.** PO guardrails narrowed to the truly
  irreversible (deploy, `/infra`, real secrets/third-party accounts); a
  pre-production PO build may implement the data model, soft-delete with
  restore, and library-backed local sign-in for real. New principle: the PO
  owns data **semantics** (what exists, what "delete" means to a user); the
  dev confirms the **mechanics** (schema, cascades, retention) at review.
  (`rules/05-roles.md`, `skills/build`)
- **Intent template captures data semantics.** New PO-facing **Key concepts &
  data** and **Lifecycle expectations** sections in `feature-intent.md` give
  data-model and deletion intent a structured home; `contract.md`'s Data model
  now derives from them and is marked `proposed - dev confirms at review`
  when drafted pre-production. `/steer:build` now interviews for deletion
  semantics explicitly (recoverable? how long? related items?).

## 1.7.0

- **Token slim: the always-on ruleset shrinks ~27%** (~20.4 KB -> ~14.9 KB
  injected per session - roughly 1.4k tokens saved in *every* session of
  *every* product repo), following Anthropic's guidance that long always-on
  context both costs tokens and degrades rule adherence. No standard was
  dropped - prose moved behind the existing on-demand skills (progressive
  disclosure), keeping rules imperative and pointer-style per this repo's own
  `rules/` policy:
  - `10-stack.md` rewritten as lean bullets; backend-placement rationale and
    the local-services prose (compose-from-template, same-engine rule) moved to
    `CONVENTIONS.md` (new **Backend placement** and **Local services**
    sections). The `.env` bootstrap detail now lives only in the Secrets rule
    (it was duplicated across `10-stack.md` and `70-secrets.md`).
  - `85-practices.md` condensed to the standards-specific baseline (Drizzle-only,
    Zod boundaries, server-first, `packages/` for domain logic, nothing
    silenced, lockfile discipline); the full patterns/anti-patterns prose moved
    to `CONVENTIONS.md` (new **Baseline patterns & anti-patterns** section).
  - `30-spec-workflow.md` keeps the triggers; the 4-step Greenfield walkthrough
    moved to the spec-framework reference (new **Greenfield flow** section),
    which `/steer:build` now cites directly.
  - `15-commands.md` command block compacted; `00-router.md`, `20-layout.md`,
    `60-high-risk.md`, `70-secrets.md`, and `90-design-sources.md` tightened
    (duplication with Stack/Spec-workflow removed, pointer phrasing).
- **Skill descriptions trimmed ~35%.** All six SKILL.md frontmatter descriptions
  (loaded every session) cut to one-line what-it-does + when-to-use; the
  `/steer:conventions` summary now lists the new reference sections.

## 1.6.0

- **New: PO path - `/steer:build` skill + command.** Non-technical product
  owners can now go idea -> auto-drafted spec -> intent validation -> working
  local app entirely in Claude Code. The skill is a thin driver over the
  existing Greenfield flow: PO-adapted first-run setup (Claude installs and
  runs mise/Docker/pnpm itself, asks the PO only product name + one-liner,
  keeps the default stack), interview -> `vision.md`/`users.md`/`glossary.md`,
  intents via `/steer:spec-scaffold`, an explicit PO-acceptance gate before
  broad implementation, feature-by-feature build with `contract.md` + tests,
  local demo via `mise run dev:setup` + `pnpm dev`, and handoff as a PR whose
  description is the dev's productionization brief (PO-built v0, approved
  intents, stubbed high-risk items, open questions).
- **New always-on rule `05-roles.md` (PO vs dev).** Defines the two audiences
  and PO-mode behavior: plain language, spec-first, Claude drives the
  toolchain; guardrails - never deploy, never touch `/infra`, high-risk areas
  (auth, secrets, migrations, billing, deletion) stubbed minimally and flagged
  for a dev. Standards are never softened for a non-technical user, and the
  gate is unchanged: a PO-built app merges to `main` as v0 only after a dev
  approves the PR.
- **Spec framework broadened to both audiences.** Rule 1 and the lifecycle
  table now say specs are written with Claude's help by a dev *or* a PO via
  `/steer:build` (PO approves intent, dev approves the PR). Fixed structure-
  diagram drift: removed `/spec/README.md` and `/spec/_templates/`, which the
  template repo doesn't ship (templates are bundled in this plugin).
- README: dropped the hand-maintained Versions table (already stale at 1.0.0)
  in favor of `plugin.json` + this changelog.
- Pairs with `repository-template`: PO quickstart in the README, `/steer:build`
  in the `CLAUDE.md` fork note, broadened `spec/vision.md` header, and two
  fresh-fork CI fixes - (1) `pnpm install --frozen-lockfile` failed every
  fresh fork's first PR (`ERR_PNPM_NO_LOCKFILE`, the template deliberately
  ships no `pnpm-lock.yaml`); the install step now freezes only once a
  lockfile exists; (2) mise-action v4 auto-runs `mise install --locked` when
  a `mise.lock` exists, so the comment-only placeholder locks failed every
  tool with "not in the lockfile"; CI now drops placeholder locks (no
  `[[tools]]` entries) from the runner workspace before setup and installs
  the exact pins once `/steer:init` commits populated locks. Both fixes are
  self-correcting at lock adoption.

## 1.5.0

- **New: enforced version-pin verification.** The "default to current stable /
  don't trust training-data memory" rule was advisory only, and the failure
  mode is being *confidently* stale (e.g. a fresh app scaffolded with
  `postgres:16` when current stable is 18), so the "if unsure, ask" escape
  hatch never fired. A new `PreToolUse` hook
  (`hooks/check-version-pins.sh`) now denies Write/Edit/Bash calls that pin a
  stale major for common images (`postgres:`, `node:`, `python:`, `redis:`,
  `valkey:`, `nginx:`, `mysql:`, `mariadb:`, `mongo:`), with current stable
  resolved live from the endoflife.date API - the hook hardcodes no versions.
  Fails open offline; Markdown exempt; deliberate older pins pass with an ADR
  plus a same-line `# pin-ok: <reason>` marker. Documented in
  `CONVENTIONS.md` (Versioning policy -> Enforcement).
- **Versioning policy reworded:** verification of current stable is now
  unconditional before writing any pin, instead of "if unsure, say so" -
  models are not unsure, they are confidently stale.
- New stack rule: **don't author `compose.yaml` from scratch** - start from
  the `repository-template` one and adapt, so generated services can't
  reintroduce stale image majors.
- **Fix: hooks no longer depend on the executable bit.** `hooks.json` now
  invokes both hook scripts via an explicit `sh` prefix; marketplace install
  does not chmod, so a missing `+x` could previously leave a session with no
  org standards injected at all.

## 1.4.0

- **Fix: toolchain pinning silently produced no lock.** mise only writes
  `mise.lock` when the file already exists, so the documented
  "`mise install` generates the lock" flow pinned nothing on a fresh fork.
  `CONVENTIONS.md` and `/steer:init` step 4 now document the caveat, require
  restoring a missing lock (`touch mise.lock` / `mise lock`) before installing,
  and require verifying the lock contains real `[[tools.*]]` entries before
  committing. Pairs with `repository-template`, which now ships committed
  placeholder `mise.lock` files (root and `infra/`).
- New org standard: **lockfile discipline** (always-on rule in the practices
  baseline + a `CONVENTIONS.md` section). `mise.lock`, `pnpm-lock.yaml`,
  `uv.lock`, `.terraform.lock.hcl` are committed and updated in the same change
  that touches their config/deps; never deleted or git-ignored to dodge an
  error; lockfile-only diffs get real review.
- New org standard: **mise backends must be cross-platform** (macOS + Linux).
  The registry default backend is not always usable everywhere - e.g. plain
  `pnpm` -> `aqua:pnpm/pnpm` has no valid macOS asset, so repos pin `"npm:pnpm"`
  explicitly. Verify `mise install` works on both platforms when adding a tool.
- `/steer:init` step 5 now covers workspace lockfile adoption: the template ships
  no `pnpm-lock.yaml` on purpose (the starter's would go stale); generate and
  commit it (or `uv.lock`) once the real workspace exists.

## 1.3.0

- New org standard: **standard mise tasks**. Every repo exposes
  `mise run dev:setup` - the idempotent one-command local environment (Compose
  services up -> `db:migrate` -> `db:seed`) - plus `docker:up/down` and
  `db:migrate`/`db:seed`. Environment-orchestration tasks live in `mise.toml`
  (polyglot, owns tooling outside the workspace), not `package.json`, whose
  scripts stay app-level.
- Stack rule's Local-services bullet now names `mise run dev:setup` as the
  standard entry point and requires keeping it green as the stack evolves; the
  always-on commands cheat-sheet includes it in first-time setup.
- `CONVENTIONS.md` gains a "Standard mise tasks" section (the task vocabulary,
  the idempotency contract, and the mise-vs-package.json rationale), surfaced
  in the `/steer:conventions` skill summary.
- `/steer:init` gains step 6: adapt the template's baseline tasks to the product
  being built - real services in `compose.yaml`, real migrate/seed scripts,
  `uv run` instead of pnpm for Python products, or delete the docker/db tasks
  when there are no backing services.
- Pairs with `repository-template`, which now ships the baseline `[tasks]`
  block in `mise.toml` and a Postgres `compose.yaml` (host port overridable via
  `POSTGRES_PORT` so parallel products don't collide on 5432).

## 1.2.0

- New always-on rule **Commit autonomy** (`rules/45-commit-autonomy.md`): on a
  `feat/*`/`fix/*` branch, commit coherent units of work without asking the dev
  for permission - the PR review is the gate, not each commit. Never commit to
  `main` directly. When the work is judged complete (Definition of Done holds),
  proactively propose opening the PR and wait for the dev's confirmation before
  pushing/creating it.
- End-of-session checklist gains a matching item: all finished work committed,
  PR proposed if the change is complete.

## 1.1.0

- Local-dev `.env` bootstrap: the Stack and Secrets rules now require that when
  setting up or running an app locally, `.env` is created and populated with
  the base variables the app needs to boot - e.g. `DATABASE_URL` pointing at
  the local Compose PostgreSQL and freshly generated local-only secrets (auth
  secret, API tokens) - instead of leaving the dev to hand-assemble it from the
  README. Deployed/production secret values must never be copied into it.

## 1.0.0

- Initial release. Fresh start: replaces the earlier experimental 7-plugin
  three-zone marketplace (removed - preserved in git history) with a single
  `steer` plugin mirroring the `repository-template` org standards.
- Always-on ruleset (`rules/*.md`) injected via a `SessionStart` hook: stack,
  layout, spec workflow, testing, Definition of Done, high-risk areas, secrets,
  change-size model, baseline patterns/anti-patterns, design-sources, and the
  end-of-session checklist.
- Skills: `init`, `spec-scaffold`, `adr`, `conventions`,
  `design-sources`. Command: `/steer:init`.
- Bundled spec templates (`feature-intent`, `feature-contract`, `adr`) and full
  reference prose (`CONVENTIONS.md`, `DESIGN-SOURCES.md`, `spec-framework.md`).
