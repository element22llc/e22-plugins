# `/steer-work` - the four subcommands in full

Read this file before executing a subcommand. The guardrails, preconditions,
authorization scope, delivery mode, closing-ref rule, completion semantics,
branch naming, concurrency rules, and the recommended-next-actions block stay in
`SKILL.md` and govern all four.

## Subcommands (distinct, idempotent)

**`resume` and `finish` also take a PR number**, so a PR of yours that was sent
back has a way in whether or not it has an issue. `gh pr view <N> --json
headRefName,title,body,closingIssuesReferences` answers only for a PR. One that
closes an issue, or whose branch names one (`issue/<n>-...`, `hotfix/<n>-...`),
is that issue: carry on with its number. Any other is its own work record (rule
`36-issue-first`): fetch and switch to its branch, take the intent from its title
and body, and skip every step that reads or writes an issue or a work marker.
When it was sent back - changes requested, red CI, a conflict - its reviews,
inline comments and failing checks are the work: address each point, or answer
why not.

- **`start #N`** - resolve + validate the issue (actionable? readiness met for
  its kind per `ISSUE-WORKFLOW.md`?); detect a conflicting claim or branch;
  **claim** it (`claim` - self-assign the invoking GitHub user + set
  `steer:claimed-by` - then `update-state` -> `in-progress`);
  **(pr-flow)** create or reuse the branch - a new one **from the freshly
  fetched default branch** (`git fetch origin <default>`, then
  `git switch -c <branch> origin/<default>`), never from whatever is checked
  out: a branch cut from another work branch silently stacks on it. Base it on
  another work branch only when this issue needs that PR's unmerged code; then
  fetch it and cut from `origin/<that branch>` as `/steer-reference stacks`
  section 6 says - its PR targets that branch, names the dependency in its
  description, and joins a native stack where `gh stack` can link it. When the
  dev batches fixes into one merge, branch from the default branch as usual
  and open the PR with `--base batch/<slug>` - a sibling, not a stack - and
  **write the local work marker**
  `spec/.work/<branch>.md` (slashes -> underscores) in the format `WORK-MARKER.md`
  defines (section "Marker format"), so
  the end-of-turn Stop-hook reconciliation recognizes the branch as
  issue-governed - **in solo-trunk, skip both: stay on `main`, no marker**;
  **(pr-flow) a new branch for work an open PR of yours already carries** -
  one you authored whose head is an `issue/<N>-` branch or that closes #N
  (`gh pr list --author @me --state open --json
  number,headRefName,closingIssuesReferences,url`), other than the PR this
  branch stacks on or a `batch/` PR - leaves that PR to rot: reusing its branch
  stays the default, and when you cut a new one anyway, propose closing it with
  a comment pointing at the new branch (and its PR once open); close it (`gh pr
  close <n> --comment "<pointer>"`) only on a yes, and in a `queue` or
  `drive` worker or an unattended run, report it on the card instead;
  prune the markers of closed issues (`WORK-MARKER.md` -> Removal); under
  Orca, link the issue to the workspace (Orca workspace links, below) and nest
  a new branch's workspace under its base branch's (Orca base workspace,
  below); load
  linked specs (`steer:spec-path`, acceptance criteria) - a `draft` intent is
  enough to build on once it holds no open `impact: blocking` question gated at
  `implementation` or earlier (the readiness check above; its `Status:` clears
  no gate, so read `## Open questions` yourself), so never stop to ask for its
  approval (rule `30-spec`);
  **pick up the
  questions this slice settles** - each open `impact: non-blocking` question in
  the feature's `## Open questions` gated at `required_before: implementation`
  is a decision the build makes: build the option it names (else the simplest)
  and keep the list for `finish` (a *blocking* one already fails readiness,
  above); **check prior
  learnings** - grep the `spec/learnings/` frontmatter (`area:`, `symptoms:`,
  `applies_when:`) for terms from the issue and the paths you expect to touch,
  with `if [ -d spec/learnings ]; then grep -rlE --include='*.md' '<terms>' spec/learnings; fi`
  (never a bare `*.md` glob, which zsh aborts on when nothing matches), and
  read only the files that match (no directory, nothing to do);
  **classify the change** (rule `80-change-class`, the heavier class when
  arguable) - High-risk runs the plan gate in [`reviewed.md`](reviewed.md)
  even without `--reviewed`; **estimate the size**, stating one line before
  any code: `Size estimate: small`, or `Size estimate: large - <slices>` for
  a change likely to add 1,000 source lines or more (tests, lockfiles, prose
  and generated files aside, as `finish`'s `size` line counts). On large,
  propose one sub-issue per vertical slice (rule `85-practices`) through
  `/steer-work issues decompose #N`, each then its own `start`; creating
  them waits for a yes like any issue. Declined, or nobody to ask (a `queue`
  or `drive` worker): build it as one PR, and `finish` says why. Begin
  implementation - a defect through [`debug.md`](debug.md), cause before fix.

  **A lagging scaffold - checked after the readiness check, before the claim
  and any branch.** When the issue, as written, touches rule `60-high-risk`'s
  *Deployment & release logic* or *Infrastructure*, or the delivery files steer
  ships (`compose.yaml`, `mise.toml` tasks, a `Dockerfile`,
  `policy/delivery.yml`), Read `spec/.version` and
  `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/.claude-plugin/plugin.json`. The repo lags when its
  stamp is an older major, or the same major and a minor one or more lower.
  Then say so, naming both versions - the current scaffold may already ship
  what the issue asks for - and offer `/steer-setup sync` first. On a yes, stop
  `start` here and run the sync on the default branch, fast-forwarded
  (`git switch <default>`, `git pull --ff-only`) - never a detached
  `origin/<default>`, since sync takes its PR base from the checked-out branch
  name - then re-run `start #N` once that PR merges. Declined, under
  `--hotfix`, or with nobody to ask (a `queue` or `drive` worker): continue and
  note the lag under the PR's *Notes for the reviewer* (in solo-trunk, the
  trunk commit body). No stamp (an `openspec` or unmanaged repo): skip.
