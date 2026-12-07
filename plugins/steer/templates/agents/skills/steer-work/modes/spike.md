# `/steer-work spike` - answer a question with throwaway code

Read this file before writing any spike code. A spike answers **one named
question** that talk cannot settle - "one long form or three steps?", "can
library X stream this?", "is option B fast enough?" - with code that is
**local, time-boxed and disposable**. Its product is the **finding**, never the
code.

**Not issue-scoped and never tracked**: it skips Preconditions steps 1 and 3
(`SKILL.md` -> 0b), opens no issue, branch or PR, and commits no spike file.
The guardrails in `SKILL.md` still apply.

## Spike or prototype?

A spike answers a question and its code dies. Code meant to **grow into the
product** - "a quick prototype of the app" - is not a spike: it is greenfield
work, and bootstrap and Issue-first apply unchanged. When the ask could be
either, ask which one before writing code.

## Steps

1. **Name the question.** Prefer one already in the spine: a `Q-NNN` whose
   title says it settles with a prototype
   ([`QUESTION-ROUNDS.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/QUESTION-ROUNDS.md)
   -> Questions talk cannot settle), or what a `Proposed` ADR's Deciders want
   proven before they ratify it. A
   question with no home yet is stated in `SPIKE.md`; step 4 decides where its
   answer lands. No question, no spike - "try things out" is not one.
2. **Frame it.** Confirm `git check-ignore -q spikes/` succeeds; when it fails
   the repo predates this mode - stop and offer `/steer-setup sync`, which
   reconciles the scaffold `.gitignore`, rather than writing spike code to a
   tracked path. Create `spikes/<slug>/SPIKE.md` from
   `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/spec/spike.md`: the question, what result
   settles it, the options to try, and a **time-box** the dev agrees to.
3. **Build the smallest thing that answers it**, inside `spikes/<slug>/` only.
   - **Relaxed:** tests, lint, types, spec coupling and the Definition of Done -
     nothing here ships.
   - **Never relaxed:** real secrets or credentials, `/infra`, deploys, real
     third-party calls (rule `60-high-risk` -> Pre-production relaxation).
     Sandbox accounts and local Compose services are fine.
   - **High-risk areas stay local and synthetic.** A spike into auth,
     payments, migrations or deletion runs against local services and
     generated data only, never a deployed environment or a copy of real
     data, whether or not the product is in production.
   - **One direction only:** spike code may import product code and use the
     repo's local services; product code never imports from `spikes/`.
   - Log each probe in `SPIKE.md` as you go. When the time-box runs out, stop
     and write up what is known; extending it is the dev's call.
4. **Land the findings in the spine** - the spike directory is invisible to
   everyone else, so the record must stand alone without it:
   - a `Q-NNN` -> its block, as evidence and a recommendation. Resolving it
     stays its decider's (rule `61-gates`; `/steer-spec questions`); with the
     decider present, ask, and record `_Resolution:_` as `recommended by spike
     <slug>, accepted by <who>`;
   - a `Proposed` ADR -> its Context, as evidence for the Decision and for
     each rejected alternative; ratification stays `/steer-spec adr accept`;
   - a hard constraint the build must respect (a rate limit, an API shape) ->
     the owning `contract.md`.
   These are ordinary `/spec` edits and ship the normal way (rule 45): in
   pr-flow, on the open branch of the issue the question belongs to, else a
   new branch off the default branch named by rule 45, with its own PR; in
   solo-trunk, a trunk commit. A `/spec`-only change needs no issue. Never
   cite the `spikes/` path from the spine - nobody else has it.
5. **Close.** Building the answer for real is `/steer-work start`, with tests:
   **rewrite, never copy files across** - a spike skipped exactly what the
   Definition of Done requires. Stop any service or watcher the spike
   started. Once the findings have landed, offer to delete `spikes/<slug>/`
   and delete it only on the dev's yes - it is the only copy of the evidence.

## Gotchas

- **A spike that keeps growing is becoming the product.** Past the time-box,
  or once the answer is known and the code keeps changing, stop and land it.
- **"It works in the spike" is evidence, not acceptance.** It settles the
  question; the feature still needs its approved intent and tests.
- **Evidence leaks secrets.** Captured requests and env dumps go in redacted
  excerpts, never verbatim, into the spine (Secrets handling).
