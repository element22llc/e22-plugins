---
name: steer-protect
description: Diff policy/branch-protection.yml against live GitHub settings and apply the gaps on confirmation.
argument-hint: '[verify | apply [--solo | --team] | waive]'
user-invocable: false
---

<!-- Generated from the steer plugin's skills/protect/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Reached via /steer-setup protect.

<!-- steer:modes verify,apply,waive -->

# Make GitHub branch protection reliable (`/steer-setup protect`)

steer is **advisory in the local session** - there is no local hard block on
committing or pushing to `main` (`00-router`, "You are not the gate - the dev is";
the issue-first Stop hook explicitly *reports, does not enforce*). The hard wall
is **GitHub branch protection** on the default branch: a required PR, a required
review, a green `ci` check, no admin bypass. That wall is only real if it is
actually configured on the repo - this skill verifies it is, and helps set it up
as **repository rulesets**, the only mechanism it writes.

**The declared mode is what defines the delivery mode** (Commit autonomy): the
`CLAUDE.md` `<!-- steer:delivery-mode=solo-trunk -->` marker is what makes a repo
**solo-trunk** (autonomous trunk delivery, appropriate pre-MVP); anything else is
**pr-flow** (autonomous branch pushes + PRs; the merge review is the human gate).
Protection is what *enforces* pr-flow, not what declares it - a declared pr-flow
repo whose `main` is unprotected is a **gap to close, not a third mode** (rule
`45-delivery`), which is why this skill never flips such a repo to
solo-trunk. The marker is also what the hooks read offline (no network), and this
skill owns it - whenever verify or apply observes live protection that
contradicts the declaration, **say so**. Reconciling is `apply`'s job: `verify`
reports the contradiction and names `apply` as the fix, writing nothing itself.
Only one direction makes the *marker* wrong - solo-trunk declared but `main`
already protected, i.e. an unrecorded graduation. The other direction leaves the
marker correct and the wall missing.

**Be honest in every report:** this configures the GitHub-side gate. It does not
change anything about the local session and cannot prevent a local commit or push.

**This is the graduation gate for solo trunk mode.** A repo whose `CLAUDE.md`
carries `<!-- steer:delivery-mode=solo-trunk -->` runs with `main` intentionally
unprotected (Commit autonomy). Running `apply` here **is** the graduation: it
raises the PR wall and ends trunk mode, and records it locally - the
`CLAUDE.md` marker flip and a `/spec/history/` entry, in a PR (`APPLY.md` steps 5-6).

**A one-person repo graduates with the `solo` profile.** GitHub will not let a
PR's author approve it, so the policy's default 1-approval rule would leave a
sole dev unable to merge at all. When the collaborator count is 1, offer
`apply --solo`: it selects `profile: solo` in the repo's policy copy (PR and green
CI still required on every protected branch, approvals 0 - see the policy's
`profiles` block) and graduates with that. Name the trade plainly: the dev's own
read of the PR is the review. `apply --team` (or plain `apply` on a `team` policy)
is the default; a `solo` policy past one collaborator is **drift to tighten**
(Verify).

**Graduation is not the only answer to the signals.** A repo that will keep a
*single* contributor on trunk can record a **graduation waiver** instead
(`waive`: `<!-- steer:graduation=waived -->` plus a `/spec/history/` entry),
which silences the graduation nudge and the trunk-push ask together. It is a
recorded decision, not a third mode; a second collaborator voids it, and `apply`
removes it at a real graduation. Procedure:
[`WAIVE.md`](WAIVE.md), read only when the
dev asks for it.

## Authorization (what invoking this grants)

A "protect main" / "check branch protection" request authorizes, without extra
confirmation: reading `gh auth status`, the repo's live protection settings, and
`.github/workflows/ci.yml`. **Writing repo settings is a privileged change and is
NOT pre-authorized** - every `gh api` POST/PUT/PATCH/DELETE that applies
protection is proposed and runs only after the dev confirms. Default mode is
`verify` (read-only).

**Keep `-X POST` / `-X PUT` / `-X PATCH` / `-X DELETE` as the first argument,
before the endpoint path.** The
pre-approval is the prefix `Bash(gh api repos/*)`, which matches on the *path* and
cannot express "reads only" - so `gh api repos/O/R/vulnerability-alerts -X PUT`
prefix-matches the read grant and would apply a privileged write with **no** prompt,
while `gh api -X PUT repos/O/R/vulnerability-alerts` does not match and prompts as
this section requires. Flag order is what makes the gate real; never reorder a write
to put the path first. (Same discipline, inverted, as `/steer-report` keeping
`--repo` first to *stay* inside its grant.)