- **`resume #N`** - reconstruct context from the issue + recorded `steer:branch` /
  `steer:pull-request` + working tree; reconcile stale markers (e.g. a recorded
  branch that no longer exists, a PR that merged/closed while away) and prune
  the markers of closed issues (`WORK-MARKER.md` -> Removal). **If the
  marker's session list (`WORK-MARKER.md` -> Claude Code sessions) has a head
  session different from the current
  one, surface it as a context source** - offer `claude --resume <id>` to re-enter
  that conversation, and (if present) the transcript located with
  `find "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" -maxdepth 2 -name '<id>.jsonl' 2>/dev/null`. Treat it as a best-effort
  breadcrumb, never authority: the session may be gone or on another machine, so
  fall back cleanly to reconstruction from the issue + tree. Then record the
  current session at the head of the list. Continue from the actual lifecycle
  state.
- **`status #N`** - **read-only**: report state, claimant, branch, PR, blockers,
  spec readiness, outstanding validation, and any marker a closed issue still
  holds. Mutates nothing.
- **`finish #N`** - with `--handoff`, read [`handoff.md`](handoff.md) first:
  it runs each loop below once and leaves a draft. Otherwise run the required
  validation **locally, before any push**:
  the fullest gate `mise tasks` lists (`mise run ci`, else `mise run check`,
  else the repo's lint, typecheck and test tasks), fixed until green. **CI is
  the confirming run, not the iteration loop** - every push to a ready PR re-runs
  the whole pipeline on billed runner minutes, so a fix you could have found
  locally costs a full CI run. **On a ready PR or a trunk push, push once per
  round, not per commit**: a round is the work one message from the dev or one
  review asks for (a red build: below) - each fix committed as you go, the local
  gates green, then one push at the end of that turn. A round that answers a
  review ends with one code-gate round on its commits before that push, unless
  they are Trivial (a later `finish`, below). Never hold commits for
  asks not yet made. A push that cannot wait for the round's end goes to a
  draft (Draft or ready, below); on a ready PR you may not move back to draft,
  push only commits whose local gates are green, once, never a WIP checkpoint.
  A PR `finish` opens is a **draft** (`gh pr
  create --draft`), which the shipped `ci.yml` does not run, unless the code
  gate comes back clean (Draft or ready, below); a push made before the local
  gates are green (a WIP checkpoint, a backup) always goes to a draft, and
  leaves the issue `in-progress`. **Then commit and run the code gate**
  before the first push, unless the change is Trivial (rule
  `80-change-class`, the heavier class when arguable; a `--hotfix` never is).
  Its reviewers are fresh read-only subagents, never this context and never
  `steer-reviewer` (no git); each reads `git diff origin/<base>...HEAD` -
  `<base>` is the branch the PR targets, so on a stacked branch its parent, never
  the parent's own changes - and scores it against the code-gate rubric in
  [`REVIEW-LOOP.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/REVIEW-LOOP.md) section 4,
  handed its absolute path to Read, and the path of the repo's own `REVIEW.md`
  (same section) where the default branch has one: write it out once with `git
  show origin/<default>:REVIEW.md`, to the session scratchpad or a fresh
  `mktemp -d`, never into the repo. Run the gate as these steps, a round at
  a time, writing each step's line before the next step - the lines show
  the gate ran as written, and every reviewer and verifier reports back
  before anything is pushed:

  1. **Spawn the round, in one message.** The **general reviewer** - a fresh
     general-purpose subagent on the session model (in Claude Code
     `subagent_type: general-purpose`, every spawn of the round with no
     `name`: `CONTEXT-HYGIENE.md` -> Leave the spawn unnamed), briefed
     diff-first to about 80 tool
     calls (`REVIEW-LOOP.md` section 6), described `Code gate general
     reviewer round <n>` - plus one `steer-pr-reviewer` per specialist lens
     the diff triggers (section 4; a pricing or charging change is billing,
     the Security lens). `steer-pr-reviewer` is only ever a lens or a
     verifier, never the general reviewer: a round of one reviewer is a
     general reviewer whose diff triggers no lens. Every round spawns the
     same set, its lenses included. First write `Gate round <n>: general
     reviewer + <the lenses, or no lens>`. Under Orca, only
     when the dev asks for a second opinion from another agent, and only in
     a top-level session whose checkout is the Orca workspace (never a
     `queue` worker, which cannot end its turn to be woken), add one Codex
     reviewer to the first round through Orca orchestration: read `orca
     skills get orchestration`, run `orca orchestration worker-start
     --worktree current --agent codex` with the general reviewer's brief as
     its `--spec`, marked read-only since it shares this working tree, and
     end the turn until Orca delivers its `worker_done`. It never replaces a
     gate reviewer; its high findings go through the same refute pass and
     count toward the round.
  2. **Wait for every card.** Change nothing in the tree while a reviewer
     reads it: a defect you notice meanwhile waits for the cards and is fixed
     with them. A reviewer that errors, times out or returns no card is
     retried once; only one that fails twice is `not run: <reviewer>` in the
     record line - never a lens folded into another reviewer, or left out.
  3. **Refute pass.** When any card holds a high finding, spawn the
     verifiers in one message: a `steer-pr-reviewer` per reviewer that raised
     one, described `Refute pass round <n>`, given that reviewer's high
     findings as bare claims (`REVIEW-LOOP.md` section 4 -> Refute pass).
     Agreeing with a finding, or reproducing it yourself with a failing
     input, is not a refute pass: you wrote the code, and the verifier runs
     even when you are sure the finding holds. Write `Refute pass round <n>:
     <k> verifier(s); confirmed <c>, refuted <r>, unsure <u>`, with `<k>`
     at least 1, or `Refute pass round <n>: no high finding`.
  4. **Fix** every confirmed high finding and every medium one
     (`REVIEW-LOOP.md` section 4 -> Severity, with the extra round medium
     fixes get), commit, and get the local gates green.
  5. **Close the round.** Write `Round <n> exit: <reason>`, the first of
     these that holds (`REVIEW-LOOP.md` section 2): `clean` - no confirmed
     high finding, and no medium fix still owed its one extra round;
     `cap of 4`; `count did not drop` - confirmed high findings no fewer
     than the round before; else `next round`, so a round 1 with a fix always
     gets a round 2. No other reason closes the gate - leaving the PR a
     draft is not one. On `next round`, go back to step 1 for round `<n+1>`,
     its reviewers given the refuted findings with their evidence.

  A later `finish` on an open PR runs these steps on the commits since the
  last gate only. Name any high or medium finding left open
  under the PR's *Notes for the reviewer* (in solo-trunk, the trunk commit
  body), unconfirmed high ones as their own list. Each design question with
  the decision taken, and each finding contested, recorded or refuted, with
  its evidence, goes there too, so the human confirms rather than discovers
  and a later review does not raise it again unanswered.
  Every gate run leaves one record line there, clean or not - `Code gate:
  <n> round(s); high: <n> fixed, <n> open; medium: <n> fixed, <n> contested,
  <n> open` (a recorded finding counts as contested), with `refuted: <n>` and
  `not run: <reviewer>` appended when either applies - the gate's report line
  `REVIEW-LOOP.md` section 4 names - placed after the
  `Handed over - not verified` list on a handoff. A skipped gate gets one
  line saying why: `Code gate: skipped - <why>`.
  **Sort each note before anyone is asked** (rule `61-gates` -> Ask only what
  is hard to reverse). A note whose resolution is cheap to reverse - this PR
  or a follow-up issue, a name, a limit, one of two workable designs - is a
  **default taken**: apply your recommended resolution, filing a follow-up
  issue only where rule `36-issue-first`'s bar is met, else resolving it here
  or dropping it, and write the note as `Default taken: <what>, because
  <why>`, saying which. It is record, never a question, in every kind of run.
  An unattended run and a `drive` worker never create an issue: there a
  follow-up that meets the bar stays an open note naming it, not a default,
  and the author's next attended `finish` files it. A note on security or access posture is
  never a default, whatever its severity.
  **Ask the author the rest, don't leave them a note.** When the PR's author
  is in the session - the session is attended and its `gh` user is, or on
  create will be, the PR's author (`gh pr view --json author`); never an
  unattended run (rule `53-autonomous-loops`), a `queue` or `drive` worker, or
  any spawned subagent - put each note that is hard to reverse, or that turns
  on a fact only they have, and each medium fix that is hard to reverse
  (`REVIEW-LOOP.md` section 4 -> Severity), to them before the push, one
  question per note: what it is, its tradeoff, your recommended resolution
  first, `Decide later` last, none pre-selected. In solo-trunk the author is
  the session's human and the ask comes before the trunk commit; under
  `--hotfix` it comes after the push, never holding the fix. These are the
  author's calls on review notes, not rule `61-gates` ratifications. A
  `finish` on an open draft asks the notes already in its PR the same way,
  except those answered `Decide later` in this conversation. An answer that
  changes the code is a fix like any other: commit it, local gates green,
  then one code-gate round on those commits unless they are Trivial; a new
  note from that round is asked the same way once, and any further one stays
  for the reviewer. Record each answer under the note as decided in-session,
  by whom and when; `Decide later` leaves the note as it was, a medium fix
  open; an answer not to apply one names the issue that tracks the finding.
  An open high finding, a flagged drift class or a box left unticked against
  a `drift unticked` line is never offered for a waiver here - it stays for
  the reviewer.
  **Capture what was learned** -
  if the work turned on reasoning that is non-obvious and absent from the final
  code, tests and docs, put it on the first rung of the enforcement ladder that
  can carry it: regression test -> lint rule or hook -> `contract.md` rule ->
  product `CLAUDE.md` pattern -> `/steer-report` for a steer defect -> only then
  `spec/learnings/<slug>.md` from
  `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/spec/learning.md`, updating a matching
  learning over adding one (`/steer-reference traceability` section 3). Writing
  nothing is the normal outcome; whatever is written ships in this delivery.
  **Show a visible UI change** (pr-flow) - once the fixes above are in and
  before the PR body is composed, decide whether the diff changes what a user
  sees in the running app (a page, a layout, a component, a style, an asset;
  a refactor that renders the same screen does not), and say so in one line:
  `Visual change: yes - <screens>` or `Visual change: no`. On a yes, Read
  [`screenshots.md`](screenshots.md) now and run its steps - each changed
  screen before and after, the photograph only, never `qa`'s hunt, which
  stays opt-in. That file owns what the body's *Visual changes* section says
  afterwards, a capture that failed included: the section cannot be written
  for a visible UI change without having run it, and "not attempted" is not
  an outcome. Nobody is asked first, and nothing here holds the push or the
  ready state. On a no, tick *N/A - no visible UI change* yourself. Only
  three runs attempt no capture, and the section then reads, in place of the
  table, exactly `Screenshots: skipped - Trivial change`, `Screenshots:
  skipped - hotfix` or `Screenshots: skipped - handed over`. No other reason
  skips it: a missing browser, Docker or `gh`, a static page or a small diff
  is found out by running the steps, and recorded as they say. An empty
  table with the box unticked is the one state the section never keeps.
  **Check the drift flags** (pr-flow) - compose the whole PR body first, the
  one you will open or update the PR with (Spec delta and *Notes for the
  reviewer* included; on an open PR, start from its live body, so a box
  ticked on GitHub stays ticked), write it to a file, and pass it to the pre-flight
  below as `--body <file>`. It compares the drift boxes the branch's paths
  imply with the boxes ticked in that body and only reports; it never edits
  the body. `drift unticked <box> <path> <count>`: the diff touches a path
  that box names - tick it, unless reading the change shows the class does
  not apply; then leave it unticked and say why under *Notes for the
  reviewer*. `drift confirm <box>`: a ticked box no path implies - keep the
  tick (never untick a box its author set) and ask the reviewer to confirm it
  under *Notes for the reviewer*. Each is the reviewer's to resolve before the
  merge; none makes the PR a draft (Draft or ready, below). `unchecked`: one
  line, carry on; no drift line stops the push. The boxes no path can imply
  (intent, undocumented behavior, security, compliance) stay your judgment.
  After a `parent-merged` line, check again once its merges are in
  (`--base <the against branch> --body <file> drift`): until then the merged
  parent's paths read as this branch's.
  **Pre-flight the base** (pr-flow) - the one procedure for bringing a base
  in, a stack parent's included: commit everything first - it checks the
  committed `HEAD` - then, before the push, run
  `sh "${STEER_PLUGIN_ROOT}/scripts/finish-preflight.sh" --body <file>`
  when the PR targets the default branch, else
  `sh "${STEER_PLUGIN_ROOT}/scripts/finish-preflight.sh" --base <its base> --body <file>`
  (a stack parent, `batch/<slug>`, `prod` for a hotfix). It fetches and pins
  refs under `origin/pull/<n>/`, never touching the branch; a printed ref
  that no longer resolves means pre-flight again. Its `merge` and
  `merge-ours` lines bring the base in, in order,
  each run as `git merge --no-edit <ref>` or, for `merge-ours` (a squash of
  a merged stack parent whose content this branch already holds), `git merge
  --no-edit -s ours <ref>`: merges, never a rebase, so a pushed branch needs
  no force-push and CI runs on the current base; an unpushed branch merges
  the same way, so one prediction covers both. A step that fails or is
  refused (`merge-ours` and `unstack` are not pre-approved) stops the push,
  reported. `clean`: run those lines,
  get the local gates green, and push. An `unstack <N>` line comes first
  when this PR is a layer of native stack `N` whose parent merged and the
  stack holds only the two: run `gh stack unstack <N>` (it pushes nothing),
  then the merges; on a `conflict` it is one of the lines that rule
  governs. `native-stack <N>`: stop before the push and report it, the
  retarget below included - this PR is a native layer behind its
  base, and a merge commit would block the stack from merging
  (`/steer-reference stacks` section 6). After a
  `parent-merged` line the PR targets the `against` branch: a new PR opens on
  it, an open one still on the old parent is retargeted (`gh pr edit --base
  <it>`). `conflict`: run those lines only when every listed path is
  mechanical (a generated file regenerated, a lockfile re-resolved,
  independent additions to one list), as a fix like any other (local gates
  green, then one code-gate round on those commits unless they are Trivial),
  then pre-flight again. Any other conflict, including one met mid-merge
  (`git merge --abort`), stops the push, reported with its paths.
  `parent-closed`: stop before the push and report it - the code this branch
  stacks on was abandoned, the author's call. `unchecked`, or no helper on
  disk: one line saying what went unchecked, and carry on; when the PR or
  its native stack could not be read it prints no merge line (`merges
  withheld`), so push without merging, and a `conflict` it lists stops the
  push.
  **Numbers** - the same run prints `numbers taken <path> <where> <other
  path>` when an ADR or numbered migration this branch adds reuses a number
  already on the default branch (`where` is `origin/<default>`) or in an
  open PR (`#<n>`). On a stacked PR, a path the branch inherited from its
  parent (not added since `origin/<parent>`) is the parent's to fix: report
  it and leave it. Taken on the default branch: an ADR is renumbered (below);
  a migration stops the push, reported with both paths - regenerating it
  (Drizzle's `meta/` journal and snapshot included) is the author's call
  (rule `60-high-risk`). Taken by an open PR: this branch gives way when it
  has no PR yet or `#<n>` is lower than its own PR's number (`gh pr view
  --json number`), and otherwise keeps the number. Giving way, an ADR is
  renumbered; a migration is pushed as it is. A kept number or a pushed
  migration goes under *Notes for the reviewer*, naming `#<n>` - whichever
  merges second renumbers. **Renumbering an ADR** - only one this branch
  adds, never one already on the default branch: take the number after
  the highest ADR on the branch, then bump it until the re-run pre-flight
  prints no `taken` for it; rename the file and update every reference on
  the branch (a `/spec/history/` entry included - it is immutable only once
  merged) and in the PR title and body, and list mentions outside the repo
  (issue comments) under *Notes for the reviewer*. It is a fix like any
  other: commit, local gates green, pre-flight again. Under `--hotfix` a
  `taken` line never stops the push; it goes under *Notes for the reviewer*.
  **Map** - the same run prints `map missing <path>` (a path the root
  `ARCHITECTURE.md` cites that `HEAD` lacks) and `map unmapped <dir>` (a
  top-level, `apps/*` or `packages/*` directory it never names), only for what
  this branch introduced. Update `ARCHITECTURE.md` on the branch - a fix like
  any other - and tick *Architecture/stack drift*. A line that is a URL route,
  not a path, is left and named under *Notes for the reviewer*. `clean`,
  `unchecked` or no helper: carry on; a `map` line never stops the push.
  **Size** - the same run prints `size small|large <lines> <files>`, the
  source lines this branch adds. Write `Size: <lines> added source lines`
  under *Notes for the reviewer*. On `large`, add `- kept whole: <why>` - a
  split declined or never asked, or slices that cannot stand alone. A
  `size` line never stops the push or holds the ready state; `unchecked` or
  no helper: write `Size: unchecked`, carry on.
  **Visual** - the same run compares the files a browser renders that this
  branch changes (markup, components, styles) with the body's *Visual
  changes* section. `visual missing <path> <count>`: such files changed and
  the section holds no image, no ticked *N/A* and no accepted `Screenshots:`
  line - a free-form reason is not one. Resolve it before the push: Read
  [`screenshots.md`](screenshots.md), run it, rewrite the section, then
  check again (`--body <file> visual`). It always resolves, since a capture
  that fails ends in an accepted line. `visual na <path> <count>`: *N/A* is
  ticked though such files changed - keep it only when the change renders
  the same screens, and say so in one line under *Notes for the reviewer*,
  record like the `Screenshots:` line; otherwise capture. `visual empty`: no
  such file changed and the section is blank - tick *N/A*, unless the change
  is visible anyway (an image, copy in a file the check does not read); then
  capture. `visual due <path> <count>`: such files changed and the run was
  given no body - compose it and run the check with `--body <file>`.
  `clean`, `unchecked` or no helper: carry on.
  Then update progress (`update-state` on the managed block + `comment`);
  commit, push, and open-or-update the PR (autonomous - Commit
  autonomy; merge is not yours), writing its **Spec delta** when the branch
  changes a `contract.md` (below), ticking *PO acceptance -> Not yet* and
  naming the intent there when the feature's intent is still `draft` (the PO
  approves before the merge - `/steer-spec approve <id>`, or on the PR - and
  it holds neither the build nor the PR's ready state; in solo-trunk the
  closing commit is the merge, so offer the approval once before it when the
  PO is in the session, rule `61-gates`, and without it commit with `Refs #N`
  and leave the issue at `validate`), and listing each question `start` picked up
  as settled by this change, for its owner to confirm on the running change. A
  dependent branch's PR opens with `--base <parent>` (the `against` branch
  if the parent merged first), then is linked into a native stack
  (`gh stack link`) when the extension is installed and the parent's PR is
  yours, on the default branch and in no stack, and the branch holds no
  merge commit of its own (`/steer-reference stacks` section 6); a parent
  that moved or merged is followed by the pre-flight above, never by a
  cherry-pick, `git branch -f` or a force-push. An
  answer its owner gave in-session is folded now (resolved, with its
  `_Resolution:_`, per `/steer-questions` step 6); otherwise the question stays
  open and the confirmation at review is its answer. Prune the markers of closed
  issues (`WORK-MARKER.md` -> Removal). Record the PR with `link-delivery` - in
  solo-trunk the closing trunk commit is that ref - and, under Orca, link the
  issue and the PR to the workspace (Orca workspace links, below); transition
  the issue to `validate`, and **stop** - on a ready PR, once its CI is watched.
  **Draft or ready.** Open the PR ready (`gh pr create` without `--draft`), or
  ready an existing draft (`gh pr ready`), only when it holds nothing its author
  must read first, across the whole PR and not only the commits a later gate
  re-read: no round of the code gate left a high finding open, confirmed or
  not, nor a medium one - a Trivial change, which skips the gate, qualifies;
  every acceptance criterion it claims to meet was checked in this run, or its
  CI checks it; no design question is left unanswered, nor a follow-up that
  meets the bar left unfiled, under *Notes for the reviewer* (a vetted
  plan, findings already resolved or refuted, a default taken, a note its author answered
  in-session, the `Code gate:`, `Size:` and `Screenshots:` lines are record, not
  reading); and no question awaits its owner's confirmation. **A drift class
  never makes a draft**, flagged or left unticked with its reason: it is the
  reviewer's to resolve before the merge, and a draft waits for its author
  instead. Anything else
  stays a draft: its author reads it and marks it ready, which starts CI
  (`ready_for_review`) and makes that run theirs. A later `finish` that comes
  back clean readies its draft.
  **Reviewer.** A ready PR nobody was asked to review is in no one's queue:
  `/steer-work review` lists only the PRs that asked for you. When `gh pr view
  <n> --json reviewRequests,reviews` shows neither a request nor a review, end
  the report, after the CI watch, with one question to the author (Ask the
  author, above, says when they are here): who should review it? Run `gh pr
  edit <n> --add-reviewer <login>` on the answer; never pick one yourself. Skip
  the question once it was answered in this conversation, or when `gh repo view
  --json assignableUsers` lists only the author. With no author to ask, report
  `no reviewer requested`.
  **Auto-merge.** A Trivial PR (rule `80-change-class`) you just opened ready
  or readied gets `sh "${STEER_PLUGIN_ROOT}/scripts/auto-merge.sh" arm <n>`,
  so the approval it still needs merges it once its checks pass. On `armed`,
  append `Auto-merge is on: approving this PR merges it once its checks pass.`
  to its body (`gh pr edit --body-file`). `not armed: <reason>` is not a
  failure: report the reason in one line and leave the merge to the reviewer.
  Arm nothing else - a Behavioral or High-risk PR, a draft, a hotfix, a PR with
  a drift class flagged or left unticked with its reason - and
  never by another route: `gh pr merge --auto` merges on the spot when nothing
  is pending. Before pushing a commit that makes an armed PR more than
  Trivial, or ticking a drift box on it, run `auto-merge.sh disarm <n>` and
  drop that line. A ready PR goes back to draft only when you
  readied it earlier in this conversation (opened it ready, or ran `gh pr
  ready` yourself - not a spawned worker's PR, and not one you cannot point to
  that step for), no review has been submitted on it since, and you must push
  before the round is done - work you cannot keep local, never the
  exploratory push for a CI-only failure (below), which needs the run: `gh pr
  ready --undo` before that push; when the round ends, push its last commits,
  then `gh pr ready` only on the conditions above, else it stays a draft for
  its author. An
  unattended run (rule `53-autonomous-loops`) always opens a draft. A PR
  `finish` opened or readied, and a push to one already ready, starts CI: watch
  that run to conclusion (`gh pr checks --watch`) - after `gh pr ready`, wait
  until `gh pr checks` lists the new run's checks as pending, since the draft's
  skipped ones show first. What decides is each check the base branch requires -
  `ci`, unless the repo added one - and it must read `pass`: a `skipping` `ci`
  ran nothing, though `gh pr checks` counts it as green. Any other job holds
  nothing: `docs-pdf` and `dependabot-auto-merge` read `skipping` on every PR a
  person opens, and a failed `advisory` is reported, not waited on. The first
  push of
  the new `issue/<n>` branch sets the upstream - `git push -u origin <branch>` -
  or it fails with `no upstream branch`; later pushes are a plain `git push`. **In solo-trunk,
  there is no PR: commit straight to `main` with a `Closes #N` trailer (see
  Closing ref if the tracker lives elsewhere; `Refs #N` while the feature's
  intent is still `draft`, above) and watch
  CI on the trunk push** (`gh run watch`) the same way - the closed issue, not a
  merged PR, is the terminal evidence. On a red build - a ready PR's run, picked
  up by `resume #N`, or the trunk push -
  diagnose and fix it as part of the same unit of work ([`debug.md`](debug.md)):
  reproduce the failure locally with the task CI ran, fix everything that run reported, re-run the
  local gates green, then push **once** and re-watch - batch the fixes, never a
  push per attempt. A failure that only reproduces in CI (runner environment,
  secrets, services) is the exception that earns an exploratory push. Repeat
  until checks are green or a remaining failure is
  legitimately non-blocking (and said so). A PR-scoped failure
  is fixed or commented on the PR, **not** filed as a tracker issue - defer to the
  CI-failure triage in `ISSUE-WORKFLOW.md` (only a reproducible default-branch
  failure becomes a `source:ci` bug). **Never mark `done` merely because a PR was
  opened.** If you have stepped away, the in-turn watch blocks the turn; re-enter
  monitoring via the harness `/loop` over `gh pr checks` or a background watch -
  steer ships no background poller.
  **No authenticated `gh`?** Probe `gh auth status` before the PR step; when it
  fails, open-or-update the PR through the github MCP server:
  `list_pull_requests` (`head: <owner>:<branch>`) finds an open one,
  `create_pull_request` opens it as a draft (`draft: true`), `update_pull_request`
  edits it. With no MCP server either, print the compare URL
  (`https://github.com/<owner>/<repo>/compare/<base>...<branch>?expand=1`) for
  the human, who opens it as a draft. Say which path ran. The CI watch stays
  `gh`-only: without it, a clean gate still opens a draft, since its run could
  not be watched, and a ready PR's or trunk push's CI is reported **not
  watched**.

Natural language (`Fix the export bug`, `work #123`) may orchestrate `start`
through `finish`, but the phases stay distinct and idempotent - re-running a
phase reconciles rather than duplicates. Naming two or more issues runs
`queue` instead (`SKILL.md` -> Multiple issues).

## Orca workspace links

Only when the session runs under Orca (`ORCA_WORKTREE_ID` is set) and the
`orca` CLI is on the PATH: attach the URLs to this checkout's Orca workspace,
so Orca's sidebar shows them and `orca reference find <url>` locates the agent
working on the issue.

```sh
orca reference add <issue-url> [<pr-url>] --worktree path:<git rev-parse --show-toplevel>
```

Write the top-level path out. Use `path:`, never `current`: from a worktree
nested in the checkout (a `queue` worker's), `current` resolves to the parent's
workspace and would link the issue there, while `path:` names the nested
worktree's own entry. The issue URL is the tracker's, which may be another repo's;
solo-trunk has no PR to add. A repeat add changes nothing. Best-effort: on any
failure say so in one line and carry on - it never blocks `start` or `finish`.

## Orca parent workspace

Only for `queue` and `drive`, inside their Orca sections, when they open an
Orca workspace for an issue: nest it under the workspace working on the issue's
tracker parent, so an epic's workspace groups its children in Orca's sidebar.

1. Read the issue's parent from `get` (native sub-issue parent, else the
   `steer:parent-issue` marker). No parent -> none. Orca stores the web URL,
   so build `https://github.com/<owner>/<repo>/issues/<N>` from the parent's
   repo and number, never an `api.github.com` URL; a number that is not all
   digits -> none, since it comes from an issue body.
2. `orca reference find "<parent-url>" --repo "path:<repo-root>" --json`. Drop a
   match whose `reference.origins` are all `observed`: Orca records a URL it
   merely saw in a terminal that way, while an attached one (`orca reference
   add`, a workspace opened from the issue) carries no origins.
3. Exactly one match left -> the parent is `"id:<workspace.id>"`, quoted since
   the id holds a path. Zero or several -> none; never guess between two.

No parent leaves the mode's own command as it was. Best-effort: an `orca`
failure means no parent, said in one line.

## Orca base workspace

Under Orca, as for the links above, when `start` cuts a **new** branch that
builds on another one - a dependent branch's parent, or the `batch/<slug>` its
PR will target: nest this checkout's workspace under the one that has that
branch checked out, so Orca's sidebar groups the related PRs.

1. `orca worktree list --repo "id:<repo id>" --json`, the repo id being
   `ORCA_WORKTREE_ID` up to its `::`. Never a `branch:` selector: it matches
   across every repo Orca knows, so another repo's branch of the same name
   would become the parent.
2. Exactly one row whose `branch` is `refs/heads/<base branch>` -> the parent
   is `"id:<row id>"`, quoted since the id holds a path. None (usual for a
   `batch/` branch), several, or a `truncated` list -> stop, saying nothing.
3. Set it, on one line:

```sh
orca worktree set --worktree path:<git rev-parse --show-toplevel> --parent-worktree "id:<row id>" --json
```

Lineage is sidebar metadata: it moves no branch and sets no PR base. It
replaces a parent the workspace already had, the branch it builds on being the
closer relation, and it runs once - never on a reused branch or a `resume`, so
a parent the dev sets afterwards stays. Best-effort: an `orca` failure is said
in one line and never blocks `start`.

## Spec delta - derived, never staged

When the branch changes any `spec/features/<id>/contract.md`, fill the PR
template's `## Spec delta` section from the diff itself - there is no staged
delta file. Per changed contract, compare the `### R-NNN` headings and blocks on
the base (`git show <base>:<path>`) against the branch:

- **Added** - an ID only the branch has.
- **Modified** - an ID on both sides whose heading or block changed (a dropped
  `(derived ...)` marker counts: confirming as-built behavior is a change).
- **Removed** - an ID only the base has. Each one needs a `Reason:` line (why the
  behavior goes) and a `Migration:` line (what callers or users do instead, or
  `none` and why) - ask the dev rather than invent either.

Write one line per ID, `R-003 - <short name>`. An edit to plain unnumbered
bullets is listed as `Unnumbered rules changed` - never mint IDs to describe
it. In solo-trunk there is no PR body; put the same block in the trunk commit
body. When updating an open PR, recompute the block from the current diff
rather than appending to it.
