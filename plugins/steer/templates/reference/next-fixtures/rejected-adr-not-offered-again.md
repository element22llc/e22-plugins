# Fixture: a rejected decision is not offered again

Cross-workflow: a declined ADR (adr territory) vs. a ready issue (work
territory).

## Given

- ADR `0009-event-bus.md` is `Status: Proposed`, and its header carries
  `> Rejected: 2027-01-02 by @dev - one consumer, a queue table is enough`. The
  snapshot prints `0009-event-bus.md: Proposed (rejected)`.
- Issue #140 is `ready-for-dev`, unassigned and actionable.
- No committed secrets, no open blocking questions, no open PR.

## Expected highest-priority action

Start issue #140.

## Expected category

Recommended

## Expected suggested command

`/steer:work start #140`

## Must not recommend first

Ratifying ADR `0009-event-bus`: its decider already said no, so it is no open
human decision (level 3) and nothing waits on it. It is named in the state
summary with its reason, and comes back only once someone revises it and removes
the line.