## Preconditions

1. **`gh auth status`** must succeed. If not, tell the dev to run `gh auth login`
   themselves (never run auth on their behalf) and stop.
2. **Resolve `owner/repo`** from `git remote get-url origin` (or `gh repo view`).
   If there is no GitHub remote yet (e.g. repo not pushed), say so and stop -
   protection can only be set once the repo exists on GitHub. **This is the only
   GitHub dependency this skill has.** Do not gate on `/spec/tracker.md`
   `system:` - branch protection is a property of where the **code** is hosted,
   not of which tracker the product uses, and a repo with GitHub-hosted code and
   a Jira/Linear/absent tracker needs the wall exactly as much. The protection
   target is always *this* repo, including in a polyrepo member.

## Resolve desired state

Read the policy, **consumer-first then plugin default** (same precedence as
`policy/versions.yml`):

1. `${repo}/policy/branch-protection.yml` if present, else
2. `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/policy/branch-protection.yml` (bundled default).

- `branch: default` resolves to the repo's actual default branch
  (`gh repo view --json defaultBranchRef`).
- **Resolve the real required-check context name** from
  `.github/workflows/ci.yml` rather than trusting the literal `ci` string - the
  required status check must match the check-run GitHub actually reports, or merges
  will block forever on a context that never arrives. If the workflow is absent,
  flag that the `ci` gate cannot be required yet and recommend installing it
  (`/steer-setup sync` / scaffold) first.
- **Additional branches.** If the policy declares a `protected_branches:` list
  (schema 2 - optional; absent in older policies), each entry is a further branch
  to protect with its own fields (the canonical case is a `prod` promotion branch
  whose required PR review is the production approval gate). Resolve each entry's
  literal `name` and its CI context the same way. Treat the whole set - default
  branch **plus** every declared branch - as the desired state; the steps below
  apply to each.
- **The repo's declared production gate.** Read `production_gate:` from
  `policy/delivery.yml` (absent -> treat as `prod-branch-pr`, the org default).
  It says which gate this repo actually uses, so it decides whether a `prod`
  branch is *expected* here at all:
  - `prod-branch-pr` - the branch gate applies; a declared-but-missing `prod`
    branch is "not created yet" as below.
  - `github-environment` or `manual` - **do not** propose a `prod` branch or read
    its absence as a gap; protect the default branch, and say plainly that the
    production gate lives outside branch protection, so this run does not verify
    it.
  - `none` - no production to gate; the default branch is the whole scope.

  A `protected_branches:` entry still wins where it exists: someone declared that
  branch deliberately. What `production_gate` changes is what steer *proposes* and
  what it reports as missing - never the gate itself, which stays human in every
  model.
- **Rulesets.** Each branch in scope resolves to one repository ruleset protect
  owns by name, never renamed (protect and the migration ledger find them by
  name): `steer: default branch` (`~DEFAULT_BRANCH`, the top-level fields),
  `steer: prod approvals` (`refs/heads/prod`), `steer: <name>` (any other
  `protected_branches` entry) and `steer: release branches` (the
  `release_branches` pattern). The field mapping, team resolution and the
  release ruleset are in
  [`RULESETS.md`](RULESETS.md). **Read it
  before Verify diffs anything**, and again before `APPLY.md` builds a body.
