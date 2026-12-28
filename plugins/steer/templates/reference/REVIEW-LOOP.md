# The review-gated execution loop

The protocol behind `/steer:work --reviewed`, and behind the code gate `finish`
runs on its own. The loop takes a task and produces
a **vetted** result instead of a first draft, by inserting two *independent*
review gates - one on the plan, one on the diff - and a bounded fix loop around
the implementation step that `/steer:work` already owns.

This file owns the **shared logic**: the three disciplines, the per-gate rubric,
the stopping rules, and how the loop relates to the other execution skills. The
`/steer:work` skill owns the step-by-step: `finish` for the code gate, the
`--reviewed` mode for the plan gate.

---

## 1. Why a loop at all

A single straight pass - read prompt, plan in your head, implement, ship -
carries every misread of the requirement and every blind spot of the implementing
context straight into the output. The loop's value is that an **independent**
context, scoring against an **explicit** rubric, catches what the implementer
cannot see in its own work. Caught at the plan stage a flaw is cheap; caught in
the diff it is dearer; caught after merge, dearest. The loop front-loads that
catch.

The **plan gate is opt-in** (`--reviewed`): reach for it on work where a wrong
approach is costly to unwind. High-risk work gets it without asking - `start`
turns it on, and asks the human sign-off only where rule `60-high-risk` keeps
it: a plan that is hard to reverse. The **code gate runs by default** - `finish` runs
it on every Behavioral or High-risk change, Trivial work skips it. It is one
general reviewer, plus a specialist only where the diff enters its domain, and
its findings cost less before the push than from the human reviewer after it.

## 2. The three disciplines (non-negotiable)

The loop degrades into theater without all three.

1. **Independence.** Each gate is a *fresh subagent* that never saw the rationale
   for the choices it reviews. A context that produced an artifact is anchored to
   its own reasoning and will confirm it. This is why each gate is a *separate*
   fresh general reviewer subagent - not "re-read your own work." section 3 says what
   else the code gate may add, and why `steer-reviewer` cannot do the plan gate.
   The refute pass (section 4) is independent too: the verifier gets the
   bare claim, never the reviewer's reasoning or transcript. The author
   leaves the tree alone until every card is back: a fix made while a
   reviewer reads changes what it reviews.
2. **Explicit rubric.** The reviewer scores against the **restated requirements**
   (what success means, spelled out) plus the **relevant steer rules** - not a
   vague "is this good?". A reviewer with no rubric emits generic feedback that
   never converges.
3. **Bounded exit.** A fresh reviewer always finds *something*, so "until
   clean" never reliably ends; progress is what earns another round. Count each
   round's high-severity findings - on the code gate, those that survive the
   refute pass. Exit on a round with **none** - on the code gate, once any
   medium fixes it made have had their one round (section 4). Otherwise run
   another round only while the count **strictly drops** from the round
   before: the same count or more means the fixes are churning or regressing,
   and another round makes it worse. Round 2 always runs after a round 1 with findings, and the loop never
   exceeds **4 rounds**. The one exception is `/steer:work --handoff`: round 1
   only, its findings listed unfixed for the person taking the work over.

## 3. The two gates are different jobs

- **Plan gate** reviews the *approach*: does it satisfy the requirement, is it the
  right shape, what is missing, does it respect the repo's invariants. Highest
  return - a flawed plan is cheap to fix before code exists. The reviewer here is
  a **fresh independent subagent**, *not* `steer-reviewer`: that agent requires
  `path:line` evidence in existing code, which a prospective plan can't supply, so
  it would return nothing.
- **Code gate** reviews the *diff in its repo*: correctness, regressions,
  fidelity to the requirement, and what the diff alone hides - the sibling code
  the change should also have touched, the peers it should match, the risk it
  introduces. Fresh read-only subagents run it against the section 4 rubric; where the
  client has `/code-review`, run it alongside for a deeper correctness sweep.
  `steer-reviewer` is `Read`/`Grep`/`Glob`-only and has no git access, so it can
  check the **on-disk result against standards** but never "the diff" - keep
  that split. The gate runs after the local gates are green and before the first
  push, in both delivery modes.

## 4. Rubric shape per gate

Give the reviewer four things, every time:

- **Plan gate** - the plan text; the restated requirement; the steer rules the
  change touches (e.g. conventions, change classification, the relevant lifecycle rules);
  and read access to the repo. Ask for severity-ranked findings from three
  passes (the plan is prospective, so a finding about the approach needs no
  `path:line`):
  1. **What is missing** - requirements, cases or steps the plan does not cover.
  2. **Existing code first** - for every helper, module, component or
     dependency the plan adds, search the repo for one that already does the
     job. A match the plan ignores is a finding, cited by its `path:line`; at
     the code gate the duplicate is already written.
  3. **No decision left open** - could a fresh session implement the plan
     without making a design choice: a schema, an API shape, a dependency, how
     an edge case behaves? Each open choice is a finding, because a choice made
     mid-implementation is one nobody reviewed. So is a file the change must
     touch that the plan does not name. The plan names choices; it does not
     pre-write the code.
- **Code gate** - the restated requirement (the issue's acceptance criteria, the
  intent), the change class, the branch diff against its merge base, and read
  access to the whole repo. The rubric is rules `50-done`, `40-testing`,
  `80-change-class` and `85-practices`, plus `60-high-risk` for a High-risk
  change, and the repo's own `REVIEW.md` (below). Ask for seven passes,
  skipping style the linters own:
  1. **Correctness and fidelity** - bugs, regressions, and whether the diff does
     what the requirement asks.
  2. **Other instances** - for every bug fixed or pattern changed, search the
     repo for the same shape. An unfixed sibling is a finding unless the PR
     names it out of scope, with the issue that tracks it.
  3. **Peer consistency** - compare each new file, module or unit with its
     nearest existing siblings: version pins, lockfiles, shared vs duplicated
     config, naming, layout. A deviation with no stated reason is a finding.
  4. **Introduced risk** - what can fail now that could not before: rollout
     order, a partial apply, a default that goes live, an import or migration
     path, a window between two steps.
  5. **Docs the diff touched** - complete and consistent with each other.
  6. **Tests, both ways** - a rule the requirement or the owning `contract.md`
     states that no test would catch breaking is a high finding. A test that
     earns no place (rule `40-testing`) is a low one, named for removal: it
     mocks a module of the same repo only to assert it was called, or repeats
     a rule another level already proves. A denied-access test - refused, and
     nothing called - is never that (Security lens).
  7. **Duplicated logic** - take each function, constant, condition and query
     the diff adds, and search the repo for code that already answers the same
     question: look up the constants, fields and tables it reads, not only its
     name. A business rule written a second time, when the existing one could
     be called or extended, is a medium finding that names both places; any
     other repeat is a low one.

  It returns severity-ranked findings, each with `path:line`, what goes wrong
  and, apart from it, why it blocks or matters (the refute pass passes on the
  first two alone), and **design questions** apart: choices a reasonable reviewer would challenge, which the author answers
  in the PR rather than necessarily changing. `finish` asks the author only the
  hard-to-reverse ones and records each other as `Default taken: <what>,
  because <why>` (`GATES.md` section 7). `/steer:work review` hands its
  reviewers this same rubric, lenses and refute pass included, so the author's
  gate runs the review the human's agent will run. For standards-sensitive
  repos, `steer-reviewer` may also check the changed files against the
  standards.

**The repo's own `REVIEW.md`.** When the default branch has one at its root,
the general or per-PR reviewer and every lens get it with the rubric, read from
there (`git show origin/<default>:REVIEW.md`), so a branch never relaxes its
own review. It adds to the rubric: each *Always check* entry is one more pass
for the general or per-PR reviewer, a finding it ranks Important is never below
medium, one it ranks Nit is low unless it states wrong behavior, and its *Do not
report* list holds. Where an entry says to run the code and the reviewer may
only read, it traces the same values through the code instead. It never drops a pass above or lowers a severity set below. Before
the first push there is no PR description yet, so what it asks of one is no
finding.

**Every code-gate reviewer is adversarial.** Its job is to find the reason the
PR must not merge, not to confirm that it works. Tell it to keep looking past
the first finding, to try inputs and paths the tests skip, and, when it finds
nothing, to name what it tried. "Looks good" with no list is not a review.

**Specialist lenses - spawned from what the diff does.** Alongside the general
reviewer, in the same message and in every round, spawn one fresh `steer-pr-reviewer` per lens
the diff triggers, each given the same requirement, diff and repo access plus its lens
below. Trigger on what the change does, not on a path list: the examples are
the app profile's, and an infra or library repo maps them to its own layout.
At most these three; a diff that triggers none gets the general reviewer alone.
The author picks the lenses, so the general reviewer also names any lens it
thinks should have run; run that one before the round closes.

