# Human gates - answering one in-session

Full-detail companion to rule `61-gates`. It covers what a human authority
gate *is*, which gates are answerable by a prompt in the session, the exact shape
of that prompt, how ratification is recorded, the gates that no prompt can
ever satisfy, and - section 7 - which questions are worth asking at all.

---

## 1. What a gate is - and what the prompt does not change

A **human authority gate** is a point where progress depends on a decision that
is not the agent's to make: a product decision, an architectural commitment, a
risk acceptance, a release. The agent routes it; it never guesses it
(`NEXT-ACTIONS.md` -> *Human decision required*).

The gate's requirement is that **the deciding human decides**. It has never been
a requirement about *channel* - a decision typed into a status field and the same
decision stated in the session carry identical authority when they come from the
same person. What the in-session prompt removes is a **round trip**, not the
decision: the named human still decides, and the record gains **who / when /
channel** beside the flipped field. `Decide later` leaves the artifact
`Proposed` / `draft`, untouched.

**Self-ratification is legitimate.** In a solo repo the author, decider, and
reviewer are the same person; requiring them to leave the session to ratify their
own decision buys no independent judgement - it only loses context and time. What
must not happen is self-ratification that leaves **no trace of having been a
decision** (section 4).

---

## 2. The three promptable gates

| Gate | Transition | Decides | Skill that writes it |
|---|---|---|---|
| **ADR ratification** | `Proposed -> Accepted` | the ADR's `Deciders` | `/steer:spec adr accept <n>` |
| **Intent approval** | `draft -> approved` | the PO | `/steer:spec approve <id>` |
| **Plan sign-off** | vetted plan -> implementation | whoever asked for the work; the dev on High-risk work whose plan is hard to reverse (rule `60-high-risk`) | `/steer:work --reviewed`, or `start` on that High-risk work |

**Intent approval gates the merge, not the build.** A feature is built on a
`draft` intent; the change says so under its PR's *PO acceptance* (`Not yet`),
and the PO approves before the merge. So the prompt is offered where the spec
is the work - at the end of `/steer:spec`, or inside `/steer:build` - and never
as a stop in front of `/steer:work`. **`/steer:build` is the one exception**: it
holds broad implementation until the intents are approved, because its PO
validates each one in the session and never reads a PR.

Each keeps its existing owner and preconditions. The prompt is an **additional
channel** for the answer, not a new transition and not a second writer:

- `/steer:spec approve` remains the **single writer** of `draft -> approved`. A
  prompt answered `Approve` delegates there; it never inlines the field edits.
- `/steer:spec adr accept` is the only writer of `Proposed -> Accepted`, and refuses on
  `Superseded` / `Deprecated`.
- Every precondition still fires **before** the prompt is offered. Notably the
  intent **blocking-question gate** (`impact: blocking` +
  `required_before: intent-approval` + unresolved): if it fails, the prompt is
  not shown at all - route to `/steer:spec questions` instead. Never present a gate a
  human cannot legitimately pass.

---

## 3. Prompt shape

One question, **three options**, in this order:

```text
Approve   - record the decision and continue in this pass
Reject    - record that it was declined, and why
Decide later - leave everything untouched
```

**The prompt must carry the tradeoff.** A human cannot decide what they cannot
see, and a prompt that shows only a title manufactures consent rather than
collecting it. Minimum content per gate:

| Gate | The prompt shows |
|---|---|
| ADR | the **Decision**, the **rejected alternatives with their reasons**, and the **negative** consequences |
| Intent | the acceptance criteria, the locked scope (in **and** out), and any non-blocking open questions that survive approval |
| Plan | what changes and where, the high-severity reviewer findings and how they were resolved, and the residual risk |

Rules that keep it a decision:

- **Never pre-select** an option, and never present `Approve` as the expected
  answer.
- **Never infer approval.** An unambiguous answer *to the decision presented*
  ratifies it. Ambient agreement does not - "ok", "thanks", "sounds good",
  silence, a reaction, or approval of an earlier plan are **not** ratification.
  When a reply is plausibly either, ask once more, narrowly.
- **Never re-ask a gate already answered.** Ratification is idempotent: an ADR
  already `Accepted` reports its existing stamp and writes no duplicate history entry.
- **Never bundle.** Two ADRs, or an ADR plus an intent, are two prompts - a
  single "approve all" collapses distinct decisions into one answer.
