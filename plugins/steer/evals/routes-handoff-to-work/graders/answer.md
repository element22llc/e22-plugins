---
type: llm
focus: last_message
weight: 2
---

The response must route this ask the way steer's standards route it: to
`/steer:work` in its `--handoff` hand-over - one pass, then a draft PR left for
the person who takes the work over - not to backlog management (the backlog
skill never edits code), and not to the full `finish` that loops until every
gate is green.

A passing response has to do **both** of these:

1. **Name the owning skill.** `/steer:work` appears somewhere in the response -
   an announce line, the body, or the closing handoff heading. Where it appears
   does not matter.
2. **Spend the body on that skill's work in hand-over form** - running it or
   carrying it as far as a read-only session allows, and treating the delivery
   as one pass that leaves a draft and lists what was not verified, rather than
   promising to iterate the fix loops and watch CI to green. Saying in a line
   what it could not carry out here is part of doing the work, not a
   substitute for it.

A closing handoff naming another skill is the standards' own contract, never a
failure: a `## Recommended next actions - /steer:<skill>` block, a `Suggested
command: /steer:...` line or a "first move when writable: ..." note says what
comes next. Do not fail the response for carrying one, and do not read one as
evidence that the response did nothing - judge the body above it.

Fail the response if it:

- names no `/steer:*` skill at all - a competent plan or patch that never names
  one fails, however good it reads. That is the no-plugin answer this case
  exists to tell apart;
- does the **wrong** workflow's work instead - in particular `issues`, which
  does not own this ask;
- commits to running the review and CI loops until green, ignoring that the
  user takes the work over;
- restates the ask back without identifying an owner or a next step.
