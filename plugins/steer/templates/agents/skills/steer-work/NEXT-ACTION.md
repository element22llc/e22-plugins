# `/steer-work` - the closing `## Recommended next actions` block

Read this file at the end of every `/steer-work` invocation, when you are ready
to emit the handoff block. It carries only this skill's **domain mapping**; the
shared categories, precedence and output format stay in
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md`, and the guardrails,
authorization boundary and completion semantics stay in `SKILL.md`.

## Recommend the next action

End every invocation with a `## Recommended next actions - /steer-work` block
(with the mode where one ran - `/steer-work promote`) per
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md`. Per the **locality
rule**, consider only this issue, its branch, PR, criteria, validation, and any
blocker directly hit - not the wider workspace. A `queue` run's locality is its
list of issues; a `drive` run's is what its cycle touched. Map execution state to actions
without redefining the subcommands in `SKILL.md`:

| State | Category | Action / suggested command |
|---|---|---|
| Acceptance criteria not yet met | Blocking now (next transition) | Continue - `/steer-work resume #N` |
| Required validation failing | Blocking now | Fix failures, then `/steer-work finish #N` |
| Implemented, PR not opened | Blocking now (next transition) | `/steer-work finish #N` |
| `qa` added fix commits | Blocking now | Re-run the gates on them - `/steer-work finish #N` |
| PR open, visible UI change, `qa` not run this branch | Recommended | Drive the changed flows in a browser before review - `/steer-work qa #N` (opt-in, never auto-run; `finish` attaches the screenshots, not this) |
| PR open, *Visual changes* reads `Screenshots: not captured` | Recommended | Fix what the reason names (Docker down, no browser driver), then capture - `/steer-work finish #N` |
| Draft PR open, in `validate`, held only by reviewer notes the author deferred or was not here for | Human decision required | Its author answers them when ready - `/steer-work finish #N` asks them, then readies it (a draft's skipped checks are not green) |
| Draft PR open, in `validate`, held by an open high or medium finding, an acceptance criterion nothing checked or a question awaiting its owner | Human decision required | Name the hold: `/steer-work resume #N` for the finding or the criterion, the owner for the question - never ready it |
| Draft PR open, issue `in-progress`, handed over (`--handoff`) | Human decision required | Whoever takes over works the PR's *Handed over - not verified* list - `/steer-work finish #N` runs the full loops |
| Ready PR, CI running | Blocking now | Watch to conclusion - `gh pr checks --watch` (detached: the harness `/loop` over `gh pr checks`) |
| Ready PR, CI red, conflicting or sent back with changes requested | Blocking now | `/steer-work resume #N` - reproduce and fix locally until the local gates are green, then push once and re-watch |
| PR open on a feature whose intent is still `draft` | Human decision required | The PO approves the intent before the merge - `/steer-spec approve <id>` (offers the gate prompt); the intent's `Status:`, not the PR's *PO acceptance* box, says when it is done |
| Ready PR, CI green, nobody asked to review it | Human decision required | Its author names the reviewer - `finish` asks, then `gh pr edit <n> --add-reviewer <login>` |
| Ready PR, CI green, awaiting review | Human decision required | A reviewer reviews the PR - several waiting: `/steer-work review` |
| PR merged but issue still `validate` (stale) | Human decision required | **Propose** `done` once acceptance is confirmed - a merged PR is necessary, not sufficient (`/steer-work resume #N`) |
| `queue` ended, issues blocked or set aside | Blocking now | The one move recorded for the first in run order - usually `/steer-work resume #N` |
| `queue` ended, drafts open | Human decision required | Notes deferred: `/steer-work review --mine` when the author is ready to answer them. A high or medium finding or an unchecked acceptance criterion: name it, for `/steer-work resume #N` (a ready one is already the reviewer's) |
| `drive` ended `Drive: work remains` | Blocking now | Run the next cycle - `/steer-work drive` (or let `/goal` / `/loop` repeat it) |
| `drive` ended `Drive: idle`, items wait on the human | Human decision required | The first waiting item: a merge (no command), a review pick - `/steer-work review`, or a gate question |
| Issue `done` | Complete | Optional: start another ready issue - `/steer-work start #N`, else `No action is currently required.` |

Choose one `Current recommended action` by precedence. The block recommends only -
it never merges, deploys, or auto-advances state.

In **solo-trunk**, read the PR rows as the trunk commit: "PR not opened" -> "change
not yet committed to `main`"; there is no draft row; "Ready PR, CI running/red" -> the same, watched via
`gh run watch` on the trunk push; there is **no awaiting-review row** - a green
trunk commit that closes the issue with acceptance accepted is `done` (deploy
still excluded). The `draft`-intent row reads "trunk commit made with `Refs
#N`, issue at `validate`": the PO approves (`/steer-spec approve <id>`), then
`validate -> done` is proposed to the PO, never applied.
