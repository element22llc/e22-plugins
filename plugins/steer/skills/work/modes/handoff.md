# `/steer:work --handoff` - one pass, then hand over

Read this file only when `--handoff` was passed, or when the ask says someone
picks the work up afterwards ("I'll take it from here", "quelqu'un reprend
derriere"). The preconditions, authorization scope, delivery mode,
subcommands, and guardrails stay in `SKILL.md` and apply unchanged.

`--handoff` changes `finish` only: each fix loop runs once and reports instead
of converging, and the PR stays a draft for whoever takes over. `start`, the
implementation and the `--reviewed` plan gate are unchanged. The Definition of
Done is **not waived**: its open items pass to the person taking over, and the
PR says so.

## Where it does not apply

- **`--hotfix`** - refuse the combination: an incident's PR opens ready and its
  CI is watched to green. Drop `--handoff`.
- **`--ready`** - refuse the combination: a handoff's PR stays a draft for
  whoever takes over. Drop one of the two.
- **solo-trunk** - refuse: the trunk commit is the delivery, and there is no
  draft to leave an unverified change on. Run the normal `finish`.
- **`queue` and `drive`** - refused: their workers have no one in the session
  to hand over to. Hand over one issue at a time with `finish #N --handoff`.
- **A PR that is already ready** - never push a red commit to it. Go back to
  draft only where `finish` -> *Draft or ready* allows `gh pr ready --undo`;
  otherwise push only when the one pass left the local gates green, else commit,
  push nothing, and name the unpushed commits in the report.

## What `finish` does instead

1. **Local gates, once.** Run the fullest gate `finish` names, once. Apply the
   mechanical fixes it reports with the repo's formatter and linter in fix mode
   where it has them (`biome check --write`, `ruff format`, `ruff check
   --fix`), then run the gate once more to record what is left. Do not fix a
   test, type or build failure: list each failing check with its first error.
2. **Code gate, one round.** Unless the change is Trivial, run one round as
   `finish` specifies - its code-gate steps 1 to 3, the reviewers, then the
   refute pass on their high findings - and stop there: no fix, no re-review. This replaces the stop rule
   in `REVIEW-LOOP.md` section 2. List the findings, confirmed and unconfirmed.
3. **Notes stay open.** Apply no default and ask the author nothing: every
   medium finding and design question goes under *Notes for the reviewer* as an
   open item.
4. **Pre-flight reports, merges nothing.** Run the drift check and
   `finish-preflight.sh` as `finish` does. Tick the drift boxes as `finish`
   says, but bring no base in and fix nothing else they print - no merge, no
   retarget, no ADR renumbering, no `ARCHITECTURE.md` update. With no merge,
   a `conflict`, `native-stack`, `parent-merged` or `numbers taken` line does
   not stop the push: it heads the list in step 6. Only `parent-closed` stops
   it - report it, push nothing, and leave the issue as it is.
5. **Draft PR, no CI watch.** Commit, push, and open or update the PR as a
   **draft**, whatever the pass found - a clean one included, since the person
   taking over reads it and marks it ready, which starts CI. There is no CI
   watch and no red-build loop - not even on a PR that was already ready and
   stays ready (above), whose push starts CI. No before/after capture either:
   on a visible UI change, *Visual changes* reads `Screenshots: skipped -
   handed over`.
6. **Say what was not verified.** *Notes for the reviewer* opens with a
   `Handed over - not verified` list: the pre-flight lines first, then each
   failing local gate, each open code-gate finding, each open note,
   `Screenshots not captured` on a visible UI change, and `CI
   not run (draft)` (`CI not watched` on a PR that stayed ready), ending with one line that these Definition of Done items
   now belong to whoever takes the PR over.
7. **The issue stays `in-progress`.** Record the PR with `link-delivery`, note
   the hand-over with `update-state` and a `comment`, and never transition to
   `validate`.

## Taking over

A later `finish #N` without the flag is the takeover: it runs every loop from
where this pass stopped, readies the draft on a clean code gate, watches CI and
moves the issue to `validate`. Nothing persists the hand-over; each invocation
chooses.
