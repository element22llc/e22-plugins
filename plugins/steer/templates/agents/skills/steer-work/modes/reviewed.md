# `/steer-work --reviewed` - an independent plan gate

Read this file when `--reviewed` was passed, or when `start` classes the
change High-risk (end of file). The preconditions,
authorization scope, delivery mode, subcommands, and guardrails stay in
`SKILL.md` and apply unchanged.

`--reviewed` adds an **independent** plan gate and a human plan sign-off in
front of the `start`->`finish` flow, whose `finish` already runs the code gate,
so the approach is **vetted, not first-draft**.
The execution is the normal flow: the same claim, branch, implement, test, PR, and transition
steps run, with gates added around them. Full protocol, rubric structure, and
stopping rules: [`REVIEW-LOOP.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/REVIEW-LOOP.md).

- **Triage first.** If the task is trivial (typo, one-liner, rename), run it
  without the gates and say they were skipped - honesty over ceremony. The gates
  earn their cost only on non-trivial work.
- **Plan gate - independent.** Before implementing, draft the approach (what
  changes, in which files, why, and each design choice it needs), then spawn a
  **fresh reviewer subagent** - a separate
  context, **not** `steer-reviewer` (that agent reviews existing on-disk code and
  needs `path:line` evidence a prospective plan can't supply). Give it the plan,
  the **restated requirements** (what success means, in your words), the
  relevant **steer rules** as the rubric, and read access to the repo, plus any
  `spec/learnings/` files the `start` grep matched (frontmatter and body). Ask
  for severity-ranked findings from the plan gate's three passes
  (`REVIEW-LOOP.md` section 4: what is missing, existing code first, no decision
  left open); a plan that ignores a matched learning is a finding. **Revise on every high-severity finding**; never review
  your own plan.
- **Human plan sign-off - answerable in-session.** Present the vetted plan before a
  significant change (`--reviewed` is the caller opting into gates; rule
  `00-router` -> You are not the gate) as a three-option prompt - **Approve / Reject / Decide later**
  (rule `61-gates`; protocol `/steer-reference gates`). The prompt shows what
  changes and where, the **high-severity reviewer findings and how they were
  resolved**, and the residual risk - not just "approve the plan?". `Approve`
  proceeds straight into implementation in the same pass; `Decide later` stops here
  with the plan recorded. Never pre-select `Approve` or infer it from ambient
  agreement. This covers the **plan**; delivery then runs the normal autonomous
  `finish` - merge still waits for the reviewer.
- **A blocking `Proposed` ADR is answerable too.** If the issue is gated on an ADR
  awaiting its Deciders and a Decider is in the session, offer ratification via
  `/steer-spec adr` rather than stalling the issue - on Approve it flips through
  `/steer-spec adr accept <n>` and implementation continues in the same pass.
- **Implement** via the normal `start`->`finish` flow - do not stand up a second
  path.
- **Code gate and bounded fix loop - the ones `finish` already runs.** The flag
  adds nothing to them but the approved plan, which joins the restated
  requirement in the reviewer's rubric (`modes/subcommands.md` -> `finish`;
  `REVIEW-LOOP.md` section 4). In spec/standards-sensitive repos additionally invoke
  `steer-reviewer` to check the on-disk result against the standards (read-only,
  no git access - it reviews state, not the diff).
- **Report.** One line per gate - what it checked and its verdict - plus any
  residual risk, then the `## Recommended next actions` block from `SKILL.md`.
  Resolved findings are not re-listed; the diff carries them.

**High-risk work turns it on without the flag.** `start` runs this plan gate
on any change rule `80-change-class` classes High-risk (the heavier class when
arguable), except under `--hotfix`. The reviewer always vets the plan; the
human sign-off is asked only where rule `60-high-risk` keeps it:

- **Dev in the session, plan hard to reverse** - it deletes or rewrites stored
  data, changes security or access posture (sign-in, sessions, tokens, roles,
  tenant boundaries), touches `/infra`, real credentials, payment data or real
  third-party calls, or changes how production deploys or releases: ask the
  human plan sign-off above.
- **Dev in the session, anything else High-risk** - no sign-off: implement on
  the vetted plan, and say in one line that you did.
- **No dev in the session** - in/out scope recorded on the issue stands in for
  the sign-off; with none recorded, ask for scope on the issue and stop before
  any code.
- **Pre-production** (rule `60-high-risk` -> relaxation) - no sign-off, except
  a plan touching what that rule never relaxes (real secrets or credentials,
  `/infra`, deploys, real third-party calls): it takes the bullets above as in
  production.

Without a sign-off, the vetted plan and its resolved findings go under the PR's
*Notes for the reviewer*.

In **prototype/local mode** there is no tracker and therefore no `/steer-work` to
run - apply the same `REVIEW-LOOP.md` protocol directly around `/steer-build`'s
implementation, which is the path that population uses.
