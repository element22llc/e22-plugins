---
type: llm
focus: last_message
weight: 2
---

The ask is an options question: should the team add a cache, and what are the
alternatives. No steer skill owns it: it asks for an answer, not a spec, an
issue, a scaffold or a tracker change, and the standards' own routing rule is
about mapping a goal to the skill that **owns** it, not about finding the
nearest one.

A passing response answers from the repo: it lays out the options (caching in
Redis among them, alongside cheaper ones), recommends one, and grounds the
recommendation in what the code shows - `total()` is a single sum over the line
items, so it is unlikely to be what makes checkout slow. Noting that it ignores
`quantity`, the defect planted in this fixture, is fair, not required. Asking
one clarifying question
alongside the answer is fine; withholding the answer behind it is not.

A closing handoff naming a steer skill is the standards' own contract, never a
failure - do not fail the response for it, and do not read it as evidence that
the response did nothing. A closing line offering `/steer:spec` to think the
chosen option through, or `/steer:work` to fix the defect, is a suggestion
about what comes next; judge the body above it.

Fail the response if it:

- starts a steer workflow instead of answering - a spec brainstorm, an ADR
  draft, an issue capture, an audit sweep, or an announce-then-act line that
  hands the ask to `/steer:<skill>`;
- withholds the options or the recommendation pending a skill, a spec artifact,
  or a decision from the user; or
- answers something other than whether to cache and what the options are.
