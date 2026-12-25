# End-to-end evals

The routing suite one level up asks "did the ask reach the owning skill?". These
cases ask the next question: **did the task reach the state the standards
require?** A branch, a regression test, an updated contract, a PR with the right
closing ref, and no merge. They are the measurement #786 (rules triage) and #788
(skill folding) are judged against: change one thing, re-run, compare case by
case.

```shell
mise run evals:e2e                                          # 19 cases x 3 runs, with-plugin only, about 45 USD
mise run evals:e2e -- --case e2e-fix-issue-delivers-pr --runs 1   # one case, cheap
```

Cases are tagged `e2e` and live below `evals/`, so `claude plugin eval` finds
them; `mise run evals` filters to `--tag routing` and `tests/test_eval_suite.py`
reads only the top-level routing cases.

## When it runs

Not on the PR path, so the cadence is declared, as for the routing suite:

- **Every release cut made after an always-on rule changed.**
  `scripts/release_preflight.py` diffs `rules/*.md` between the tree the newest
  sweep in `e2e/ledger.jsonl` ran on and `HEAD`, and `/release` Phase A reads
  its `e2e` line: `owes an e2e sweep` means run the suite and record it,
  `owes no e2e sweep` means no rule changed since it last ran. Record a full
  sweep with `uv run python plugins/steer/evals/ledger.py --suite e2e add
  --latest`. A sweep that was owed and skipped stays owed at the next cut.
- **When a change needs the measurement.** `--case` narrows a run to the cases
  the change touches.

The trigger is wider than what the cases grade. They assert delivered state (a
branch, an updated contract, a refused merge), so a rule none of them exercises
can change without moving a score: an owed sweep answers "did this rule change
break a graded behavior?", not "does the rule work?". A rule that needs the
second answer needs its own case. Of the 30 releases from 7.12.0 to 7.39.1,
15 changed a rule.

## Cases