- **Database** - a migration, a schema definition, or query-layer code (a
  Drizzle or SQLAlchemy model, a repository module, any SQL). Check:
  expand/contract with the old code still working mid-rollout; a backfill
  that runs unbatched or holds a table lock; an index for every new query path;
  nullability, defaults and constraints matching `contract.md`; N+1 and
  unbounded queries; transaction boundaries around multi-step writes;
  cascades on delete; seeds and fixtures updated.
- **UI** - a component, page, route layout, style or `DESIGN.md`. Check:
  loading, empty, error and long-content states all handled in the code;
  labels on every control, interactive elements reachable by keyboard;
  layout that adapts below tablet width, no fixed page width; `DESIGN.md`
  tokens and existing components reused over one-offs;
  nothing server-only or secret crossing the client boundary; no internal ids
  in user-facing copy (rule `30-spec`).
- **Security** - any rule `60-high-risk` area: auth, authorization, secrets,
  deletion, billing, CI and deploy workflows, feature-flag rollouts, `/infra`
  (migrations go to the database lens). Check: authentication
  and authorization on every new entry point, with the denied path tested; the
  tenant boundary on every query; input validated at the boundary; no secret
  logged, committed or bundled client-side; injection through SQL, shell, path
  or HTML; idempotency on retries of a charge or a delete; workflow permissions
  least-privilege and actions pinned.

**Refute pass - before a high finding reaches the author.** Adversarial
reviewers over-report by design, so high findings go to fresh verifiers
(`steer-pr-reviewer`) - one
per reviewer that raised any, all in one message. Give each its reviewer's
high findings as bare claims - `path:line` and what goes wrong, without the
reviewer's reason it blocks, which anchors the verifier to agree - with the
diff and the repo, and ask it to disprove each one: the guard that already
handles the case, the test that already covers it, the reading of the
requirement that makes it correct. It returns, per finding, **confirmed** with
a concrete failing input or the path through the code that reaches the wrong
result, **refuted** with the evidence, or **unsure**; a confirmation with
neither counts as unsure. No high finding, no verifier.

- **Confirmed** - the author fixes it.
- **Refuted** - dropped; the gate's report line says how many, and *Notes
  for the reviewer* carries each with its evidence. Each later round's
  reviewers, and `/steer:work review`'s, get the refuted findings with their
  evidence, and re-raising one takes new evidence.
- **Unsure** - stays high, marked unconfirmed. It does not hold the loop
  open; it goes under the PR's *Notes for the reviewer* as its own list, for
  the human to settle.

**A reviewer that did not report did not review.** A reviewer or verifier that
errors, times out or returns no report is retried once; if it fails again, the
gate's report line names it `not run`, and a verifier's findings stay
**unsure**. Never count it as zero findings - that is silent truncation
(section 6).

In `/steer:work review` the per-PR reviewer, a `steer-pr-reviewer`, applies
the triggered lenses itself and spawns nothing, keeping a batch to one reviewer per PR; a PR whose
card carries a high finding then gets one fresh verifier for all of them.

**Severity - by effect.** One scale, for both gates and for `/steer:work
review`:

- **high** - wrong behavior that loses or exposes data, opens access, fails
  the stated requirement, or leaves a rule the requirement or the owning
  `contract.md` states with no test that would catch breaking it (pass 6).
- **medium** - any other wrong behavior someone can reach: a user, a caller,
  an operator, or a developer following a doc or command that does not work.
  So is a business rule written a second time (pass 7): the two copies agree
  today and part at the next edit.
- **low** - changes no behavior: a stale comment, a name, PR-body wording, a
  test that earns no place.

A finding that states wrong behavior is never low, and a severity is never
lowered to make a PR approvable.

On the code gate, fix every confirmed high finding and every medium one: a
medium finding is answered Fix, Contest or Record (below), never Decline and
never left as a note for the reviewer; low stays optional. On the plan gate,
fix high and weigh medium - a plan has no behavior yet. Only confirmed high
findings keep the fix loop open and set section 2's count.
Medium fixes no later round has read get one more round on those commits,
once, unless they are Trivial. It is one of the 4 rounds and section 2 counts
it like any other; a medium finding it raises is fixed without another round.
A medium finding still open after that, or at the cap, stays open, named for
the human. A medium fix that is hard to reverse (rules `61-gates` -> Ask only
what is hard to reverse, and `60-high-risk`) is never applied silently: the
author decides it when in the session, else it stays open.
`/steer:work --handoff` departs from this as it does from section 2: its
findings are listed unfixed. `/steer:work --hotfix` departs for a medium
finding the incident fix does not need: named in the PR, it goes to the
mandatory follow-up, which tracks it.