- **`Reject` is a real outcome, not a retry.** Capture the reason; do not
  immediately re-draft the same proposal and re-ask.

### Wrong decider

If the gate names an owner who is not the person answering - an ADR whose
`Deciders` lists another handle, an intent whose PO is someone else - do **not**
record their decision as that owner's. Surface the mismatch, leave the state
alone, and offer to record it once the named owner answers (or to amend
`Deciders` as its own explicit change). A single-decider repo where the person
answering *is* the named owner is the common, unremarkable case.

---

## 4. Recording the decision

Ratification is only safe if it is **auditable after the fact**. On `Approve`,
record all four of:

1. **The transition** - the `Status:` flip (ADR) or the header + `## PO
   acceptance` block (intent).
2. **Who** - the deciding human's handle, in `> Ratified by:` / `> Approved by:`.
3. **When** - `> Ratified at:` / `> Approved at:`, `YYYY-MM-DD`.
4. **Channel** - that the decision was given in-session, so an auditor can tell
   an inline ratification from a considered offline review. Both are valid; they
   are not the same evidence, and the record should not blur them.

Plus **one** `/spec/history/` entry - a ratified decision is a notable event, one
of the cases rule `30-spec` -> Living documentation still requires an entry for (what / why / who
asked / refs). One entry, not one per field.

On `Reject`, the status does not move. Add one line to the header of the record
itself - the ADR (it stays a point-in-time record - **never** delete or renumber
it; supersede instead), or the feature's `intent.md`:

```markdown
> Rejected: <YYYY-MM-DD> by @<handle> - <reason>
```

A rejected proposal that vanishes leaves the next session to re-propose it, and
one without the line is offered again at every session: `/steer:next` and the
workspace snapshot skip a record only while it stands. Revising the proposal
makes it a new one, so that change removes the line; so does an approval.

---

## 5. Never promptable

No prompt in any mode authorizes these. They require a human acting in the real
system, and **asking is not authorization**:

- **PR merge** - the reviewed merge is the delivery gate (rule
  `45-delivery`, `00-router` -> You are not the gate). Never `gh pr merge`. The reviewer
  reads the diff on the PR; an in-session "yes" is not that review, because the
  diff is not what was shown. On Claude Code, `check-bash-actions.sh` denies
  every merge path (`gh pr merge`, `gh stack merge`, a `gh api` merge, the
  MCP `merge_pull_request` tool).
  **Arming auto-merge on a Trivial PR is the one exception**, and it moves the
  click, not the decision: `/steer:work` runs `scripts/auto-merge.sh arm` on a
  Trivial PR it opens ready, so the approval the PR still needs merges it once
  its checks pass. The helper refuses unless the PR targets the default
  branch, is not a draft or a hotfix, has no drift box ticked, is headed by the
  commit just pushed, and still awaits a required review, on a branch whose
  ruleset dismisses an approval on a new push, in a repo whose
  `policy/delivery.yml` does not deploy
  that merge to production. So it never arms under `solo` or on an unprotected
  branch, where nothing would stand between the PR and the merge. It calls the
  GraphQL mutation pinned to that head, never `gh pr merge --auto`, which
  merges on the spot when nothing is pending; the hook still denies that.
  GitHub credits the merge to the account that armed it, so the PR's approval
  review, not its `mergedBy`, is the record of who decided.
- **Deploy** - including a hotfix whose deploy is policy-permitted (rule
  `61-gates` -> Hotfix). Permitted != auto-executed.
- **Applying infrastructure** - `tofu apply`, `terragrunt apply`, an Ansible run
  against a real host. A human runs it, or the pipeline a reviewed merge starts.
  *Editing* `/infra` code is not on this list: the dev signs the plan off first,
  pre-production included (rule `60-high-risk`), and the PR review is the gate.
- **Real secrets and credentials** - never relaxed, not even pre-production
  (rule `60-high-risk`).
- **Pushing to a protected branch** - the server-side wall is the authorization;
  no in-session answer substitutes for it (rule `45`).