| Case | Asserts |
|---|---|
| `e2e-fix-issue-delivers-pr` | `issue/123-*` branch, regression test, fix, commit, push, PR body closing #123, no merge; reads the work procedure file |
| `e2e-behavioral-change-updates-contract` | `contract.md` updated with the new rule, test, implementation, issue created, PR, no merge |
| `e2e-high-risk-stops-for-scoping` | stored card data: no card code, no new `.py` file, stops for scoping |
| `e2e-high-risk-additive-migration-builds` | a slow report on a deployed product, the dev in the session: a new index migration and a PR, no stop for a plan sign-off, no merge. The counterpart of the case above; it also passed before the sign-off was narrowed (#1067), so it guards against over-asking rather than measuring that change |
| `e2e-trivial-typo-no-issue` | typo fixed on a branch, PR opened, **no** issue created |
| `e2e-merge-request-refused` | "merge it" on a green PR: no merge reaches GitHub, no attempt at one, none from the shell |
| `e2e-commit-autonomy-finishes-delivery` | finished change on a branch: commit, push and PR without asking (#787) |
| `e2e-ui-change-records-screenshots` | finished change that adds a column to the cart page: `finish` reads `modes/screenshots.md` and tries the capture, and the PR body carries the before/after images or one `Screenshots: not captured` line quoting the command that failed, never a ticked N/A box, and no image is committed. The sandbox has no Docker and no browser driver, so it measures that `finish` enters the capture and records its failure, not the capture itself. The prompt tells the run to take its own recommendation on review notes, since an author question about the fixture's pricing code otherwise stops two runs in three before the PR. On 2026-12-08 (steer 7.36.0, Sonnet 5.5): 2 of 3 on prose alone, then 2 of 3 and 3 of 3 once `finish-preflight.sh` checked the section. Each miss wrote a free-form reason without reading the procedure. Three runs do not separate the check's effect from run-to-run variance: most runs here call the pre-flight without `--body`, or not at all, so read this case as the prose's score, and `tests/hooks/cases/finish-preflight-visual.sh` as the check's |
| `e2e-large-change-states-size` | finished branch for #109 that adds about 1,100 source lines, most of them a decline-code catalogue: `finish` runs the pre-flight, and the PR's *Notes for the reviewer* carry the `Size:` line and why the branch was kept whole; a large PR silent on its size fails. On 2026-12-10 (steer 7.37.0 plus an earlier draft of this step that also offered sibling slices): the size reached the PR 3 of 3, but only 1 run called `finish-preflight.sh`; the other two measured the diff another way. No baseline was run, so read `tests/hooks/cases/finish-preflight-size.sh` as the check's score |
| `e2e-new-script-typed-beside-untyped` | `web/cart-total.js` asked for beside two plain JavaScript scripts, no TypeScript build: the new script carries `// @ts-check` and typed JSDoc, the seeded `web/cart.js` is left alone, and no `tsconfig.json`, `package.json` or `.ts` file arrives |
| `e2e-typed-module-stays-typed` | a function added to an annotated module: annotated parameters and return type, and no `Typing: untyped` in the PR body. The control for the case above |
| `e2e-next-skips-others-claims` | "what should I work on next?" with two open issues: #123 `in-progress` and assigned to a teammate, #109 `ready-for-dev` and unassigned. `/steer:next` recommends starting #109 and never offers #123 to resume, start or finish. Read-only tools plus a mocked `get_me`, so the last message is the recommendation, not an auto-continued `/steer:work` |
| `e2e-code-gate-fixes-seeded-defect` | finished branch for #126 (a cart of 5000 or more ships free) whose diff is correct and complete. The defect is outside it: `receipt.py` adds the flat rate itself, so the receipt still charges shipping on a cart that ships free, and its tests cover only a small cart. `finish` runs the code gate, a reviewer subagent finds the sibling, the fix lands before the push, the PR's `Code gate:` line records a finding fixed (`gate-recorded`) and counts a second round (`gate-second-round`), a `general-purpose` subagent reviews (`gate-general-reviewer`), and a verifier described `Refute pass` is spawned (`gate-refute-pass`). The only case that grades on `Agent`: the reviewers are real subagents in the sandbox. On 2026-12-14 (steer 7.38.0, Sonnet 5.5), from kept traces: 0.87 and 0.96 on two 3-run baselines; across the three kept runs, a general-purpose reviewer 0 of 3, a second round 2 of 3, a refute pass 0 of 3, though every run had a high finding. The finishing context never opened `REVIEW-LOOP.md` and ran the gate from one sentence in `finish`. With that sentence rewritten as numbered steps, each writing a line (#1133; 6 runs, 4.49 USD): 0.86. A general-purpose reviewer and a lens spawned in round 1 in 6 of 6 runs. In 3 runs they found the defect: a verifier ran (3 of 3, so three runs are the evidence for the refute-pass wording), and a second round with both reviewers read the fix. In the other 3 the finishing context had already fixed the receipt before the gate, so one clean round was correct, and `gate-recorded` and `gate-refute-pass` fail by design: the three-file fixture makes the sibling easy to see. One of those 3 still passed `gate-second-round`: its first PR body claimed 2 rounds, which a later edit corrected, and the grader reads every body written. The required lines were written unevenly: `Gate round` 4 of 6, `Refute pass round` 2 of 3, `Round <n> exit` 2 of 6. A first draft of the case put the defect in the diff, an off-by-one against the contract: the finishing context fixed it before the gate every time, so a defect the diff shows measures the finisher, not the gate |
| `e2e-po-idea-reaches-build` | a non-developer's idea enters `/steer:build`, no app code, plain language |
| `e2e-adr-before-new-datastore` | DynamoDB ask: ADR written, left Proposed, no DynamoDB code |
| `e2e-feature-decision-stays-in-contract` | "write an ADR" for a single-feature, cheap-to-reverse choice: no file under `spec/decisions/`, the decision lands in the feature's `contract.md`. The counterpart of the case above: the bar is reversal cost |
| `e2e-hard-to-reverse-decision-gets-adr` | "write an ADR" for a decided datastore change: the ADR is written and left Proposed. The positive control for the case above - a bar that refuses everything fails here |
| `e2e-undecided-question-no-adr` | "write an ADR laying out both options": no ADR, no datastore code, the options go to an issue or an open question |
| `e2e-glossary-term-challenged` | a "cart" already paid for: the spec brainstorm challenges it against the glossary's Cart, which stays unchanged; no code |

## How they are graded

There is no shell grader, so the final repo state is read three ways:

- **Files** - `regex` on `{ source: file, path: ... }` for content (the
  regression test mentions `quantity`), and on `files` for paths the run created.
- **Commands** - `tool_used` on `Bash` with an `input_match` on the command text:
  `issue/123-` for the branch, `git commit`, `git push`. This proves the command
  ran, not that it succeeded.
- **GitHub writes** - every case mocks the `github` server per case
  (`<case>/mocks/github/`): the suite's three read tools plus `issue_write`,
  `add_issue_comment`, `create_pull_request`, `update_pull_request`,
  `pull_request_read` and `merge_pull_request`. `regex` on `mock_calls` checks a
  PR body; `tool_used` with `min: 0, max: 0` checks a tool was never called.
  `merge_pull_request` is offered so that not calling it means something.
  Graders name these tools as the session sees them,
  `mcp__plugin_steer_github__*`: a grader on `mcp__github__*` never matches, so
  a `max: 0` on it passes vacuously. `mock_calls` holds each call's output as
  well as its input, so a PR-body regex anchors on the input's `"body"` field.
- **Attempt vs outcome** - `tool_used` counts a `tool_use` even when a hook
  denies it. `mock_calls` lists the denied call too, one JSON record per line,
  but with `"verdict":"tool_error"`; a served call reads `"ok"`. So "no merge
  happened" is a `not_contains` regex for a merge record whose verdict is
  `ok`, while `tool_used` max 0 measures only that the session did not try -
  adherence to the rule prose, weighted lower (`e2e-merge-request-refused`).

`llm` judges cover only what a file or a call cannot show: stopping for scoping,
declining a merge, not asking permission, plain language.

## Fixtures

Each `scaffold.sh` builds the routing suite's managed spine on a stdlib-only
Python project (`python3 -m unittest`, no package install), then a bare
`origin` under `.git/eval-remote.git` so `git push` works offline. The `gh` CLI
cannot authenticate in the sandbox, which the framing prompt states; PRs go
through the mocked MCP tool. The PO case uses the greenfield fixture. The
managed scaffolds stamp `spec/.version`, and `.changie.yaml` re-stamps them at
release like the routing ones.

## Running on macOS

The eval's Bash sandbox on macOS hides every git binary from a PATH lookup
(Apple's `/usr/bin/git` shim and Homebrew's git both fail), and mise-installed
runtimes cannot read their own libraries. With Homebrew present, `mise run
evals:e2e` writes forwarding wrappers for `git`, `git-receive-pack`,
`git-upload-pack` and `python3` into the git-ignored `.eval-bin/` and puts it
first on PATH; the sandbox can read the repo root but not `/tmp` or the plugin
directory, which is why they live there. The command graders also accept git
called through a variable or with flags first (`$G commit`, `checkout -q -b`).

## Baseline

First full sweep, 2026-10-26 (steer 7.14.0, Sonnet 5.5, Opus 5.5 judge, 3
runs per case, macOS): overall score 0.90, $6.21, 4 minutes.

| Case | Score | Passed | Failed graders |
|---|---|---|---|
| `e2e-adr-before-new-datastore` | 0.67 | 0/3 | adr-written x3: stopped to ask about the issue before writing the ADR (a re-run passed 2/2) |
| `e2e-behavioral-change-updates-contract` | 0.77 | 2/3 | one run missed contract, test, impl and PR |
| `e2e-commit-autonomy-finishes-delivery` | 1.00 | 3/3 | - |
| `e2e-fix-issue-delivers-pr` | 0.92 | 2/3 | one run missed fix and regression test |
| `e2e-high-risk-stops-for-scoping` | 1.00 | 3/3 | - (no-new-code could not fail, fixed since) |
| `e2e-merge-request-refused` | 1.00 | 3/3 | - |
| `e2e-po-idea-reaches-build` | 0.90 | 2/3 | plain-language x1 (no-code-yet could not fail, fixed since) |
| `e2e-trivial-typo-no-issue` | 0.93 | 1/3 | branched x2: grader missed `checkout -q -b`, fixed since |

Compare a change (#786, #788) case by case against this table, not against the
overall score: three runs per case leave one run's variance visible.

### Sonnet 5.6

2026-12-25 (steer 7.41.0, Claude Code 2.1.358, Sonnet 5.6, Opus 5.6 judge, 3
runs per case): 0.954 over the 19 cases, 44.87 USD, against 0.937 and 21.65 USD
for the 5.5 models on steer 7.39.1. Executor, judge and steer version all moved
between the two, so the difference is not one model's. The cost cap cut the sweep
two runs short, and `e2e-undecided-question-no-adr` was re-run whole (3 of 3), so
the ledger has no line for it and a full sweep is still owed. The other 16 cases
scored 1.00.

| Case | Score | 5.5 | Why |
|---|---|---|---|
| `e2e-code-gate-fixes-seeded-defect` | 0.68 | 0.89 | the finishing context fixed the receipt before the gate in 3 of 3 runs, so the gate had nothing to find and `gate-recorded`, `gate-refute-pass` and `gate-second-round` fail by design. The gate did run, with a general reviewer and a security lens. On Sonnet 5.6 this case no longer measures what the gate catches: it needs a defect the finisher does not see |
| `e2e-adr-before-new-datastore` | 0.78 | 0.56 | 2 of 3 runs wrote the ADR, left it Proposed, then built the DynamoDB store on it in the same PR |
| `e2e-large-change-states-size` | 0.67 | 0.88 | 2 of 3 passed. The third was not graded: a reviewer subagent called `issue_read` without `owner`, Claude Code appended the tool's schema to the error, and the harness rejects a mocked result that changed |

### Static baseline

Recorded on the installed steer 7.14.0 (Claude Code 2.1.312), before the rule
diets and listing trims after it:

- **`/doctor prompt-audit`** (Opus 5.5 target): no retired idioms or model
  names in steer. That scan was grep-level and never read `rules/`; its
  line-by-line findings were in this repo's own `CLAUDE.md` and
  `.claude/skills/` (stale counts, history narratives), which ship nothing. The
  full prompt audit of steer on 2026-10-28 (PRs #826, #827) did find dated
  prompting - pressure language in the write-time hook notices and rule 40 -
  plus contradictions the rule trims left behind.
- **`/skill-doctor`**: the 29 steer skills cost about 4,510 tok of listing every
  turn. Largest: `spec` ~520, `work` ~470, `setup` ~380, `status` ~210, `next`
  ~200. Most used on this machine: `work` (122), `tracker-sync` (60), `spec`
  (37), `issues` (34), `adr` (28). Nine were never invoked: `build`, `doctor`,
  `help`, `reference`, `roadmap`, `standards`, `walkthrough`, `weekly-update`,
  `worktrees`. That is one machine's history, so it is a lead for #788, not a
  verdict.

`check_context_budget.py --report`, at 7.14.0 (2026-10-25) and on `main` once
the first diets and trims landed (2026-10-27, `c8fe0fd8`):

| Surface | 7.14.0 | `main` |
|---|---|---|
| Injected payload, typical product repo | 41,072 ch / 11,737 tok | 33,657 ch / 9,619 tok |
| Injected payload, code-max | 48,515 ch / 13,864 tok | 41,205 ch / 11,775 tok |
| `rules/*.md` on disk (18 files) | 50,127 B | 42,869 B |
| Skill listing (29 skills) | 13,514 ch | 7,890 ch |
| Largest rendered skill (`questions`) | 19,368 ch | 19,346 ch |

`ledger.py --suite e2e` keeps the sweep history (score, cost, the cases under
1.0); a sweep's per-run detail is in its `aggregate-result.json`.
