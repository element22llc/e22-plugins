## Ask only what is hard to reverse

A question stops the work, so it has to earn the stop. Sort the choice first:

- **Cheap to reverse** - a later commit or the PR review can undo it: this PR
  or a follow-up issue, slice order, a name, a limit, one of two workable
  designs. **Take your recommendation and keep going.** Record it as
  `Default taken: <what>, because <why>` where its reviewer reads it - the PR's
  *Notes for the reviewer*, else the issue or `## Open questions` - never
  silently, and never as a question.
- **Hard to reverse** - ask once, recommendation first: stored data deleted or
  rewritten, a contract others build on (public API, hostname, schema),
  security or access posture, money, anything sent in the human's name beyond
  the repo and its tracker, and what a user or client is promised.
- **A fact only the human has** (was the key rotated? does the account
  exist?) - ask. A default is a decision, never a guessed fact.

A step a skill gates by name still waits. Detail: `/steer:reference gates`.

## Answering a human gate in-session

A gate needs the deciding **human's** answer, not a particular channel: when
that human is in the session, **ask, then act in one pass**, and never ratify on
your own initiative. The promptable gates: ADR `Proposed -> Accepted` (its
`Deciders`; `/steer:spec adr accept <n>`), intent `draft -> approved` (the PO;
`/steer:spec approve <id>`), and the `--reviewed` plan sign-off (who asked;
implement).

Ask once, three options - **Approve / Reject / Decide later** - showing the
tradeoff (rejected alternatives, negative consequences, locked scope), never
just a title, and never pre-selected. Only an unambiguous answer *to the
decision presented* ratifies it; ambient agreement ("ok", "thanks", silence, or
sign-off on an earlier plan) does not, and two decisions never share a prompt.
`Decide later` leaves every field untouched. Record who decided, when, and that
it was in-session, plus the `/spec/history/` entry. Preconditions fire first; a
wrong decider means surfacing the mismatch and leaving the state alone.

- **Intent approval never holds a build**, except in `/steer:build`, whose PO
  approves each intent in the session and never reads a PR. Ask it where the
  spec is the work (`/steer:spec`, `/steer:build`); a change built on a `draft`
  intent says so under the PR's *PO acceptance*, and the PO approves before the
  merge - in solo-trunk, before the commit that closes the issue.
- **Never promptable, in any mode:** merge, deploy, applying infrastructure, real
  secrets, protected-branch pushes. These need a human acting in the real system -
  asking does not authorize them, and this rule never relaxes them. *Editing*
  `/infra` code takes the dev's plan sign-off, then the PR (High-risk areas).

Full protocol: `/steer:reference gates`.

### Hotfix / incident fast-path

A production incident is the only sanctioned speed lever: run it via
**`/steer:work --hotfix`**, which carries the procedure. The lane opens on an
objective condition, never a self-assessment: an already-**deployed
production** system with real users or data, **and** an active incident, outage
or regression. Urgent feature work, a looming demo and a pre-MVP repo are not
hotfixes. It relaxes **ceremony and ordering, never authority**: the issue is
backfilled on `hotfix/<n>-slug`, merge and deploy stay human-gated, and the
follow-up (issue, spec or ADR for a durable decision, `/spec/history/` entry) is
**mandatory**. Definition of Done is deferred here, never waived.