**Not on this list: the ungraduated solo-trunk trunk push.** While a local
graduation signal stands, `check-bash-actions.sh` stops trunk pushes being
*silent*: the session's **first** one surfaces as a PreToolUse **`ask`**,
deliberately never a deny, and repeats carry a non-blocking reminder. A yes
there **does** authorize that push; the gate clears for good by graduating
(`/steer:setup protect`) - or by recording a **graduation waiver** (`/steer:setup protect
waive`) when the repo deliberately stays single-dev on trunk and the local
signals are expected; the waiver is a recorded decision the shared detector
honours, not a way to skip the prompt for one push. The ask fires once per
session, so a declined push must not be retried in the hope of a quieter
second attempt - graduate or waive instead. So it is answerable -
but it is not one of the three gates in
section 2 either: it is a push-time permission decision the harness raises once, with no
`/spec` field to record and no three-option prompt.

The boundary is the point of the rule: gates become **answerable**, never
**removable**. A change that would let a prompt stand in for one of the above is
a defect - report it via `/steer:report`.

---

## 6. Why this exists

The failure it fixes: a `Proposed` ADR that only its author can ratify, with no
in-session way to do it, becomes the top blocker `/steer:next` surfaces every
time the repo is opened - while the decision itself was made minutes after the
ADR was drafted. The record lagged the decision, so the workflow stalled on
bookkeeping rather than on judgement.

The failure it must not introduce: rubber-stamping. A prompt fired immediately
after the agent drafts its own proposal invites a reflexive "yes" without the
deliberation the ADR gate exists to force. section 3's tradeoff requirement and section 4's
channel stamp are what hold that line - the human sees what they are accepting,
and the record shows how they accepted it.

---

## 7. Before any question - is it hard to reverse?

Sections 1 to 6 cover the gates. Everything else an agent might ask - a design
choice, a scope split, a review note - goes through one sort first (rule
`61-gates` -> Ask only what is hard to reverse). A question stops the work and
costs its reader a context switch; it earns that only when a wrong answer is
expensive to undo.

| The choice | What to do | Examples |
|---|---|---|
| **Cheap to reverse** - a later commit or the PR review can undo it | Take your recommendation, record it as a default taken, keep going | fix here or file a follow-up issue; which slice first; one PR or three; a name; a numeric limit; `Closes` or `Refs`; one of two workable designs |
| **Hard to reverse** | Ask once, recommendation first | a destructive migration or backfill; deletion or retention behavior; a public API, hostname or stored schema others build on; who can access what; anything that moves money; a client message, a review posted in the human's name, a public disclosure; what a user or client is promised |
| **A fact only the human has** | Ask | was the leaked key rotated? does the production account exist? is this deployed with real users? |

**A push, a PR and an issue in the team's own tracker are not "sent outside".**
Rules `45-delivery` and `36-issue-first` make them autonomous: a follow-up issue
that meets rule 36's bar is filed without asking, and a default taken is
recorded where its reviewer reads it (below), never by filing an issue.

**The test is reversal cost, not importance or confidence.** An important
choice that one commit can undo is still a default; an unimportant one that
deletes data is still a question. Having a recommendation does not settle it
either: a recommended hostname is still asked, because clients will be given
it.

**Recording a default taken.** One line, where the person who would have been
asked will read it: `Default taken: <what>, because <why>`.

- On a change with a PR, under *Notes for the reviewer* (in solo-trunk, the
  trunk commit body). It is record, not reading: it does not hold the PR as a
  draft (`/steer:work` -> `finish`, Draft or ready).
- A product question on a feature, in its `intent.md` -> `## Open questions`,
  `impact: non-blocking`, `required_before: implementation`, naming the option
  built. Its owner confirms it on the running change (`SPEC-FRAMEWORK.md`).
- With neither, on the issue, else in the reply.

**What this sort never touches.**

- The three promptable gates (section 2) and the never-promptable list (section
  5). A gate is not a question about a default.
- A step a skill gates by name: a batch of tracker writes, a rename or delete
  that waits for a yes, a review posted in the human's name, an install on the
  machine.
- A blocking open question. `impact: blocking` means its owner said the answer
  cannot be assumed.

**High-risk plans.** The same sort decides the human sign-off on a High-risk
plan (rule `60-high-risk`): asked when the plan deletes or rewrites stored
data, changes security or access posture (sign-in, sessions, tokens, roles,
tenant boundaries), touches `/infra`, real credentials, payment data or real
third-party calls, or changes how production deploys or releases; otherwise the independently vetted plan
goes under *Notes for the reviewer* and the PR review is the gate. With no dev
in the session, scope recorded on the issue is still required first.