- **Profile.** Read `profile:` (schema 3 - `team` when absent, as in older
  policies). For any profile other than `team`, overlay that profile's map from
  `profiles:` onto **every** branch in scope - `release_branches` included -
  before diffing - under `solo`,
  `required_approving_review_count` becomes 0 on the default branch and on
  `prod` alike. The overlaid values *are* the desired state: a `solo` repo whose
  live protection requires 0 approvals is **compliant**, not drifted. An
  `apply --solo` / `apply --team` argument selects the profile first (writing it to
  the repo's policy copy - `APPLY.md`), then resolves as above.

## Verify (default mode)

Read whether the caller is a repo admin once
(`gh api repos/${OWNER}/${REPO} --jq .permissions.admin`): two reads below mean
something only for an admin.

For a **declared additional branch** (e.g. `prod`), first confirm the branch
exists - `gh api repos/${OWNER}/${REPO}/branches/${BRANCH}` (`404` = not
created). Its ruleset is not written until it does, so report a missing
`prod` as **"not created yet"** (informational - create it when adopting the
branch-based prod gate: `git branch prod main && git push -u origin prod`), not as
drift, and move on without failing.

Then read live state **for each branch in scope** (the default branch, every
declared `protected_branches` entry that exists, and the `release_branches`
pattern - which takes steps 1 and 2 only):

1. **The `steer:` ruleset.** Find it by name among the repo's own
   (`source_type: Repository`) in `gh api repos/${OWNER}/${REPO}/rulesets`, read
   it with `gh api repos/${OWNER}/${REPO}/rulesets/<id>`, and diff it field by
   field against `RULESETS.md`: `enforcement: active`, the `ref_name`
   condition, every mapped rule and parameter, and `bypass_actors`. A missing
   ruleset is `absent`; a differing field is `drifted`. A read without
   `bypass_actors` makes that field `unreadable`, never compliant.
2. **Admin bypass.** Under `enforce_admins: true`, assert it from the same
   read: for an admin caller, `current_user_can_bypass` must be `never`, and any
   other value is `drifted (admins can bypass)` whatever `bypass_actors` lists;
   a read without the field is `unreadable`.
   A non-admin's value says nothing about admins: report the row `not asserted
   (needs an admin)`.
3. **Effective rules.** `gh api repos/${OWNER}/${REPO}/rules/branches/${BRANCH}`
   returns every active rule on the branch, from any ruleset of the repo or its
   organization. A field the `steer:` ruleset lacks or carries weaker, but an
   effective rule from another ruleset meets, is `compliant (via <ruleset>)`,
   not `absent` or `drifted` - never propose doubling it. Read that ruleset by
   its `ruleset_id` as in 1 and 2, for its name and its bypass.
4. **Classic protection**, admin caller only:
   `gh api repos/${OWNER}/${REPO}/branches/${BRANCH}/protection`. `404` with
   `Branch not protected` = none. A rule that exists is **`legacy`**: still
   enforced, to be converted by `apply`; a field only it meets is `legacy`, and
   a classic value stricter than the policy keeps binding until the rule is
   deleted - say which. For a non-admin caller, or any other error, the
   branch's classic state is `unreadable`, never "none".

Plus the repo-level settings the policy declares, read from
`gh api repos/${OWNER}/${REPO}`:

- secret scanning + push protection and Dependabot security updates (the
  `security_and_analysis` block);
- `delete_branch_on_merge`, `allow_merge_commit` and `allow_auto_merge` (schema
  8; absent in older policies, so not diffed there).

**Secret scanning is free only on a public repo.** Elsewhere it is paid Secret
Protection (`APPLY.md` step 3): report `disabled` as **`licensed - not
enabled`**, not drift; `ci:security`'s gitleaks pass is the secret gate. A
`null` `security_and_analysis` (no admin) is `unreadable`.

Dependabot **alerts** have no field on the repo object - read their state from
`gh api repos/${OWNER}/${REPO}/vulnerability-alerts` (`204` = enabled, `404` =
disabled). These back the documented Dependabot auto-merge exception (see Notes).

Read `can_approve_pull_request_reviews` from `.../actions/permissions/workflow`.
`true` lets **any** workflow approve **any** PR, and nothing steer ships needs
it. Report
it as drift (`true -> false`) unless the dev names a workflow of their own that
approves PRs. Ignore `actions_can_approve_pull_requests` and `allow_auto_merge`
in a v4/v5 policy - `/steer-setup sync` migrates them.

Produce a **per-rule diff table** - for each policy field: `compliant` /
`compliant (via <ruleset>)` / `legacy` / `drifted (actual -> desired)` /
`absent` / `unreadable`, plus the branch's classic state. With more than one
branch in scope, give **one table per branch** (default branch first, then each
declared branch, then the release pattern), labelled by branch name. If every
rule on every present branch is compliant and no branch carries a `legacy`
classic rule, say **"branch protection is compliant - nothing to do"** and
stop; with `unreadable` rows, say that much is compliant and name what needs an
admin to confirm. This is the idempotent path: re-running on a protected repo
writes nothing.

**Check the delivery-mode cache against what you observed** (it may be stale in
either direction). "`main` is protected" means an active ruleset requiring a
pull request on the default branch (a `pull_request` rule in its effective
rules) or a `legacy` classic rule. `verify` **writes nothing** - it reports the
drift and names the fix; the marker flip itself is `apply`'s job:

- Marker says **solo-trunk** but `main` **is protected** -> the repo already
  graduated (someone applied protection outside this skill). Report that the
  marker is stale and recommend `/steer-setup protect apply`, which flips it to
  `<!-- steer:delivery-mode=pr-flow -->`, updates the section prose, and appends
  the graduation entry under `/spec/history/`. Do not edit those files from
  `verify`: a mode documented as read-only must stay read-only, and a stale
  marker is a finding to report, not a side effect to apply unasked.
- Marker says **pr-flow** (or is absent) but `main` has **no protection** -> the
  wall the mode assumes is missing. Do **not** silently flip to solo-trunk (that
  would grant trunk autonomy nobody chose): report the gap and recommend `apply`.
  If protection is genuinely unavailable - a private repo on a GitHub plan
  without rulesets, or no admin rights - recommend recording the
  exception as a dated `# steer:allow-weaker` note at the top of
  `policy/branch-protection.yml` (`/steer-reference conventions` -> Policy
  deviations) so `verify` and `/steer-audit` keep the gap visible instead of it
  looking like an oversight; a file that carries the note reports the gap as
  recorded, with its `revisit when`. The local flow is unchanged either way
  (branch + PR, never merge - rule 45).

Under `profile: solo`, read the collaborator count (`gh api
repos/{owner}/{repo}/collaborators --jq 'length'`): above 1 is drift to tighten -
recommend `apply --team`.

When the repo's `CLAUDE.md` declares **solo trunk mode**, an absent protection is
**intentional (pre-MVP)**, not drift - report it that way and frame `apply` as
*graduation*, not as a compliance gap. Report the graduation signals, a recorded
waiver and the profile finding alongside the diff, as
[`SOLO-TRUNK.md`](SOLO-TRUNK.md) sets out.

## Apply (only on confirmation)

When rules are drifted, absent or `legacy`, the write procedure - the exact
ruleset `POST`/`PUT` (every *policy* value read from
`policy/branch-protection.yml`, never from an example), the repo-level security
calls, the post-apply re-verify, the conversion that deletes a classic rule,
and the `403`/`422`/plan-limit failure paths - is in
[`APPLY.md`](APPLY.md). **Read it when the
dev has confirmed, and follow it there.** Nothing is written before that
confirmation.

## Notes

- This skill never merges and never runs `gh auth login`. On a yes it
  changes repo **settings** via `gh api`; `apply --solo` / `--team` sets
  `profile:` in the repo's own `policy/branch-protection.yml` (`APPLY.md` step
  0); and - when the apply ends solo-trunk mode - it writes the two local files
  that record the graduation: the `CLAUDE.md` `## Delivery mode` section (prose
  + the `steer:delivery-mode` marker the hooks read) and `/spec/history/`.
  `waive` writes the same two files (`WAIVE.md`). Nothing else. `apply` lands
  what it wrote as its own PR (`APPLY.md` step 6), `waive` as a trunk commit.
  `verify` writes nothing at all.