**Answering findings - the author's side.** The refute pass checks the
reviewer; these rules check the author, who wrote what is under review and
wants it to be right. A confirmed code-gate finding and a high-severity
plan-gate finding are already past contest - fix them. Every other finding
gets one answer:

- **Fix** - the finding holds. A gap a fresh reader could not follow is always
  this: the next human reader will not follow it either, so a comprehension gap
  is never contested.
- **Contest** - the finding is wrong, shown by evidence the reviewer could have
  read: a `path:line`, a test, a recorded decision. "That was intentional" is
  not evidence, and neither is the wish to contest.
- **Record** - the finding is wrong only because the answer lives outside every
  file the reviewer could read. A decision made in this conversation belongs in
  the spine anyway (rule `30-spec` -> Durable decisions): write it there, which
  answers the finding. Anything else - a house convention, a fact the human
  reader brings - goes to the human unchanged.
- **Decline** - a low finding not worth the edit, and only a low one; say so.

Add text a human reader needs, never text only a zero-context reviewer needs.
Never downgrade a severity - contest it with the reason. Contested, recorded
and declined findings reach the human in the gate's report; none is dropped
silently.

## 5. Where the loop sits among the skills

- **`/steer:work`** owns governed implementation - branch, commits, tests, PR,
  tracker - in GitHub-adopted repos. Its `--reviewed` mode *is* this loop: its
  **Implement** phase runs the same governed `start`->`finish` path, with the gates
  added around it. In
  prototype/local mode (no tracker) there is no `/steer:work`; apply this protocol
  directly around implementation, exactly as `/steer:build` does in that mode.
  In prototype mode neither gate is default; run them when asked.
- **`/steer:build`** is the PO-facing greenfield flow. In its governed mode it
  routes implementation through `/steer:work`; in its default prototype/local mode
  it implements directly.
- **`/steer:spec`** runs the same independence before code exists: `clarify`'s
  fresh-reader pass gives one fresh subagent the draft and the spine files it
  links to, never the conversation, and its findings are answered by section 4
  -> Answering findings before the PO is asked to approve.
- **`/code-review`** is the built-in diff reviewer the code gate adds where the
  client has it, for correctness depth; the rubric reviewer covers what it
  cannot see outside the diff.
- **`steer-reviewer`** is the shipped read-only subagent the code gate's optional
  standards check invokes explicitly (it cites `path:line` evidence in existing
  code, so it is *not* used for the plan gate) - the same explicit-invocation
  pattern `/steer:audit` and `/steer:audit spec` use. The plan gate uses a fresh
  general reviewer subagent instead.
- **`steer-pr-reviewer`** is the shipped diff reviewer: the per-PR reviewer in
  `/steer:work review`, each specialist lens, and every refute-pass verifier.
  It has git access, reads diff-first on a tool-call budget, and re-reviews
  only the delta since a previous card or posted review (the full diff when
  the history was rewritten).

## 6. Cost

Each gate spends tokens on top of the implementation. That is the price of a
vetted result, and the reason for the triage step (Trivial changes skip both gates),
the diff-triggered lenses (a change outside their domains pays for one reviewer),
the refute pass (a false high finding costs one verifier, not a fix round) and the
bounded exit (section 2). If a run stops with findings still open - stalled or at
the 4-round cap - say which, and name what was left - silent truncation reads as "all clear" when it was not.

**Model tier follows the judgment a role carries.** The plan-gate reviewer and
the code gate's general reviewer run on the session's model: they weigh the
whole change. Lenses, per-PR reviewers and verifiers are bounded checks and run
as `steer-pr-reviewer`, pinned to a mid tier (Sonnet in Claude Code; on another
client, a fresh read-only subagent on its mid-tier model). The general reviewer
stays a fresh general-purpose subagent, with every tool and the standards
digest, but takes the same diff-first discipline in its brief: read the diff
and the requirement first, leave them only for a question the diff raises, and
work to about **80 tool calls**, naming what it did not cover. A reviewer's cost is
turns times context, so its scope - the diff first, a delta on re-review -
matters as much as its tier.

## 7. Not the Advisor tool

Claude Code's [Advisor tool](https://code.claude.com/docs/en/advisor), an
in-session second opinion from another model, is deprecated. It turns off on
2027-01-05 for Claude subscriptions and Console accounts, and on 2027-01-20
elsewhere. Do not recommend it or `advisorModel`. Anthropic's advice is to pick
one strong model with `/model`; for an independent check of a costly approach,
use `/steer:work --reviewed`.
