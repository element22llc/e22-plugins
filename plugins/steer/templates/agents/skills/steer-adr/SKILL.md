---
name: steer-adr
description: Create a numbered ADR and offer its Deciders ratification; `accept` moves it Proposed to Accepted.
argument-hint: '[<slug> | accept <n>]'
user-invocable: false
---

<!-- Generated from the steer plugin's skills/adr/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Reached via /steer-spec adr.

> **Helper scripts run from a local steer copy.** Commands below that use
> `"${STEER_PLUGIN_ROOT}/..."` (a helper, its template argument, a plugin directory) need
> it to name the steer plugin directory. No host sets it for you; resolve it
> once, before the first such command:
>
> ```sh
> sh -c 'c="${COPILOT_HOME:-$HOME/.copilot}/installed-plugins"; for d in "$STEER_PLUGIN_ROOT" "$c/e22-plugins/steer" "$c"/*/steer ./plugins/steer; do [ -n "$d" ] && [ -f "$d/hooks/lib/repo-root.sh" ] && CDPATH= cd -- "$d" && pwd && exit; done; exit 1'
> ```
>
> It tries the variable, then the Copilot CLI install, then `plugins/steer` in
> a checkout of `element22llc/e22-plugins`; on another host, export the
> variable as its installed steer directory first. Shell state may not survive
> between commands, so start each one with the printed path and a semicolon -
> `STEER_PLUGIN_ROOT='<path>'; sh "${STEER_PLUGIN_ROOT}/scripts/..."`; a `VAR=value cmd` prefix
> would not work, since the shell expands the arguments first. Nothing printed
> means no local copy: treat the helper as failed, take the step's no-helper
> path, else its failure path, and say so. Never download a helper and run it
> from a URL.

<!-- steer:modes default,accept -->

# Write an ADR (`/steer-spec adr`)

Create a new Architecture Decision Record at `/spec/decisions/000N-[slug].md` in
the product repo, from the bundled template - once the decision clears the bar.

## The bar comes first - most decisions are not ADRs

**Reversal cost is the only bar.** An ADR records a choice whose undoing would
mean redoing work built on top of it: database, auth provider, deployment
platform, tenancy or data model. Step 0 makes you say in one sentence what a
reversal would force someone to redo. If you cannot, it is not an ADR, however
new, broad or surprising the choice is. Breadth is not the bar - a pattern every
page follows can still be undone in an afternoon - and neither is "a future dev
will ask why", which is a why-comment or a `contract.md` line.

Everything else already has a home. Write it there, say so in one line, and
stop:

| What you were handed | Where it goes |
|---|---|
| One feature's design - including an existing ADR applied to it, or its one exception to a repo rule | that feature's `contract.md` |
| An interim stage, a scope cut, anything "until X exists" | the feature's `intent.md` (scope) and `contract.md` |
| A first-use pattern | a `contract.md` line; at a third use it is house style - the product `CLAUDE.md`'s patterns, `DESIGN.md` for UI - and an ADR only if it then clears the bar |
| A new workspace package or shared module | `ARCHITECTURE.md` |
| Why the code does the non-obvious thing | a why-comment at the site |
| A policy value weaker than the seeded one, or a deliberate older pin | a dated note in the policy file, or the pin's own line (`/steer-reference conventions` -> Policy deviations) |
| Rollout order, launch gates, operating steps | a runbook under `spec/app/runbooks/` |
| A question with no option chosen | an issue, or the spec's `## Open questions` |

