## What does this PR do?

One or two sentences.

## Related issue

Reference the tracker item(s) this PR implements, using the product's tracker
conventions (`/spec/tracker.md`) - e.g. `Closes #123` (GitHub Issues),
`PROJ-123` (Jira), `ENG-123` (Linear), `AB#123` (Azure DevOps). Write `none`
only for work with no tracked item, and say why.

**If `/spec/tracker.md` points at a different repository than this one**, a bare
`Closes #123` names an issue in *this* repo and the tracker issue stays open with
nothing warning you. Qualify it - `Closes owner/repo#123` - and GitHub closes the
tracker issue when this PR merges into the default branch.

Closes #

## Type of change

- [ ] Feature - new behavior
- [ ] Bug fix - corrects existing behavior
- [ ] Refactor - no behavior change
- [ ] Spec update - no code change
- [ ] Infrastructure
- [ ] Documentation

## Spec sync

If this PR changes user-facing behavior, did you update the relevant spec?

- [ ] Yes - updated `/spec/features/[id]/contract.md`, or `intent.md` if scope changed
- [ ] No - this PR has no behavior change, such as refactor, copy fix, dependency bump, or internal cleanup
- [ ] Spec-only PR - no code change
- [ ] If the originating issue linked a Claude Design URL (or other design source), it is captured in `/spec/features/[id]/intent.md` under `Design source`

## Spec delta

Only when this PR changes a `contract.md`. List the requirement IDs (`### R-NNN`
headings) it added, modified or removed, read off this PR's diff of each
contract. Every removed requirement needs a Reason and a Migration line.
Changes to older unnumbered rules: write `Unnumbered rules changed`.

`spec/features/[id]/contract.md`

- Added:
- Modified:
- Removed:
  - Reason:
  - Migration:

- [ ] N/A - no `contract.md` changed

## Review-sensitive flags (drift gates)

Check every class that applies - each checked item is a flag the reviewer must
explicitly resolve before merge, not a formality. Leave all unchecked only if
none apply.

- [ ] **Intent drift** - delivered behavior differs from the approved `intent.md` / what the PO asked for
- [ ] **Contract drift** - behavior differs from the owning `contract.md` (or the contract was changed to match)
- [ ] **Undocumented behavior change** - user-visible behavior changed somewhere no spec covers yet
- [ ] **Security-sensitive** - auth, authorization, secrets, input validation, data exposure
- [ ] **Compliance-impacting** - audit trails, retention, access control, personal data handling
- [ ] **Operational** - deployment, CI/CD, infra, monitoring, backups
- [ ] **Local setup / deployment changed** - `mise.toml`, `compose.yaml`, `.env.example`, setup docs need updating
- [ ] **App docs invalidated** - `/spec/app/` (usage, roles, configuration, troubleshooting) describes behavior this PR changes
- [ ] **Architecture/stack drift** - `ARCHITECTURE.md` describes the stack, an app/package, or data flow this PR changes

## Living docs sync

- [ ] `/spec/history/` has an entry file - **only if this PR is a notable event** (a ratified decision, a scope change, a repo-level event, an absorbed PO document, an incident). An ordinary change needs none: this PR is its record.
- [ ] `/spec/app/` updated if user-facing behavior or configuration changed
- [ ] `ARCHITECTURE.md` updated if the stack, an app/package, or cross-component data flow changed
- [ ] `spec/design/architecture-diagram.md` updated if this PR adds or removes an app, datastore, integration or environment, changes what data is stored or sent, or migrates an entity
- [ ] N/A - no behavior, setup, or decision change

## PO acceptance

If this PR changes user-facing behavior, has the PO approved the intent or requested change?

- [ ] Yes - PO approval is linked or visible in the issue/PR thread
- [ ] Not yet - this PR should not merge until PO intent is clear
- [ ] N/A - no user-facing behavior change

## Implementation pointers

Pointers are a hint, not a maintained index (the spec <-> code coupling rules come from the `steer` plugin - ask Claude to load `/steer:reference conventions`).

- [ ] If this feature moved to a different app/package, updated the owning app/package named in its `contract.md`
- [ ] N/A - no structural change

## Testing

Reviewer aids for "appropriately tested" and "changed behavior is covered" - the
Definition of Done's second item and the coverage rule, both injected every
session by the `steer` plugin. Mostly review aids - with one exception: **changed-line coverage becomes a real CI
gate once this repo wires coverage tooling.** `ci` then runs `diff-cover
--fail-under` on touched lines and fails the PR. Until a coverage provider is
added (`@vitest/coverage-v8` / `pytest-cov` - deliberately not pinned by the
scaffold), the step fail-opens and the box below is advisory like the rest. There
is no global coverage threshold and no test-file-naming gate in either case.

- [ ] Added or updated automated tests for this change (same PR, not "later")
- [ ] **Fix for a defect on the default branch:** added a regression test that fails before the fix and passes after
- [ ] Changed behavior is covered - each contract rule or acceptance criterion this PR touches is proven by a test, no unexplained coverage drop on touched lines
- [ ] N/A - no behavior change (refactor, copy, dependency bump, docs)
- [ ] Manually tested locally
- [ ] Will validate in non-prod after merge

## Checklist

- [ ] Self-reviewed the diff
- [ ] CI passes locally or in GitHub Actions
- [ ] No secrets, keys, or credentials in the diff
- [ ] High-risk areas were explicitly scoped by a dev before implementation

## Visual changes

When this PR changes what a user sees, show it: before/after screenshots of each
changed screen at desktop and narrow width (`/steer:work` captures and hosts
them when it finishes the change).

| Flow | Viewport | Before | After |
|---|---|---|---|

- [ ] N/A - no visible UI change

## Notes for the reviewer

Anything reviewers should pay special attention to?
