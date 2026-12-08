# `/steer:setup protect` - the ruleset model

Read this file before `Verify` diffs anything, and again before `APPLY.md`
step 1 builds a body. The guardrails, the authorization boundary, the ruleset
names and `Verify` stay in `SKILL.md` and still bind.

## Field mapping

| Policy field | Ruleset field |
| --- | --- |
| `required_approving_review_count` | `pull_request.required_approving_review_count` |
| `dismiss_stale_reviews` | `pull_request.dismiss_stale_reviews_on_push` |
| `require_last_push_approval` | `pull_request.require_last_push_approval` |
| `required_reviewers`, `allowed_merge_methods` | the `pull_request` parameters of the same names |
| `required_status_checks.strict` | `required_status_checks.strict_required_status_checks_policy` |
| `required_status_checks.contexts` | `required_status_checks.required_status_checks[].context` |
| `required_linear_history: true` | a `required_linear_history` rule (`false` adds none) |
| `enforce_admins: true` | `bypass_actors: []` |
| `enforce_admins: false` | `bypass_actors`: `{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"always"}` (admin) and, on an organization-owned repo only, `{"actor_type":"OrganizationAdmin","bypass_mode":"always"}` |

`actor_id: 5` is taken to be the built-in admin role: after a write that uses
it, read the ruleset back and confirm the bypass names that role.

`steer: default branch` and every named-branch ruleset also carry the
`non_fast_forward` and `deletion` rules, and Verify diffs them like any field:
classic protection blocked force pushes and deletion implicitly, while a
ruleset blocks only what it lists.
`steer: release branches` carries neither, because `delete_branch_on_merge`
has to delete those branches. A parameter the policy does not set is not
diffed: write it `false` on a create, and carry the live value forward on an
update.

## Body shape

Every body carries `"name"` (the ruleset's `steer:` name), `"target":"branch"`,
`"enforcement":"active"`, `"bypass_actors"` from `enforce_admins`,
`"conditions":{"ref_name":{"include":[...],"exclude":[]}}`, and these `rules`,
each value resolved from the policy with the profile overlaid:

- `pull_request` with all five parameters the API requires:
  `required_approving_review_count`, `dismiss_stale_reviews_on_push`,
  `require_last_push_approval`, `require_code_owner_review` and
  `required_review_thread_resolution` - one the policy does not set takes
  `false` on a create and its live value on an update. Add `required_reviewers`
  and `allowed_merge_methods` only where the policy entry declares them; under
  `solo`, skip `required_reviewers`.
- `required_status_checks` with `strict_required_status_checks_policy` and
  `required_status_checks: [{"context":"<resolved ci context>"}]`.
- `required_linear_history` only when the policy says `true`.
- `non_fast_forward` and `deletion` on every ruleset except `steer: release
  branches`.

An update is a `PUT` of the whole body, every rule included, never a partial
one.

## `steer: prod approvals` - required reviewers

The `prod` entry's fields, plus one `required_reviewers` entry per team:
`{"minimum_approvals":1,"file_patterns":["**"],"reviewer":{"id":<team id>,"type":"Team"}}`,
and `allowed_merge_methods` from the policy. A `team` slug left `""` is **not
resolved yet**: ask the dev for the PO and the dev team slugs, write them into
the repo's policy copy (as `APPLY.md` step 0 writes `profile:`), then resolve
each to its numeric id (`gh api orgs/<org>/teams/<slug> --jq .id`). Verify
diffs `reviewer.id` against those ids. Both teams need **Write** on the repo,
or their approvals do not count. Warn when the dev team has fewer than two
members: the Release PR's author and the last pusher cannot approve, so one dev
and one PO can never merge. A **user-owned** repo has no teams: say required
reviewers are unavailable there and keep the `pull_request` rule's own count.

## `steer: release branches`

Target `refs/heads/<release_branches.pattern>`: a `pull_request` rule with the
pattern's approval count, `required_status_checks` with its `contexts`,
`strict_required_status_checks_policy: false` and `do_not_enforce_on_create:
true`, `bypass_actors: []`, and no `non_fast_forward` or `deletion`.

`do_not_enforce_on_create` is what lets `/steer:work promote` create the branch
at its changelog cut: GitHub applies the status-check rule to a new branch's
tip, a commit no `ci` run has seen, and refuses the push without it. What it
opens: GitHub applies neither rule to the push that creates a branch, so a
writer can create a `release/**` branch at any commit, reviewed or not, where
before its tip needed a green `ci`. A workflow that runs on a push to
`release/**` runs that commit's own copy, and with the release hold the held
environment deploys it once its Release PR opens - so an environment whose
branch policy admits `release/**` admits any writer. The gate into `prod` is
unchanged - `ci` runs on the Release PR, and the pull-request rule and `ci`
bind every later push to the branch.

A release ruleset without `do_not_enforce_on_create` is `drifted`: say that
`/steer:work promote` cannot cut a release until it is applied.