**No chosen option, no ADR.** `Proposed` means a decision is made and waits for
its Deciders - never that a discussion is open. Handed options with none picked,
do not create the file: put the options where the decision gets worked out
(`/steer-work issues capture`, or the feature's `## Open questions`), and write
the ADR when one is chosen - its `> Tracker:` then names that issue.

The table is a default, not a veto: a dev who has seen where the decision went
and asks again for the ADR gets it. The one refusal is the missing choice -
there is nothing to record. A bootstrap caller recording the stack
(`/steer-init`, `/steer-adopt`, `/steer-build`) clears the bar by construction.

## Steps

0. **Clear the bar before anything else.** Write the sentence it asks for in
   your reply - `A reversal would redo: <the work built on this choice>` -
   before you touch `spec/decisions/`. If you cannot name that work, or the
   table above names another home, this run creates **no ADR file**: record the
   decision in that home, say where it went and why in a line or two, and go
   straight to *Recommend the next action*. That holds when the ask itself says
   "write an ADR" - the word names what the dev expects to need, not a decision
   to overrule the bar. Only a repeat of the ask, after they have seen where it
   went, writes the ADR. A bootstrap caller skips this step.

1. **Require a spine - unless a bootstrap is installing one.** If `spec/.version`
   is absent, stop and route to **`/steer-setup`** - its routing table is the
   canonical state->skill map, and it resolves greenfield-vs-adopt from
   `scan-spine-state.sh` rather than leaving that call to you. Decision capture
   presumes the spine a bootstrap installs (rule `30-spec` -> Durable decisions). Test the
   stamp, not `spec/`: a bare directory can be an empty folder or a foreign
   OpenAPI `spec/`, which is why `hooks/lib/spine.sh` keys on `spec/.version`.

   **The exception is a bootstrap calling *in*.** `/steer-init`, `/steer-adopt`
   and `/steer-build` all invoke `/steer-adr` while bootstrapping - `init` and
   `adopt` before they stamp, `build` after - so gating on the stamp would abort
   callers this step exists to route to, and send the agent back into the skill
   already running. When any of them is the caller, proceed and let the bootstrap
   own the stamp. Route only a **direct** invocation against an unmanaged repo.
2. Decide the next sequential number: list `spec/decisions/` and use the highest
   existing `000N` + 1 (start at `0001`). **Never renumber** an ADR already on
   the default branch. Local is not the whole picture - another open branch
   may hold the same number - so once step 4 has copied the file, run
   `sh "${STEER_PLUGIN_ROOT}/scripts/finish-preflight.sh" numbers`. A
   `numbers taken` line naming the new file means the default branch or an
   open PR (`#<n>`) already uses that number: move the file to the next number
   up and re-run, until no `taken` line names it. `unchecked`, a nonzero exit
   or no helper on disk: keep the number and say in one line what went
   unchecked - except under a bootstrap caller, whose new repo has nothing
   to collide with yet.
3. Pick a short kebab-case `[slug]` (`use-postgres-for-search`).
4. Ensure the dir exists (`mkdir -p spec/decisions`), then copy
   `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/spec/adr.md` -> `spec/decisions/000N-[slug].md`.
5. Fill in Context, Decision, Alternatives considered (with rejection reasons),
   and Consequences (positive / negative / neutral). **The Decision states the
   choice and the invariants that hold it, never the mechanism**: file paths,
   setting and env-var names, procedures and rollout order live in the code,
   the contract or a runbook, where they can change without superseding this
   record. Set Status to `Proposed`
   until accepted; set Deciders. Set `> Tracker:` to the issue where the
   decision was worked out - a promoted question's issue, a
   `needs:technical-decision` issue - or `none`. Leave the `> Ratified ...`
   fields as-is - `accept` writes them. **One exception, `/steer-init` step 4:** when the dev
   has just chosen the stack in that interactive setup, the decision is already
   made, so init authors that ADR at `Accepted` with the ratification fields
   stamped (`> Ratified via: in-session`). That is a *create*, not a
   `Proposed -> Accepted` transition - `accept` remains the single writer of the
   transition.
6. **Ground the draft** (below) before anyone is asked to ratify it.
7. **Offer ratification** (below) rather than ending on a `Proposed` ADR the
   author has to go and hand-edit.

## Ground the draft - check it against the repo and the spine

A draft written from the conversation is wrong in ways a few greps find, and a
reviewer should not be the first to find them. Before the ratification prompt,
fix the draft against each check:

1. **Change-set completeness.** For every setting, secret, credential, role,
   permission or env var the Decision adds, removes or replaces, search the repo
   for every place it is currently set, granted or read - infra, deploy config,
   env schemas and their defaults, app code. Every site is accounted for - it
   changes, or the plan says why it stays. A site the draft never mentions is
   the usual miss, not a false claim: dropping a password while the same secret
   still sets the username, or still sits in a role's readable secrets, breaks
   or leaks. The Decision carries the invariant all the sites must satisfy; the
   list of sites goes in the plan (the `> Tracker:` issue, else the PR's *Notes
   for the reviewer*) and in the ratification prompt, because a list of paths
   in the Decision is stale at the first refactor.
2. **Cited facts.** Read every path, `path:line`, setting and identifier the
   draft cites, and correct any claim the file does not support.
3. **Cited ADRs.** Read each cited ADR's `> Status:`. A `Superseded` or
   `Deprecated` one is replaced by its successor, and so is vocabulary that only
   the retired record uses.
4. **High-risk stress test.** When the decision touches a High-risk area (rule
   `60-high-risk`), run one question round with the dev per
   [`QUESTION-ROUNDS.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/QUESTION-ROUNDS.md)
   before the prompt: the invariant that holds the security property, and
   whether the ADR states it; which bad configuration fails at boot rather than
   at runtime; whether grants and defaults cover everything the identity
   touches; and who else - humans, admins, other services - can still reach
   what this decision restricts. Fold confirmed answers into the draft; an
   unanswered one goes in the prompt as open. A bootstrap caller runs the round
   too - no bootstrap interview asks these. With no dev in the session (a
   `/steer-build` PO), record the four questions as open in the ADR's Context
   for the dev's review instead.

Do it inline; it is a handful of reads, not a sweep to delegate.

## Offer ratification - don't end on a dead `Proposed`

A `Proposed` ADR blocks everything downstream, and the person who can unblock it
is usually the one in the session. So having drafted and grounded it, **present the tradeoff
and ask** - one question, three options: **Approve / Reject / Decide later**
(rule `61-gates`; full protocol `/steer-reference gates`).

The prompt must show the **Decision**, the **rejected alternatives with their
reasons**, and the **negative** consequences. "Approve ADR 0007?" is theater - a
human cannot decide what they cannot see, and prompting straight after you drafted
your own proposal is exactly where rubber-stamping happens. So the prompt also
states what grounding verified, what it corrected, and what it could not check.

- **Approve** -> run `accept <n>` (below), then continue into whatever the ADR was
  blocking, in the same pass.
- **Reject** -> keep `Status: Proposed` and add one header line, `> Rejected:
  <YYYY-MM-DD> by @<handle> - <reason>`: `/steer-next` and the workspace
  snapshot read it, and stop offering this ADR. Never delete a rejected ADR, or
  renumber one already on the default branch; don't immediately re-draft the
  same proposal and re-ask. A Decision revised later is a new proposal: remove
  the line, then ask again.
- **Decide later** -> leave every field untouched. `/steer-next` keeps surfacing it
  as *Human decision required*.

Never pre-select an option, never infer approval from ambient agreement ("ok",
"thanks", silence, or sign-off on an earlier plan), and never bundle two ADRs into
one prompt. If `Deciders` names someone who is not the person answering, surface
the mismatch and leave the state alone - you may not record their decision for
them.

## `accept` mode - `/steer-spec adr accept <n>`

<!-- steer:transition-owner adr-status:Proposed->Accepted -->

The **single writer** of `Proposed -> Accepted`. Requires an explicit decision from
a named Decider - reached through the prompt above, or invoked directly when a
Decider ratifies an ADR drafted in an earlier session. **Never run on your own
initiative**; drafting an ADR does not authorize accepting it.

Refuse (report the current state, write nothing) when the ADR is `Superseded` or
`Deprecated` - ratification never revives a retired record. **Idempotent on
`Accepted`**: report the existing `> Ratified by:` / `> Ratified at:` and append
**no** duplicate history entry.

On a clean acceptance, in one pass:

1. Flip `> Status:` to `Accepted`, and remove a `> Rejected:` line.
2. Stamp `> Ratified by: @<handle>`, `> Ratified at: <YYYY-MM-DD>`, and
   `> Ratified via: in-session` (or `offline-review` when the decision came from a
   review outside the session).
3. Write **one** `/spec/history/` entry file - what / why / who asked / refs (rule
   `30-spec` -> Living documentation: one entry per ratified decision). **In a member** the ADR is
   this repo's but the history entry is the workspace's - per `/steer-reference polyrepo`.
4. If this ADR supersedes an older one in whole, mark that one
   `Superseded by [link]`; in part, add `> Partly superseded by: [link]` to
   its header and leave its Status `Accepted` (Supersede, never edit). Never
   delete it, or renumber it once it is on the default branch.
5. **Propagate to the tracker** - the decision is made, so the issues around it
   follow in the same pass, through `/steer-tracker-sync`:
   - **This ADR's `> Tracker:` issue** closes `completed` with the change that
     lands the acceptance: put its closing ref in the PR (or the solo-trunk
     commit), per `/steer-work` -> Closing ref.
   - **The superseded ADR's issues** - its own `> Tracker:` issue if still open,
     plus open issues `find` matches by text on its file stem or `ADR NNNN` /
     `ADR-NNNN`. Present them once, each with a proposal: close `superseded`
     with a comment pointing at this ADR, or keep it with that comment when it
     is still valid work under the new decision. Text matches are candidates:
     show them, never close one unconfirmed. In a partial supersession only
     the issues about the superseded part are candidates; the old ADR's own
     `> Tracker:` issue stays as it is.

   Not a GitHub tracker: list the refs to update by hand. Anything missed here is
   caught by `/steer-work issues reconcile --all`.

The channel stamp is what makes self-ratification auditable: a solo repo's author,
decider, and reviewer are the same person, and that is legitimate - an
**unrecorded** self-ratification is the audit hole, not self-ratification itself.

## Supersede, never edit

An ADR is a point-in-time record. Until it is `Accepted` and on the default
branch it is a draft: review fixes are ordinary edits, and a `Proposed` one
that merged early is still revised, ratified or rejected in place. **Once it
is `Accepted` and on the default branch, its body is frozen** - only the header
changes: the `> Status:` line, the `> Ratified ...` stamps `accept` writes, and
supersession links. A decision that moved is
a new ADR that supersedes the old one - in whole (mark the old one `Superseded
by [link]`) or in part (the new one's `> Supersedes:` says which part, and the
old one gains a `> Partly superseded by: [link]` line while its Status stays
`Accepted`). Never delete an ADR, or renumber one once it is on the default
branch.

Wanting to amend an accepted ADR for a detail - a path, a launch gate, a rollout
step - means the detail was mechanism: move it to its home (step 5) and leave
the record alone. Full guidance:
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/SPEC-FRAMEWORK.md`.

ADRs are **exempt from template reconciliation** for the same reason. Never
retrofit a newer `adr.md` template's sections into an existing ADR.

## Recommend the next action

After drafting the ADR, emit a `## Recommended next actions - /steer-spec adr`
block per
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md`. A freshly written ADR
is `Proposed`, so the next step is a human decision - but it is now an
**answerable** one, so the row names how to answer it.

| Observed state | Category | Action / suggested command |
|---|---|---|
| Below the bar - written to its real home instead, no ADR | Complete | `No action is currently required.` |
| No option chosen - no ADR written | Human decision required | Work the options out in the issue or `## Open questions`; `/steer-spec adr` once one is chosen |
| ADR drafted, `Status: Proposed`, Decider in the session | Human decision required | Answer the ratification prompt - on Approve, `/steer-spec adr accept <n>` |
| `Proposed`, Decider is someone else | Human decision required | The named Deciders ratify or reject (no command) |
| Rejected | Complete | `No action is currently required.` - unless work waits on the choice: pick another option and revise this ADR (`/steer-spec adr`) |
| ADR accepted, superseded ADR's issues deferred at `accept` step 5 | Recommended | `/steer-work issues reconcile --all` proposes them again |
| Accepted, and it was blocking work | Blocking now - next transition | Continue the work it gated (`/steer-work`, `/steer-spec`) |
| Accepted, no follow-up | Complete | `No action is currently required.` |

The block recommends; the **decision** stays with the named Deciders - `accept`
records their answer, it never supplies one.