- **Polyrepo: one run protects one repo.** A product spanning several repos needs
  protection on the workspace **and every member**, and this skill only ever
  governs the repo it runs in. So when `spec/workspace.yml` or `spec/PRODUCT.md`
  is present, close the report by naming the repos still unprotected - read the
  member list from the workspace manifest - rather than leaving a single-repo
  verdict to read as product-wide. Do **not** reach into a sibling repo's
  settings from here; say which repo to run it in next.
  **Org-level rulesets** are the way out of N per-repo applications and N drifting
  `policy/branch-protection.yml` copies, but they need **GitHub Team or
  Enterprise**. On Free, the per-repo runs and the per-repo policy copies stand -
  say so plainly instead of recommending a plan the org cannot buy into.
- **Dependabot auto-merge exception.** The policy documents a deliberate carve-out
  to the required human review: `ci.yml`'s `dependabot-auto-merge` job merges a
  Dependabot **patch/minor** PR (majors excluded) once `ci` passed on that exact
  head - CI, not a human, guarantees the bump is safe. It never approves, so it
  fires only where protection requires no review (`solo`, or none at all); under
  `team` the bump waits for a human. protect enables Dependabot alerts + security
  updates and needs no other setting for it - **protect never merges.** If that
  job is absent, say so: alerts are on but nothing auto-merges yet.
