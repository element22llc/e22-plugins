# Decisions (ADRs)

Hard-to-reverse choices are recorded as **Architecture Decision
Records (ADRs)**. In a managed product repo, ADRs live in the `/spec` spine; for
the plugin itself, decisions are captured in `CHANGELOG.md` and PRs.

## When to write an ADR

**Reversal cost is the only bar.** Use [`/steer:spec adr`](../reference/skills.md)
when undoing the choice later would mean redoing work built on top of it - stack,
database, auth, deployment, tenancy model. A choice being new, broad
("cross-cutting") or surprising is not the bar.

The skill checks the bar before it writes anything, and routes what falls below
it to the place that already owns it:

| What was decided | Where it goes |
|---|---|
| One feature's design, an existing ADR applied to it, its one exception to a repo rule | the feature's `contract.md` |
| An interim stage or a scope cut | the feature's `intent.md` and `contract.md` |
| A first-use pattern | a `contract.md` line; at a third use, the product `CLAUDE.md`'s patterns or `DESIGN.md` |
| A new workspace package or shared module | `ARCHITECTURE.md` |
| A policy value weaker than the seeded one | a `# steer:allow-weaker` note above the value |
| A deliberately older version pin | `# steer:allow-pin <reason>` on the pin's line |
| Rollout order, launch gates, operating steps | a runbook under `spec/app/runbooks/` |
| A question with no option chosen | an issue, or the spec's `## Open questions` |

A dev who still wants the ADR after being told where the decision would go gets
it. The one refusal is a question with no chosen option: `Proposed` means a
decision is made and awaits its Deciders, never that a discussion is open.

The mode needs the spine to exist first: invoked outside a bootstrap on a repo
with no `spec/.version`, it stops and routes to
[`/steer:setup`](../reference/skills.md) rather than writing an ADR with nowhere
to put it. A bootstrap that invokes it mid-run is exempt - the spine is being
installed around it.

In a young codebase almost every pattern is new, so treating novelty as the
trigger turns ordinary work into a decision record nobody reads. The practical
test: if you cannot name the work a reversal would force you to redo, it is not
an ADR.

## What an ADR holds, and when it changes

The **Decision states the choice and the invariants that hold it**, not the
mechanism: file paths, setting names, procedures and rollout order live in the
code, the contract or a runbook, where they can change without touching the
record.

An ADR is a draft until it is `Accepted` and on the default branch. **From then
on it is superseded, never edited** - its body is frozen, and only the header
changes (the `> Status:` line, the ratification stamps, supersession links). A
decision that moved is a new ADR that supersedes the old one, in whole or in
part.

`/steer:audit code` reports the log's own health: a `Proposed` ADR the default
branch already builds on, a merged ADR edited after its ratification date, an
ADR that records no chosen option, and shared or dangling numbers.

```mermaid
flowchart TD
    Q{"Would reversing it mean
    redoing work built on top?"} -->|No| SKIP[No ADR needed]
    Q -->|Yes| PROPOSED[ADR: Proposed]
    PROPOSED --> REVIEW{Ratified by a human?}
    REVIEW -->|Yes| ACCEPTED[ADR: Accepted]
    REVIEW -->|Superseded later| SUPERSEDED[ADR: Superseded]
```

## ADR status

New ADRs default to **Proposed** - the fixture suite asserts this. An ADR becomes
**Accepted** only on an explicit human decision.

That decision is **answerable in-session**. Having drafted and grounded an ADR,
`/steer:spec adr` offers the three-option gate prompt (**Approve / Reject /
Decide later**) carrying the ADR's rejected alternatives and negative
consequences. On Approve it runs `/steer:spec adr accept <n>`, the single writer
of `Proposed -> Accepted`, which stamps `> Ratified by:` / `> Ratified at:` /
`> Ratified via:` (`in-session` or `offline-review`) and writes one
`/spec/history/` entry file. A Decider ratifying an ADR drafted in an earlier
session invokes `accept <n>` directly. `Decide later` changes nothing, so an undecided ADR is
never worse off. On Reject the ADR stays `Proposed` and gains a `> Rejected:`
line saying who, when and why: `/steer:next` and the status band stop offering it
until someone revises it. Self-ratification is legitimate - in a solo repo the author and
decider are the same person, and the channel stamp is what keeps it auditable.
See rule `61-gates` and `/steer:reference gates`.

Grounding happens in the drafting flow, before the prompt: `/steer:spec adr`
finds every place a setting, secret or role the decision changes is set or
read, checks the paths and identifiers it cites, replaces citations of
superseded ADRs, and for a high-risk decision runs one stress-test question
round with the dev. A direct `adr accept <n>` does not re-ground.

## ADRs and the tracker

An ADR's `> Tracker:` line names the issue where its decision was worked out (or
`none`). Accepting the ADR closes that issue as completed, through the closing
ref of the PR (or solo-trunk commit) that lands the acceptance. Superseding an
ADR lists the old one's open issues - its own `> Tracker:` issue plus any that
cite it by file stem or `ADR NNNN` - and proposes, once, to close each as
superseded or keep it with a comment pointing at the replacement.

Anything that path misses - an ADR edited by hand, one written before the field
existed, a `Deprecated` one - is caught by `/steer:work issues reconcile --all`,
which proposes closing an accepted ADR's still-open `> Tracker:` issue, and a
close or a keep-with-comment for open issues tied to a superseded or deprecated
ADR. See [Issues](../workflows/issues.md).

!!! warning "No ADR from inference"
    Reverse-engineering skills (`/steer:setup adopt`) must **never infer a ratified ADR
    from code**. An ADR records a decision a human made; the as-built spine
    records what exists. See [Product spine](../concepts/product-spine.md).

## Plugin-level decisions

ADRs are an artifact of the **`/spec` spine in a managed product repo**. The
`e22-plugins` repo itself keeps **no ADR log**: changes to the plugin's own
behavior are recorded as a changelog fragment under `.changes/unreleased/`,
with the rationale - alternatives, consequences, what was rejected - in the PR
description. See [Release process](../contributing/release-process.md).

A decision too large for a PR description is a signal to split the PR, not to
introduce a record type. Adding a decision log for the plugin would be a change to
how the repo works, so it goes through a convention-only PR first - see
[`CONTRIBUTING.md`](https://github.com/element22llc/e22-plugins/blob/main/CONTRIBUTING.md)
-> "Working in this repo".
