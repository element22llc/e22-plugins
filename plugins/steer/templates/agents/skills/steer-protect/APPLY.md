# `/steer-setup protect apply` - the write path

Read this file when the dev has confirmed an `apply`, and not before. The
guardrails, the authorization boundary, the preconditions, `Resolve desired
state`, and `Verify` stay in `SKILL.md` and still bind every step here - this
file is only the write procedure and its failure paths.

## Steps - only after explicit confirmation

When rules are drifted, absent or `legacy`:

0. **Profile selection** (`apply --solo` / `apply --team` only). Set `profile:` in
   the repo's **own** `policy/branch-protection.yml` to the requested value - the
   scaffold seeds that copy, so edit the existing line; if the repo has no copy,
   create it from `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/policy/branch-protection.yml` first
   (verbatim, then set the line), because the plugin default is read-only and
   consumer-first resolution needs the choice to live in the repo. Then
   re-resolve the desired state with the profile overlaid (`SKILL.md` ->
   "Resolve desired state") before continuing. Never write `solo` when the
   collaborator count is known to be > 1 - say so and keep `team`.
1. Show the **exact** request you will run for each `steer:` ruleset with a
   field verify left `absent`, `drifted` or `legacy` - a field another ruleset
   already meets needs no write: create it with `gh api -X
   POST "repos/${OWNER}/${REPO}/rulesets"`, or update the existing one with
   `gh api -X PUT "repos/${OWNER}/${REPO}/rulesets/<id>"` and the whole body.
   Build the body as `RULESETS.md` sets out. Pipe the JSON from `echo` into
   `--input -` rather than using a heredoc: a heredoc's closing delimiter must
   sit at column 0, but these examples are indented inside a list, so a
   copy-pasted heredoc hangs at the `heredoc>` prompt. The piped form below has
   no terminator and pastes safely at any indentation (single-quote the JSON so
   the shell does not expand `$`):
   ```sh
   echo '{"name":"steer: default branch","target":"branch","enforcement":"active","bypass_actors":[],"conditions":{"ref_name":{"include":["~DEFAULT_BRANCH"],"exclude":[]}},"rules":[{"type":"deletion"},{"type":"non_fast_forward"},{"type":"pull_request","parameters":{"required_approving_review_count":1,"dismiss_stale_reviews_on_push":true,"require_last_push_approval":false,"require_code_owner_review":false,"required_review_thread_resolution":false}},{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":false,"required_status_checks":[{"context":"<resolved-ci-context>"}]}}]}' \
     | gh api -X POST "repos/${OWNER}/${REPO}/rulesets" --input -
   ```
   **Every *policy* value in that body comes from the policy file, not from this
   example** (the name, target, enforcement, condition and the `deletion` and
   `non_fast_forward` rules are protect's own) -
   `policy/branch-protection.yml` is the source of truth, and the body above shows
   its *current* values only as an illustration. Read each field from the policy for
   the branch in scope (`strict`, `contexts`, the review counts, `require_last_push_approval`,
   `enforce_admins`, `required_linear_history`) exactly as you already resolve the `ci` context name
   from the workflow - with the selected **profile** overlaid (under `solo` the
   review count is `0`, on `prod` too). Emitting a value this example hardcodes while the policy says
   otherwise makes the step-4 re-verify report permanent drift on a branch you just
   "fixed". When you emit the concrete command for a dev, substitute the resolved
   `OWNER`/`REPO` and the real CI context inline - do not leave `${...}`
   placeholders or a heredoc in the command you hand them to run. Run one request
   **per ruleset in scope** (the default branch, each declared branch that
   exists, then the release pattern). A declared branch that does not exist yet
   gets no ruleset.
2. **Wait for the dev's explicit confirmation.** Do not apply without it.
3. Apply the repo-level settings as **separate** calls - once for the repo, not
   per branch - surfaced and confirmed
   the same way as the ruleset writes:
   - Dependabot security updates in one `gh api -X PATCH "repos/${OWNER}/${REPO}"`
     with the `security_and_analysis` block, plus `delete_branch_on_merge`,
     `allow_merge_commit` and `allow_auto_merge` at the top level of the same
     body;
   - secret scanning + push protection in a PATCH **of their own**, so a plan
     that rejects them cannot take the settings above down with it. On a public
     repo, propose it like the rest. On a `private` or `internal` repo, propose
     it only when the dev asks for it, and only after naming the cost: it turns
     on GitHub Secret Protection, billed per active committer, and the API shows
     no price. A rejection whose message names secret scanning or Advanced
     Security means the plan has no Secret Protection: report it, leave the
     rest applied, and name the `ci:security` gitleaks pass as the secret gate;
   - Dependabot **alerts** via `gh api -X PUT
     "repos/${OWNER}/${REPO}/vulnerability-alerts"` (no body; its own endpoint).
   - **Actions approving PRs off** - only when verify diffed it. Say what it
     closes: with it on, a writer can self-approve through a workflow on their
     own branch.
     `echo '{"can_approve_pull_request_reviews":false}' | gh api -X PUT
     "repos/${OWNER}/${REPO}/actions/permissions/workflow" --input -`.
4. After applying, re-run the verify diff and report the new state: each
   ruleset written must read back `active` and compliant. After the first apply
   on a repo, ask the dev to confirm on one Release PR that a PO **and** a dev
   approval are both required before it can merge.

   **Then convert classic protection**, one branch at a time, only where verify
   reported a `legacy` classic rule and every policy field on that branch now
   reads compliant through an active ruleset (its `steer:` one or another).
   Under `enforce_admins: true` a ruleset counts toward that only when it
   passed verify's admin-bypass assertion: one admins can bypass, or whose
   bypass read `unreadable` or `not asserted`, never replaces a classic rule
   that binds them - the branch stays `legacy`, and say why.
   Propose deleting the classic rule on a confirmation of its own:
   `gh api -X DELETE "repos/${OWNER}/${REPO}/branches/${BRANCH}/protection"`.
   Before asking, name what the classic rule enforces that no ruleset carries
   (push restrictions, required signatures, conversation resolution, a stricter
   count or check): deleting it drops them. While both layers exist GitHub
   enforces them together, so the branch is never weaker than before the
   apply, and a classic value stricter than the policy keeps binding until the
   rule is deleted. A declined delete leaves the branch `legacy` in the next
   verify.
5. **Graduating a solo-trunk repo.** Update the product `CLAUDE.md`
   `## Delivery mode` section to `PR flow` - both the prose **and** the
   machine-readable marker on its first line, flipped to
   `<!-- steer:delivery-mode=pr-flow -->` so the steer hooks resume the
   per-feature branch/PR flow (the mode is over - the server wall now enforces
   it) - and write a graduation entry under `/spec/history/`. **In a member** the
   `CLAUDE.md` marker is this repo's own and is flipped here; the graduation
   entry goes to the workspace's ledger per `/steer-reference polyrepo`. If the
   `## Delivery mode` section also carries a
   graduation waiver - `<!-- steer:graduation=waived -->` - **delete that line**
   and its waiver prose in the same edit, and let the graduation entry say the
   waiver ended here. A waiver left behind is inert in pr-flow but reads as a
   contradiction. The graduation entry also names the **profile** applied
   (`solo` or `team`) - for `solo`, that entry is the record of the choice:
   `solo` is the policy's own one-person profile, not a weaker per-repo policy,
   so no separate ADR is needed.
6. **Land the files you wrote** - the `profile:` line (step 0), the `CLAUDE.md`
   section and the history entry (step 5). The wall is up, or the mode is over,
   so they go through a PR, never to `main`: switch to a branch off the default
   branch (`chore/protect-pr-flow`), commit those files alone, push, and open the
   PR without asking (Commit autonomy). It is a Trivial change, with no issue.
   Say what waits on its merge: until then the default branch still declares the
   old mode or profile, so another clone is told to push to trunk and refused,
   and the next `verify` reads the old profile. A member's graduation entry is a
   PR of its own in the workspace repo. Nothing written, nothing to land.

**Ruleset write refused (`403` or `422`):** classic protection stays exactly as
it was - propose no delete for that branch until a write succeeds, and say it
stays `legacy`.

**`422` naming `required_reviewers`:** the plan or the repo owner does not
support it. Say so, write `steer: prod approvals` without it, and keep the
`pull_request` rule's own count as the only approval gate - and say that PRs
into `prod` must then be merged with **Create a merge commit** by hand, so
prod's history stays the release's own and each merge-back merges clean.

**Insufficient permissions (`403`/admin required):** you cannot write rulesets
without admin on the repo. Do not retry blindly - print the equivalent manual
steps (**Settings -> Rules -> Rulesets -> New branch ruleset**) mapped to each
policy field, and let the dev (or an org admin) apply them.

**Protection unavailable (plan limit):** rulesets have the same plan
availability as protected branches - public repos on GitHub Free, public and
private repos on Pro, Team and Enterprise Cloud. On a private repo whose plan
lacks them, expect the write to be refused with an upgrade message or the
ruleset not to take effect - report what the response and the re-verify show.
The two-state model still applies - the repo runs pr-flow on the honor system:
same branch + PR + never-merge flow (rule 45), just without the server wall. Recommend recording that exception as a dated
`# steer:allow-weaker` note at the top of `policy/branch-protection.yml`
(`/steer-reference conventions` -> Policy deviations) so the gap is a documented
decision `verify` and `/steer-audit` keep visible, not an oversight. Dependabot auto-merge still works there: its
job needs no protection, only `ci` passing in the same run.
