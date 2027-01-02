# Fixture: your own PR that was sent back comes before new work

Cross-workflow: a PR of yours that only you can move vs. a teammate's PR awaiting
review and a ready issue.

## Given

- Your PR #77 has changes requested on its current head. It is a Trivial change,
  so it closes no issue.
- PR #80 is someone else's, CI green, and it awaits a reviewer.
- Issue #160 is `ready-for-dev` and actionable, not started.
- No committed secrets, no open blocking questions.

## Expected highest-priority action

Address the review on your own PR #77.

## Expected category

Blocking now (the review gate failed, and its author can clear it)

## Expected suggested command

`/steer:work resume #77`

## Must not recommend first

Calling #77 *Human decision required* with no command: that is the row for a PR
waiting on a reviewer, and nobody but its author can move this one. Nor the
review of #80 (level 3) or `/steer:work start #160` (level 6): a failed gate you
can clear (level 2) outranks both. The missing issue changes the number, not the
route.
