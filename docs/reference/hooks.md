# Hooks reference

`steer`'s hooks are POSIX-`sh` scripts under `plugins/steer/hooks/`, wired in
`hooks.json`. They inject the always-on rules and gate risky actions. All hook
commands are invoked with an explicit `sh` prefix, so the executable bit is
irrelevant (marketplace install does not `chmod`). No `jq` dependency. Their
fixture suite lives under `tests/hooks/` in the plugin repo (`mise run
hooktests`), outside the directory an install copies. Every hook a session
waits for declares an explicit `timeout` in `hooks.json`, so a slow hook cannot
stall a session. The one async hook, `check-changes-requested.sh`, declares none,
because Claude Code does not enforce it there; the script cuts off its own network
call. One carve-out is not steer's to set:

!!! warning "A plugin cannot raise the `SessionEnd` budget"
    `SessionEnd` hooks share a **1.5-second** budget, and *"Timeouts set on
    plugin-provided hooks don't raise the budget"* - only a timeout in a user's
    own settings file does, to at most 60s. The `"timeout": 60` steer declares on
    its `SessionEnd` registration is therefore **inert**, and a hook cancelled at
    the budget has its output discarded and its work unfinished. That is why the
    `SessionEnd` teardown below runs **detached**: the hook returns at once and
    the stop finishes after the session has gone. `WorktreeRemove` is
    unaffected - it takes the ordinary command-hook timeout, so its 60s is real -
    but it fires only for a worktree a `WorktreeCreate` hook created.
    ([upstream reference](https://docs.claude.com/en/docs/claude-code/hooks.md))

!!! danger "Hook scripts must check out as LF - a CRLF copy breaks all of them at once"
    Every hook here is a POSIX `sh` script, and **a CRLF shell script does not
    warn, it fails to parse**: the shell reads the trailing `\r` as part of the
    token, so `steer_repo_root() {` becomes
    `syntax error near unexpected token $'{\r'` and the script never runs. Because
    the hooks share `hooks/lib/*.sh`, one CRLF checkout takes out the whole set
    simultaneously - this was the v5.0.0 fault. The plugin therefore ships a
    `.gitattributes` pinning `* text=auto eol=lf`, so the bundled scripts check
    out as LF regardless of the host's `core.autocrlf` (the Git for Windows
    default is `true`). If you see every hook broken at once, run
    [`/steer:setup doctor`](skills.md) - its **section 0 plugin-integrity check** greps the
    installed `hooks/` and `scripts/` for CR before anything else and reports it
    as an install fault rather than a missing prerequisite. See
    [Windows setup -> Line endings](../getting-started/windows-setup.md#line-endings).

!!! warning "Hooks are a Claude Code lifecycle feature - don't assume they ran"
    Everything below hangs off Claude Code's hook lifecycle (`SessionStart`,
    `PreToolUse`, `PostToolUse`, `Stop`, plus the lifecycle events `CwdChanged`,
    `SessionEnd` and `WorktreeRemove`). Note what each tier actually does: the
    `SessionStart` hook **injects** the rules (and one session check, `check-worktree-trust`, also **writes** - it marks this worktree's path trusted in mise's local trust store); most `PreToolUse` checks are
    **advisory nudges** that let the write proceed (the two dimensions of
    `check-write-nudges`, the issue-create contract guard in `check-bash-actions`);
    `check-version-pins` and the merge gate in `check-bash-actions` issue a hard `deny`, and the trunk-push and
    stacked-PR gates in `check-bash-actions` surface a permission **ask** (the
    human can approve and continue); the `PostToolUse` formatter runs **after** a write and
    only reformats it. On surfaces where hooks don't fire - **the Desktop *Chat* tab and
    claude.ai web chat** - none of this runs, so load the rules manually with
    `/steer:standards` and lean on human review. See
    [Surfaces without hooks](#surfaces-without-hooks) below and
    [Known limitations](known-limitations.md).

```mermaid
flowchart TD
    subgraph SessionStart
      inject[inject-standards.sh x N parts<br/>injects rules/*.md, each part under the 10k-char cap]
      checks[session-checks.sh<br/>orchestrates the seven session checks]
      orient[orient-session.sh]
      cr[check-changes-requested.sh<br/>async, session start does not wait]
      checks --> drift[check-template-drift.sh]
      checks --> oq[check-open-questions.sh]
      checks --> unmanaged[check-unmanaged-repo.sh]
      checks --> faults[surface-faults.sh]
      checks --> grad[check-graduation.sh]
      checks --> wt[check-worktree-trust.sh]
      checks --> orphans[check-worktree-orphans.sh]
    end
    subgraph PreToolUse
      pins[check-version-pins.sh]
      wn[check-write-nudges.sh<br/>spec/scaffold + issue-first]
      ba[check-bash-actions.sh<br/>merge + trunk-push + stacked-PR gates + issue-create guard]
    end
    subgraph PostToolUse
      fmt[format-on-write.sh<br/>format the just-written file]
      cd[check-comment-density.sh<br/>comment-density notice]
    end
    subgraph Stop
      reconcile[reconcile-issue-first.sh]
    end
    subgraph Lifecycle
      cwd[CwdChanged<br/>check-worktree-trust.sh]
      send[SessionEnd<br/>on-session-end.sh]
      wtr[WorktreeRemove<br/>on-worktree-remove.sh]
    end
```

## SessionStart

Since the session-checks consolidation, `hooks.json` registers **four**
`SessionStart` scripts: the rule injection (one command per part), one
`session-checks.sh` orchestrator, the orientation hook, and
`check-changes-requested.sh`, which runs async because it reads the network.
The other session checks are no longer
registered individually - `session-checks.sh` runs them in the order below,
failure-isolated (a crashing check never blocks the rest) and always exiting
`0`; each check keeps its own contract (read the payload from stdin, print a
notice or nothing) and stays individually testable.

| Hook | Matcher | Role |
| --- | --- | --- |
| `inject-standards.sh` | `startup\|resume\|clear\|compact\|fork` | Delivers `rules/*.md` (lexical order) into session context **in parts**: Claude Code caps one hook command's stdout at 10,000 characters and silently replaces anything longer with an "Output too large" pointer, so `hooks.json` registers the script N times (`inject-standards.sh <k> <N>`), every invocation computes the same deterministic partition of the eligible rules and emits only part *k* - each under the cap, arriving as its own SessionStart block in any order (the headers say so; the numeric rule prefixes give the sequence). Because any part can be the first one the model reads, every part after the first opens with a one-line **Route first** instruction: the router rule sits in part 1, and a session that read another part first skipped its skill about one time in ten in measured runs, never when part 1 came first. The same line exempts a plain question that no skill listing names, which is answered directly. An unused part emits nothing, and the headers count only the parts that carry rules: five filled parts of six registered read `part 1/5`, and a ruleset that fits one part gets the plain banner, so no agent goes looking for an empty part. If the eligible rules do not fit the registered parts, whole rules are dropped from the tail and the last part carries an in-band `RULESET INCOMPLETE` notice naming them; `check_context_budget.py` runs every part of every profile pre-merge and fails on any drop or any part over the cap. It is **not** once-per-session: there is no guard, and `compact` can fire repeatedly within one session - deliberately, since a compaction can drop the injected rules and re-injecting is what puts them back. A rule carrying a first-line `<!-- steer:inject-when=... -->` marker is injected only when its scope applies - `code-project` for the code-loop rules (a git work tree, or any code/config marker within `maxdepth 2`), issue-first on GitHub-tracked repos, the OpenSpec backend where `openspec/` carries a structural marker, the org pack's stack and commands rules where `policy/org.yml` says `pack: e22` (which an absent file also means), its infra-stack rule where that **and** IaC hold (`has-iac&org-e22`), and autonomous loops only where `policy/automation.yml` declares `loops: true` - and the marker line is stripped. In **knowledge-work mode** (a confidently non-code folder - the typical Cowork product-owner case), it injects only the lean always-on PO core and **skips every `inject-when`-marked rule** (see [Knowledge-work mode](known-limitations.md)). In a repo that declares **advisory mode** (`STEER_MODE=advisory` in `.claude/settings.local.json`), it injects that core plus only the rules whose marker names `advisory` (`04-code-comments`, `40-testing`, `80-change-class`, `85-practices`), under a guest banner - `35-tracker`, `45-delivery` and `50-done` stay out even in a git work tree (see [Advisory mode](known-limitations.md#advisory-mode-standards-without-adoption)). Fail-soft: if its rules directory is missing it still emits a fallback banner (the hook always exits `0`, so the notice reaches the session) and records a self-fault for `/steer:report`. **Host-aware** (`steer_hook_host` in `lib/json.sh`): when Copilot Chat in VS Code or the Copilot CLI runs this `hooks.json` directly - recognised from its payload shape alone (snake_case `SessionStart` with `hook_event_name` and `timestamp`, no `permission_mode`; VS Code adds `model`, the CLI does not), since the Copilot CLI hook variant that used to declare itself with `STEER_HOOK_TARGET` retired with hook parity - part 1 emits the **whole** eligible ruleset as **one JSON object** carrying `hookSpecificOutput.additionalContext` (the key VS Code reads) plus a top-level `additionalContext` (the one the Copilot CLI reads), encoded losslessly by `steer_json_string`, and every other part stays silent, because Copilot has no per-command cap but keeps only the *last* hook's context. In code mode, when the repo's `.github/copilot-instructions.md` is byte-identical to the plugin's `templates/github/copilot-instructions.md`, it injects only the eligible rules whose heading that file lacks (the path-scoped ones, such as the infra rule), under a one-line notice: Copilot already loads that file, so injecting the rest would double the ruleset. This is incidental, not a parity promise: hook enforcement is guaranteed on Claude Code only. A Claude Code payload (`permission_mode`) or any unrecognised shape keeps the raw parted output. **Codex** registers the same N parts from `hooks/codex-hooks.json` (only this hook - the gates read Claude tool payloads and stay off Codex), each with `additionalContextLimit: 0` so Codex passes the full part to the model instead of spilling anything over ~2,500 tokens to a file, and exports `CLAUDE_PLUGIN_ROOT` from Codex's `PLUGIN_ROOT` when the host has not set it. |
| `session-checks.sh` | `startup\|resume\|clear\|fork` | Consolidated orchestrator for the seven session checks below (one `hooks.json` registration; five of them were once registered individually, and `check-worktree-trust.sh` and `check-worktree-orphans.sh` were added inside the roster). Captures the SessionStart payload once and re-feeds it to each check unchanged, in registration order; failure-isolated; always exits `0`. Contains no check logic of its own. Its combined output, like `orient-session.sh`'s, is raw text on Claude Code and one JSON envelope on a Copilot host (`steer_emit_context` in `lib/json.sh`). |
| `check-template-drift.sh` | via `session-checks.sh` | Warns when the materialized spine/scaffold lags the plugin templates - diffs the `##`/`###` headings of each instantiated spec file (`PRODUCTIONIZATION.md`, `BUILD-STATUS.md`, feature `intent.md`/`contract.md`) against the current bundled template and names any section the template adds that the file lacks. Headings carrying `<!-- steer:placeholder -->` (the seed `### Q-001 - ...` open-question block) are skipped, since those are rewritten or deleted as a feature is specced - matching `check-open-questions.sh`, which ignores the same marker - so a correctly-completed file is never falsely flagged. Resolves the work-tree root from the session `cwd`, so it still finds drift when Claude Code starts in a subdirectory (e.g. `apps/web`). |
| `check-open-questions.sh` | via `session-checks.sh` | Surfaces unresolved spec open questions as **one summary line** split by gate - *block work now* vs *block a later transition* (each question's `required_before:` gate against the feature's cleared Status, via `lib/lifecycle.sh`), *non-blocking*, *malformed* (a `Q-NNN` block missing `status`/`impact`), and questions still in the **retired `- [ ]` format** - then names at most the **three most urgent** questions by id, title, file, owner, and age (blocking-now first, then stale, then oldest), and ends with one remedy: `/steer:setup sync` when bare checkboxes remain (its migration converts them), triage in `/steer:spec questions` when most are unowned, `/steer:spec questions bundle` when most are the PO's. Never a line per file or per question, so a large backlog does not repeat in full every session. Parsing lives in `lib/questions.sh`, shared with the legacy-checkbox converter so both see the same scope; only `status: open` and `status: investigating` count, and `<!-- steer:placeholder -->` seeds are skipped. It **escalates stale ones** - an un-promoted question open more than 14 days if blocking, or 60 if non-blocking (14 once its feature is `live`), aged from its `created:` date or one whole-file `git blame` when absent. The escalation fires on every tracker, but its **promotion advice is tracker-aware**: the `owners:`-map auto-assign and the filed `spec-question` issue are GitHub Issues operations, so on any other tracker (Jira, Linear, `none-yet`, none declared) the notice names the manual path - open the work item in the declared tracker, then write its ref into the question's `tracker:` field. Resolution is fail-open via `steer_tracker_is_github`, so an ambiguous polyrepo member keeps the GitHub wording. It also warns when a **retired `spec/SPEC-QUESTIONS.md`** is still present; `/steer:spec questions` heals it as a hard gate before its sweep. |
| `check-unmanaged-repo.sh` | via `session-checks.sh` | On a repo whose spine is not yet `managed`, prints a compact plain-language **onboarding card** (a `foreign` spine gets a shorter adopt offer instead, and a `damaged` one a repair notice - so creating `/spec` swaps the message rather than clearing it; only a complete, version-stamped spine is silent): the user can just say what they want - think an idea through (`/steer:spec` **lite mode**, works with no bootstrap), build an app (`/steer:build`, non-technical owner), or set the repo up (**`/steer:setup`** - the one front door; it detects the repo state and routes to `/steer:setup init` for a greenfield repo or `/steer:setup adopt` for substantial existing code). Feature *code* still requires the bootstrap first - spec-only work is the one sanctioned exception. An **OpenSpec repo** (`openspec/` with a structural marker) short-circuits all of this and gets a short OpenSpec orientation instead - see the spine-state table below. Silent in a repo that declared advisory mode. Resolves the work-tree root from the session `cwd` in the hook payload, so it anchors correctly from a subdirectory. |
| `surface-faults.sh` | via `session-checks.sh` | Raises any *unreported* steer self-faults recorded by other hooks (via `lib/report-fault.sh`) into session context, once each, so `/steer:report` can file them upstream. Silent when there are none and inside the plugin's own tree. |
| `check-graduation.sh` | via `session-checks.sh` | Only in **solo-trunk** mode: when a local graduation signal is present (a `prod`/`production` branch, a deploy workflow, or an `infra/` tree that is not a polyrepo member clone - detected by the shared `lib/graduation.sh`, the same detector the `check-bash-actions.sh` trunk-push gate uses), nudges the owner to either graduate to PR flow via `/steer:setup protect` or, when the repo deliberately stays single-dev on trunk, record a graduation waiver via `/steer:setup protect waive` - and notes that trunk pushes are gated until one of the two happens. Offline (the collaborator-count signal is left to `/steer:audit`/`/steer:setup protect`); silent in pr-flow, with no signal, once graduated, or when a waiver (`<!-- steer:graduation=waived -->` in `CLAUDE.md`) is recorded - the shared detector reports no signals for a waived repo. |
| `check-worktree-trust.sh` | via `session-checks.sh` | Only in a **linked worktree**: inherits the primary checkout's `mise trust` so `mise run ...` works there immediately. `mise trust` is path-based, so a new worktree is untrusted and the whole scaffolded dev loop fails on *trust* rather than on the task - triggered by the scaffold's own `[env] _.source = "scripts/worktree-env.sh"`, which mise refuses to load untrusted. Inheriting grants nothing new: mise keys trust by **path**, not by content, so the primary checkout already trusts every future edit of that config. It never *creates* trust: an **untrusted** primary checkout means the repo was never set up (it names `mise trust && mise install`), and a primary checkout with **no mise config at all** means the worktree's branch introduced one, so no prior decision exists anywhere (it names `mise trust` here) - either way it changes nothing and leaves the call to the user. It also reports `mise trust` itself failing, and confirms when it did inherit the trust. Silent in a plain checkout (gated before `mise` is ever invoked), outside any work tree, without mise on `PATH`, when the worktree is already trusted, and when it has no mise config. |
| `check-worktree-orphans.sh` | via `session-checks.sh` | Only in the **primary checkout**, and only once Claude Code worktrees were used there (a `.claude/worktrees` dir) and the repo has a compose file: names the Compose stacks that deleted worktrees left behind - this repo's worktree projects whose directory is gone, or whose volumes remain after their containers were removed - and points to `/steer:setup worktrees`, which removes them only on a yes. Claude Code removes the worktrees it creates without raising `WorktreeRemove`, so this is what catches their volumes. Report-only: it never removes anything. Silent without `docker` on `PATH` or when it cannot answer, when nothing is orphaned, and when `STEER_NO_WORKTREE_TEARDOWN` is set. |
| `orient-session.sh` | `startup\|resume\|clear\|compact\|fork` | Two audiences. In a **non-code knowledge-work folder** (no git work tree) it emits a one-time, plain-language confirmation that the lean standards are loaded and that the user can just describe what they want - gated to `source: startup` so it does not re-greet after a `/clear`, resume or compaction. Otherwise, on a fully managed spine only: if an in-progress PO build exists (a `spec/BUILD-STATUS.md` with an open handoff gate), steers deterministically back into `/steer:build` to resume from its current step; once the build is handed off (every gate box checked) it falls back to reminding the model to surface the "describe what you want in plain language" affordance - so a non-technical user need not know skill names. Also emits a short **polyrepo topology note** in a repo carrying `spec/workspace.yml` (workspace host) or `spec/PRODUCT.md` (member), role-specific - this hook is the sole *automatic* delivery path for the topology, which is deliberately not an always-on rule (`/steer:reference polyrepo` is the on-demand path). The topology note is emitted **before** the PO-build branch, which exits early, so a workspace or member with an open handoff gate still receives it; and it carries the same `startup|resume|clear|compact|fork` matcher as the ruleset it substitutes for, so a `/clear`, a resume or auto-compaction does not silently drop it. Silent on unmanaged/foreign/damaged spines (owned by `check-unmanaged-repo.sh`). |
| `check-changes-requested.sh` | `startup\|resume` (async) | In Claude Code, in a managed or OpenSpec spine whose tracker is GitHub, with `gh` on `PATH`: when the session's GitHub user has open PRs in this repo with changes requested, adds one line with their count and first five numbers, pointing to `/steer:work drive`. It asks GitHub live, with one `gh pr list --author @me --search review:changes_requested` that it cuts off after 5 seconds. Registered with `"async": true`, so session start never waits for it: Claude gets the line on the first turn after the hook finishes, and a prompt sent at once is answered without it. A `claude -p` run can end before the hook does, and then has no line. Nothing is printed when `gh` fails (no auth, no network), times out or returns anything but PR numbers. Read-only on GitHub, and it keeps nothing locally. |

## SubagentStart

| Hook | Role |
| --- | --- |
| `inject-subagent-digest.sh` | Hands a spawned subagent the ~2 KB **digest** of the standards that bind it. A subagent does not inherit the session's SessionStart context - the Agent tool starts a fresh conversation - so without this a `general-purpose` subagent editing code during `/steer:work` ran with none of the scope, testing, secrets or gate rules, and `steer-reviewer` audited a slice against standards nobody handed it. The context-hygiene standard steers heavy work *to* subagents, so that was not a marginal share of steer-governed work. **A digest, not the ruleset:** the full payload runs to tens of thousands of characters and would be paid per spawn, defeating the point of delegating for a fresh window; the digest carries only what governs a bounded piece of work (stay in scope, report what you find, read `ARCHITECTURE.md` first when the repo has one, follow local patterns, test what you change, keep shell commands on the auto-mode allowlist, no secrets, never merge or deploy) and names `rules/` for anything more specific. Emitted as `hookSpecificOutput.additionalContext`, the only output this event honours - it cannot block a spawn. **The script is the safety boundary, and the registration has no matcher:** only `general-purpose` and `steer:steer-reviewer` get the digest. `Explore` and `Plan` read and propose, pay nothing today, and are deliberately excluded, and so is `steer-pr-reviewer`, whose own body carries the read-only discipline and the command shape. The one other case is an **in-process agent-team teammate**: it lives in the lead's process, so it gets no SessionStart ruleset, and SubagentStart reports its *name* as `agent_type`, never its type, so no type matcher can reach it. The script recognises it by its `agent_id`, `a<name>-<hex>` where a subagent's is `a<hex>`. That shape is undocumented, so if it changes a teammate falls back to no digest and the set never widens. A split-pane teammate is a separate session and gets the full ruleset instead. Fail-open: a missing digest file or an empty payload is silence, never a failed spawn. A hook test caps the digest at 2,048 bytes, so it cannot quietly grow back into the ruleset. |

## PreToolUse

| Hook | Matcher | Role |
| --- | --- | --- |
| `check-version-pins.sh` | `Write\|Edit\|MultiEdit\|NotebookEdit` | Enforces the **EOL floor** in `policy/versions.yml` (deterministic, no network, no `jq`): a pin below `minimum_supported` or in the `denied` list is denied; anything at or above the floor is silent. It is a floor, not a chooser - there is no advisory "behind the target" tier; **what** to pin (current stable) is decided live per the versioning rule (`/steer:reference conventions`). A scheduled workflow (`version-policy-refresh.yml`) keeps the floor current by opening a human-reviewed PR when it falls behind upstream end-of-life - the only place endoflife.date is consulted. A deliberately older pin (deploy-target parity, vendor LTS) bypasses the deny by appending `# steer:allow-pin <reason>` on the same line, the reason saying what the pin waits for (legacy alias: `# pin-ok:`); the marker exempts that line only, as in the CI scanner. It also reads the write payloads of the Copilot CLI and VS Code, judging each file of a multi-file patch on its own path ([Copilot support](../concepts/copilot-support.md#gate-hooks-on-copilot)). |
| `check-write-nudges.sh` | `Write\|Edit\|MultiEdit\|NotebookEdit` | The two write-path advisory nudges (not gates) in one process - they share the same matcher, root resolution, and path classification, so they run as one hook. **Spec/scaffold dimension:** the **spine** reminder fires once per session+repo when code is about to be written before a `/spec` spine exists; the **scaffold** reminder is sticky - it re-fires on each new feature file while the repo has no root `mise.toml` (dedups per file, self-clears once a `mise.toml` lands or the spine is managed). **Issue-first dimension:** a one-per-session reminder to work issue-first for **[High-risk](../concepts/sdlc.md#change-classification) work and the six value cases** (the message names both the cases and the carve-out: a Trivial change, an untracked fix, spec, docs and lockfiles let the PR be the work record), only in GitHub-tracked repos - it fires on the first implementation-class write and cannot know whether an issue exists, or which class the change is: it names the rule and lets the agent judge. In solo-trunk mode (the `steer:delivery-mode=solo-trunk` marker in `CLAUDE.md`) it still nudges - issue-first holds - but rewords to "close the issue from the trunk commit," not "open a PR / branch." Stays silent on the `/steer:setup sync` plugin-maintenance branch (`feat/sync`), whose scaffold reconciliation is structural, not feature work - unless the write is app source, which sync must not touch. Non-blocking - the write always proceeds; when both dimensions are due on one write their messages are emitted together. Silent in a repo that declares advisory mode (`STEER_MODE=advisory`), and on writes under the root `spikes/` (`/steer:work spike`'s git-ignored, throwaway code). |
| `check-bash-actions.sh` | `Bash\|mcp__.*([Ii]ssue\|merge_pull_request).*` | The four Bash-path checks in one process (this is the hottest PreToolUse path - every Bash call matches, so a payload naming no `gh`, no `git` with `push` and no MCP tool exits before any parsing). **Merge gate** (Bash + MCP): a hard **deny**, every time and in every repo, on `gh pr merge` (also `gh pr -R <repo> merge`, a `gh` called by path, and one wrapped in `sh -c`, `eval` or a `$(...)`), `gh stack merge` (also as `gh extension exec stack merge`), a `gh api` merge (`PUT .../pulls/<n>/merge` or `.../merge-async`, the `mergePullRequest` / `enablePullRequestAutoMerge` mutations) and any MCP `*merge_pull_request` tool - the merge is never promptable, so a direct ask does not authorize it. Local `git merge`, a `gh pr merge` or `gh stack merge` whose only argument is `-h`/`--help` (redirections and a pipe allowed, a real merge chained after it still denied), quoted prose that mentions a merge (a `--body`, a `-m`), comments and heredoc bodies stay silent; an unterminated quote fails closed. A command over 512 KiB, one holding a U+0001 byte, or one the parser fails on is matched raw instead, with quotes, backslashes, newlines and `=` opened to spaces, so quoted prose counts there too: a hook that outlasts its timeout lets the command run. **Trunk-push graduation gate** (Bash only): in a **solo-trunk** repo that shows a local graduation signal (a deploy workflow, an `infra/` tree, or a `prod`/`production` branch - the shared `lib/graduation.sh` detector), a Bash `git push` (also past git global options such as `-c k=v` or `--no-pager`; a quoted mention does not count) surfaces as a permission **ask** naming `/steer:setup protect` (graduate) and `/steer:setup protect waive` (record that single-dev trunk is deliberate) - never a hard deny, so the human can approve the push and keep working. The ask fires **once per session+repo**; repeat pushes in the same session downgrade to a non-blocking reminder (still not silent), so an autonomous run is not stalled on every push. Silent everywhere else: pr-flow repos (branch pushes are autonomous; the server-side merge review is the gate), signal-free solo-trunk repos (trunk autonomy holds), solo-trunk repos with a recorded graduation waiver (the shared detector honours the `steer:graduation=waived` marker), non-push commands, and anything outside a work tree. The gate judges **the repo being pushed**: a `git -C <dir> push` resolves its root from `<dir>` (`steer_action_root`), not from the session `cwd`, so a nested work tree is never judged by its parent's delivery mode. **Stacked-PR gate** (Bash only): a `gh pr create` or `gh pr edit` whose `--base`/`-B` is a work branch, or a `gh stack submit` / `gh stack link` (each creates or extends a native stack), surfaces a permission **ask** - on every such command, since each stacked PR is its own dependency claim (rule 45: branch off the default branch; stack only on a PR whose unmerged code the change needs). An unattended run cannot answer it, so a loop stops instead of growing a chain. Silent when the base is the default branch (`origin/HEAD`, else `main`), a long-lived integration or environment branch (`prod`, `production`, `staging`, `develop`, `release/*`, `batch/*`), or the head is the default branch (the `/steer:work promote` PR), and outside a work tree. **Issue-create contract guard** (Bash + MCP): a one-per-session advisory nudge, only in GitHub-tracked repos, when an agent opens an issue with a **raw create** that bypasses the machine-readable contract - `gh issue create`, `gh api ... POST .../issues`, a `gh api graphql` `createIssue` mutation, or an MCP create-issue tool (including the hosted GitHub MCP's renamed `issue_write` method; sub-issue linkers like `add_sub_issue`/`sub_issue_write` are excluded - they attach a relationship to an existing issue and carry no body). Points at `/steer:tracker-sync create`, which renders the steer markers, the derived `source:*` label, the GitHub Issue Type, and native relationship edges (with find-before-create dedup). Stays silent when the payload already carries `steer:` markers (the contract-render path) and in the plugin's own source repo. The complementary after-the-fact recovery path is `/steer:work issues reconcile --all`, which flags contract-less issues. |

## PostToolUse

| Hook | Matcher | Role |
| --- | --- | --- |
| `format-on-write.sh` | `Write\|Edit\|MultiEdit` | Formats the **single file** a write just touched with the repo's **own** formatter, removing the formatting-only CI round-trip. Strictly opt-in: it runs only when the repo has declared a formatter this hook knows - a root `biome.json`/`biome.jsonc` (biome, for `.ts`/`.tsx`/`.js`/`.jsx`/`.mjs`/`.cjs`/`.json`/`.jsonc`/`.css`) or a root `pyproject.toml` (ruff, for `.py`) - and the formatter binary is already on `PATH`. No config, an unknown extension, or a missing binary -> silent no-op; it never installs a tool, introduces a formatter, or sweeps the tree. Best-effort and always exits `0` (a formatter error on mid-refactor, unparseable code never fails the hook), and the write has already happened, so there is no decision to influence. Exempt in the plugin's own source repo, whose pre-commit owns formatting. Not ported to Copilot - it rewrites the file rather than returning anything the model reads, so there is nothing for a Copilot envelope to carry. |
| `check-comment-density.sh` | `Write\|Edit\|MultiEdit` | Makes the **Code comments** rule (`04-code-comments.md`) visible at the moment it is broken: reads the just-written file from disk (files under 20 non-blank lines are exempt) and, from **a fifth** of its non-blank lines up, emits an advisory `additionalContext` carrying the ratio, **once per file per session**. **Advisory only** - there is no decision and no block: on `PostToolUse` the write has already landed, so a `block` tier bought loudness rather than enforcement, and the PR review is the wall. (It had one, above a third, re-firing while the file stayed over; it retired with the runtime style tiers in 6.5, and with it the escape hatch that had to parse every comment syntax correctly - [#576](https://github.com/element22llc/e22-plugins/issues/576).) A file-level **`steer:allow-comments <reason>`** in a `#`, `//` or `--` comment silences the notice; the reason is required, so a bare marker suppresses nothing (unlike the per-line `# steer:allow-pin`, density is a property of the whole file, and there is no legacy alias). Counts only a line's leading marker - `#` for shell/Python/TOML/YAML/Dockerfile/HCL, `//` and block-comment bodies for the C-family and TypeScript/JavaScript, `--` for SQL/Lua - so a `#` inside a string never counts; Markdown, JSON, HTML and unknown types are skipped, and so is `dependabot.yml`, whose per-stack blocks are commented-out code by necessity. A **shebang** and a **linter/type-checker directive** (`# shellcheck`, `# noqa`, `# type:`, `# ruff:`, `// eslint-disable`, `// biome-ignore`, `// @ts-expect-error`, ...) are machine-read instructions rather than prose, so they count toward the line total but not as comments. On the Copilot CLI it reads the path from `tool_input.path` and adds the top-level `additionalContext` that CLI reads; an `apply_patch` write carries no path, so it stays silent. Markers live in `TMPDIR`; the hook always exits `0` and is exempt in the plugin's own source repo. |

## Stop

| Hook | Role |
| --- | --- |
| `reconcile-issue-first.sh` | End-of-turn reconciliation of issue-first bookkeeping - it surfaces implementation-affecting changes left at end of turn on a branch with no issue reference, restating that **[High-risk](../concepts/sdlc.md#change-classification) work and the six value cases** need an issue while everything else lets the PR be the work record. Like the write nudge it reads paths, not change class. In solo-trunk mode it skips the branch-name check (`main` is expected) and rewords its advisory to "reference the issue in the trunk commit" rather than steering to an `issue/<N>` branch - issue-first still holds. Exempts the `/steer:setup sync` branch (`feat/sync`) the same way the point-of-action nudge does - silent unless app source also changed. Caps its per-file path-classification scan (fail-soft - nothing governed found by the cap -> silent), so a huge first-turn dirty tree cannot approach the 30s `Stop` timeout. |

## Lifecycle events

Three registrations that are not gates and not context injection: they run
because the harness has told steer that something in the session's *environment*
changed. **None of the three carries decision control**, so none of them can
block what it observes - a session ending, a worktree being removed, a directory
change. `SessionEnd` and `WorktreeRemove` discard their JSON output fields;
`CwdChanged` does not - it discards only `continue`.

What they can *report* differs:

| Event | On `exit 2` | JSON output | So |
| --- | --- | --- | --- |
| `SessionEnd` | Shows stderr to the user | Discarded | A channel exists; a teardown is not worth interrupting a shutdown for, so steer exits `0` |
| `WorktreeRemove` | Failures are logged in debug mode only | Discarded | Genuinely no user-facing channel |
| `CwdChanged` | Shows stderr to the user | `systemMessage` is honoured - shown as a brief terminal notification **in interactive sessions**; it does not reach the SDK message stream | Channels exist; steer's notices go to **stdout**, which on this event goes to the debug log - see the trust-hook row below |

| Hook | Event | Role |
| --- | --- | --- |
| `check-worktree-trust.sh` | `CwdChanged` | The same script the `SessionStart` roster runs, registered a second time. At `SessionStart` it can only cover a session that *started* in a worktree; any move of the session's working directory into a worktree fires no `SessionStart`, so the trust step was silently skipped there - upstream's example is Claude running `cd`, and the `EnterWorktree` tool is the worktree-specific form. (Scoped deliberately: a subagent with `isolation: worktree` does **not** move the *session's* cwd, so it is not covered by this registration.) Re-running is free: the first `cd` into a worktree inherits the trust and every later one finds it already trusted and exits before changing anything; a plain checkout never reaches `mise` at all. Deliberately **not** `WorktreeCreate`, which looks like the precise event but runs *before* the worktree exists on disk - and `mise trust -C <dir>` refuses a directory that is not there yet. **Caveat on this registration:** the `mise trust` side effect works on both paths, but the script writes its human-facing notices to **stdout**, and `CwdChanged` is not one of the four events whose stdout the harness surfaces - so mid-session they land in the debug log. Surfacing them is an open change, not shipped. |
| `on-session-end.sh` | `SessionEnd` (`logout\|prompt_input_exit\|other`) | Only in a **linked worktree**: attempts that worktree's `docker:down` (`ws:docker:down` in a workspace root) to stop its containers and free its ports when the session really ends. The stop runs **detached** in its own process session (see the 1.5s budget above): the hook returns at once and the containers stop a few seconds after the session exits. It is skipped while another Claude Code session still has its working directory in that worktree (a plain terminal does not count). **Volumes are kept** - a session ending is not the worktree ending, and the dev may still be in that checkout from a plain terminal. Never matches `clear` or `resume`: those continue the same working session, which is why the rules are re-injected for them. Silent in a plain checkout, without a compose file, without `mise`/`docker` on `PATH`, in a repo that pruned the `docker:*` tasks, and when `STEER_NO_WORKTREE_TEARDOWN` is set to any non-empty value. |
| `on-worktree-remove.sh` | `WorktreeRemove` | **Fires only for a worktree a `WorktreeCreate` hook created** - never for the ones Claude Code creates and removes itself (`claude --worktree`, `EnterWorktree`, `isolation: worktree`), whose leftovers `check-worktree-orphans.sh` reports instead. Kept for repos where another tool's `WorktreeCreate` hook makes the worktrees. The **full** teardown - `docker:clean` (down + volumes + orphans, `ws:docker:clean` in a workspace root) - because the checkout itself is about to be deleted and its per-worktree volumes become unreachable regardless. Acts on the payload's `worktree_path`, never on `cwd`: the tree being removed is often not where the session is sitting. `WorktreeRemove` carries no decision control, so the hook cannot stop the removal or report a problem; it exits `0` whatever happens - steer is not the gate, least of all on someone else's cleanup. Same gating and same opt-out as `on-session-end.sh`. |

The two teardown modes automate the cleanup rule `47-worktree-services` asks
for, rather than requesting it: stop
what is running when a session ends, remove the data only when the thing that
owned it is being deleted. Both share `hooks/lib/worktree-lifecycle.sh`. Neither half is a
guarantee: the `SessionEnd` stop runs detached after a hook the harness can
cancel or kill, and `WorktreeRemove` never fires for the worktrees Claude Code
makes - so the rules still ask the agent to stop what it started.

No worktree tool tells steer a worktree is being deleted - not Claude Code, not
Orca, Conductor or `git worktree remove`. The primary checkout's
`check-worktree-orphans.sh` reports the stacks they leave, and `/steer:setup
worktrees` installs a tool's own teardown hook where one exists and sweeps the
stacks already orphaned.

## Status band mod (`register.tsx`)

`hooks.json` also names one hooks module under `modules`: a Claude Code
[mod](https://code.claude.com/docs/en/plugins/mods/overview), the only hook code
here that is not `sh`. It writes nothing and enforces nothing - a press only
fills the prompt, never submits it - and every gate above stays a shell hook,
because a mod does not run everywhere they do.

| Hook | Role |
| --- | --- |
| `session.start`, `turn.complete`, `classic.CwdChanged` | Runs `scripts/workspace-snapshot.sh --brief` in the session's directory (the new one after a change) and keeps one summary line: delivery mode, the main product language (`lang: <code>` from the `CLAUDE.md` `<!-- steer:product-language=<code> -->` marker, or **set language** where none is declared - a press opens a language selector in the pane whose choices fill an ask to change it, never submit), feature and draft counts, open questions, Proposed ADRs, work claims, unfiled steer faults - steer state only, nothing the status line already shows (branch, cwd, model, context). Where the spine is `unmanaged` or `foreign` it shows only an **advisory mode** button, and while the repo declares advisory mode (the brief's `mode=advisory`) only `advisory` and **leave advisory** - each press fills `/steer:setup advisory` or `/steer:setup advisory off`, never submits. |
| `ui.render` on `AbovePrompt` | Draws that line, dim, above the prompt, each count a button that opens the pane on that section; the fault count fills a plain-language ask that Claude routes to `/steer:report` (a model-only skill, so the slash command itself would not run). Steps aside while a survey shows; where Claude Code lets the person collapse the band, collapsing it hides the line. |
| `ui.render` on the `steer` `Pane` | Runs `workspace-snapshot.sh --items` while open and lists the items behind each count: features and status, open questions blocking-first, Proposed ADRs, claimed issues and branches. Each row's button fills the prompt with the owning command (`/steer:spec <feature>`, `/steer:spec adr accept <n>`, `/steer:work resume #<n>`, `/steer:spec questions [bundle]`, `/steer:status feature <id>`) and closes the pane. |
| `command.run` on `steer_snapshot` | `/steer_snapshot` prints the full workspace snapshot at once, with no Claude turn, even mid-turn. |

Where it runs: the band draws in the terminal and the Desktop Code tab, on
Claude Code v2.1.287 or later. The Claude Code VS Code extension, `claude -p`
and cloud sessions run the command but draw nothing. GitHub Copilot (CLI and
VS Code) loads no mods, so neither the band nor the command exists there (see
[GitHub Copilot support](../concepts/copilot-support.md#surfaces-at-a-glance));
the command is named `steer_snapshot`, not `steer-snapshot`, so it never reads
as a Copilot `/steer-<skill>`. Older versions skip the module, and
an organization that sets `allowManagedModsOnly` refuses it (steer installs from
a GitHub marketplace, so it counts as a user's mod); in both cases every shell
hook keeps running. `claude plugin validate plugins/steer` lists what it hooks
and calls, and `mise run modtests` runs `hooks/tests/register.test.tsx` against
the engine.

## Shared input extraction (`lib/json.sh`)

The `PreToolUse`/`Stop` hooks read their JSON payload from stdin through one
shared helper, `hooks/lib/json.sh` - deterministic, dependency-free, and with
**no `jq` requirement** (it uses `jq` only as a fast path when present, and falls
back to a narrow POSIX `grep`/`sed` extractor otherwise). A jq that is on `PATH`
but fails to run takes the fallback too; the per-call hooks probe for it once per
run, since a mise `jq` shim costs tens of milliseconds per spawn. The two paths
agree on the same contract:

- A field resolves to `tool_input.<name>` in preference to a top-level `.<name>`,
  so a same-named field elsewhere in the payload cannot be mistaken for the tool's
  real argument (e.g. the `file_path` a `Write` is about).
- Within that scope the **first** match wins, so a repeated key buried in a later
  `content` value cannot shadow the real field, and escaped quotes/backslashes in
  values are tolerated.
- An ASCII `\uXXXX` escape is decoded, so `\u0067h pr merge` reaches the merge gate
  as `gh pr merge`. The fallback leaves a non-ASCII escape as written.

This is best-effort extraction for the exact PreToolUse shapes - not a general
JSON parser - and every consuming hook is fail-open, so an unparseable payload
degrades to a missed nudge, never a wrongful block.

## Which repo a hook is judging (`lib/repo-root.sh`)

Hooks receive the session `cwd`, but the thing being acted on is not always in
the same repository. When a git repo is **nested inside another work tree** - a
vendored or gitignored clone, a `tools/` checkout, a polyrepo member cloned
inside its workspace - an upward `.git` walk from `cwd` stops at the *outer*
repo while the tool writes to, or pushes from, the *inner* one. Every marker read
off that root (delivery mode, profile, graduation signals, tracker) then
describes the wrong repository.

`steer_action_root <cwd> [action_path]` resolves from the **acted-on path**
instead, falling back to `cwd`'s root when there is none:

- editor writes pass `tool_input.file_path` / `.notebook_path`
  (`check-write-nudges`, `check-version-pins`, `format-on-write`,
  `check-comment-density`);
- the trunk-push gate passes the `-C <dir>` target of the git command
  (`steer_git_c_target`, used by `check-bash-actions`), unquoted - a quoted
  `-C "my repo"` names the same directory as a bare one.

Once the root is known, a hook that classifies the written file
(`check-write-nudges`, `check-version-pins`) classifies its path **relative to
that root**. An ancestor directory outside the repo never decides the class: a
worktree under `.claude/worktrees/` is not `spec`, and a clone under some `docs/`
is not documentation.

A path that does not exist yet resolves via its nearest existing ancestor, so a
`Write` creating a new file - or a new directory - is attributed to the repo that
will contain it. No path, an unresolvable path, or a path outside any work tree
all fall back to `cwd`, leaving the single-repo case (the overwhelmingly common
one) exactly as it was.

There is no equivalent handling for `cd <dir> && git push`: only `-C` states its
target in the command line. That case still resolves from `cwd`.

`steer_primary_worktree <root>` answers a different question: which checkout a
**relative marker path** should be resolved against. A linked worktree
(`.claude/worktrees/<name>`) is a different work-tree root than the checkout the
marker was written in, so a relative path resolved against it silently points
somewhere else. It returns `<root>` unchanged for a primary checkout and the
primary's root for a linked worktree, reading the `gitdir:` pointer out of the
worktree's `.git` **file** rather than shelling out to `git` (this file is sourced
on the PreToolUse hot path). Anything it cannot read with certainty - an
unparseable `.git`, a relative `gitdir:`, a `--separate-git-dir` layout - returns
`<root>` unchanged. Two consumers: `steer_workspace_root` (below) anchors relative
marker paths with it, and `check-worktree-trust.sh` uses it as the linked-worktree
**detector** - a returned root that differs from the session's root *is* the signal
that this checkout is a linked worktree.

## Is this repo spine-managed, and is the spine intact (`lib/spine.sh`)

Three hooks need to know whether the repo in front of them has a steer-managed
`/spec` spine before they say anything: `check-unmanaged-repo.sh` (the bootstrap
nudge), `orient-session.sh` (the `SessionStart` orientation line) and
`check-write-nudges.sh`. They all get the answer from one helper,
`hooks/lib/spine.sh` - also sourced by the bundled `scripts/scan-spine-state.sh`
and `scripts/workspace-snapshot.sh`, which is how the skills that need the state
(`/steer:setup`, `/steer:setup sync`, `/steer:next`, ...) reach it: a skill dot-sourcing
this file directly cannot pre-approve the call, and `check_skill_helper_sourcing`
now fails the build on it. Its only dependency is `lib/repo-root.sh`, so it stays
usable on the hook hot path.

`steer_spine_state <repo_root>` prints exactly one of six words. Four describe
a native `spec/` spine:

| State | Means | Consequence |
| --- | --- | --- |
| `unmanaged` | no `spec/` directory | nudge toward `/steer:setup`, which routes to `/steer:setup init` / `/steer:setup adopt` |
| `foreign` | `spec/` exists but no `spec/.version` | not a recognized steer spine - a shorter `/steer:setup adopt` offer instead of the full card, **not** silence |
| `damaged` | `spec/.version` present, a required artifact missing | nudge toward repair / `/steer:setup sync` |
| `managed` | `spec/.version` + every required artifact present | silent |

Two further states cover an **OpenSpec repo**, and they are tested **first**,
before the `spec/` ladder above - such a repo may have no `spec/` directory at
all, which the ladder would read as `unmanaged` and answer with the greenfield
bootstrap card, pushing an init that would lay a competing `spec/features/**`
spine beside `openspec/`:

| State | Means | Consequence |
| --- | --- | --- |
| `openspec` | an `openspec/` spine **and** `openspec/steer/tracker.md` | silent - unless pre-fold artifacts linger in `spec/`, which points at `/steer:setup sync` |
| `openspec-setup` | an `openspec/` spine, steer's side not laid down yet | short OpenSpec orientation naming `/steer:setup`; never the greenfield card or the `foreign` adopt offer |

The OpenSpec test is `openspec/project.md`, `openspec/specs/` or
`openspec/changes/` - a bare `openspec/` directory is not enough, mirroring this
helper's refusal to read a bare `spec/` as a spine. Making these **states**
rather than a bypass in front of one caller is what keeps `/steer:setup doctor`,
`/steer:setup sync` and `/steer:audit` answering the same question the same way.

### Where the steer artifacts live

OpenSpec models none of an ADR log, a tracker declaration, an app guide or a
learnings log, so steer keeps all four - on an OpenSpec repo, under
`openspec/steer/`:

| Artifact | Native repo | OpenSpec repo |
| --- | --- | --- |
| ADRs | `spec/decisions/` | `openspec/steer/decisions/` |
| Tracker declaration | `spec/tracker.md` | `openspec/steer/tracker.md` |
| App guide | `spec/app/` | `openspec/steer/app/` |
| Learnings | `spec/learnings/` | `openspec/steer/learnings/` |

The `steer/` segment is deliberate: `openspec/` is written by a third-party CLI
(`openspec update` regenerates `openspec/AGENTS.md` wholesale; `archive`
relocates whole change directories), so a flat `openspec/decisions/` would be one
upstream release away from a collision. Learnings are written by skills only and no hook reads them. For the other three, both paths resolve through
`steer_tracker_file` / `steer_decisions_dir` / `steer_app_docs_dir` in
`hooks/lib/scope.sh` - the single definition every hook and script reads, so
nothing can disagree about which file declares the tracker. `steer_tracker_rel`
gives the repo-relative form the nudges name in their user-facing text, so a
message never points at a path the repo does not have. Repos on the pre-fold
shape are carried across by the `MIGRATIONS.md` ledger entry that `/steer:setup sync`
applies.

The app guide matters here for a reason that is not cosmetic:
`scan-capabilities.sh` reports `app-knowledge-docs` from that path and
`/steer:setup sync` **repairs** an absent capability by creating the file - left
pointing at `spec/app/`, sync would recreate a stray `spec/` on the repo that
just moved out of it.

Two things about that classification are load-bearing:

- **`spec/.version`, not `spec/`, is the ownership marker.** A bare `spec/`
  directory proves nothing - an empty folder, or a foreign OpenAPI `spec/`, would
  otherwise silence the bootstrap nudges in a repo that was never bootstrapped.
- **A polyrepo member's spine is partial by design.** Product-level artifacts live
  once in the workspace repo, so a member (detected by `spec/PRODUCT.md`) is checked
  against `STEER_SPINE_REQUIRED_MEMBER` - just the pointer - instead of the full
  `STEER_SPINE_REQUIRED`. Without that split every member would report `damaged` and
  `/steer:setup sync` would "repair" it by reinstalling the very product-level files the
  topology exists to de-duplicate, recreating the split-brain spine.

The **action history is deliberately absent from `STEER_SPINE_REQUIRED`**. It is a
directory (`spec/history/`) whose legacy single-file shape is still valid, so it needs
an either-or presence test rather than a file-existence check: a repo that predates
that migration is structurally fine, just older, and reporting `damaged` would fire
the repair nudge on every such repo. A migrated repo has both - the directory plus the
frozen archive - which also passes. The migration itself is carried by the
`MIGRATIONS.md` ledger, not by the spine check.

Version drift - a spine *older* or *newer* than the installed plugin - is
intentionally **not** decided here. `/steer:setup sync` and `/steer:next` own that semver
comparison; this helper answers only the structural question so the always-on hooks
stay fast and dependency-free.

## Which rules apply, and to which repo (`lib/scope.sh`)

Every scope decision a hook makes - which always-on rules to inject, whether the
issue-first nudges apply, which repo a tracker write belongs to - comes from
`hooks/lib/scope.sh`. It is sourced by every `SessionStart` and `PreToolUse` hook,
so it stays POSIX `sh` with no `jq` and no network.

`steer_inject_when_ok <token> <root>` is the entry point for rule scoping: a rule
whose first line is `<!-- steer:inject-when=<token> -->` is injected only when the
predicate holds. Tokens compose with `&` for AND, which binds loosest, so every arm must hold -
`12-stack-infra`'s `has-iac&org-e22` is the org pack's IaC stack, delivered only
to an IaC repo that follows the pack. `|` for OR is also supported (the rule
injects when **any** listed predicate holds) - `04-code-comments`, `40-testing`,
`80-change-class` and `85-practices` carry `code-project|advisory`, so they inject in code mode
and in advisory mode. The predicates are
`tracker-github`, `has-infra`, `has-iac`, `has-apps`, `has-compose`,
`has-openspec`, `code-project`, `org-e22`, `automation-optin`, `polyrepo`,
`has-workspace-manifest`, `has-product-pointer` and `advisory`.
**An unknown token fails open (injects)**, so a typo'd marker can never silently
drop a rule from the always-on context. Two tokens deliberately fail
**closed**. `advisory` is false in the predicate, because only the inject loop's
advisory branch admits it. `automation-optin` fails closed because rule `53-autonomous-loops`
governs machinery a repo only has once it declares `policy/automation.yml` with
`loops: true`, so injecting it by default would charge every consumer for a
feature almost none of them run.

Four helpers resolve polyrepo topology:

- `steer_polyrepo_role <root>` - prints `workspace` when `spec/workspace.yml` is
  present, `member` when `spec/PRODUCT.md` is, and nothing in a single repo.
- `steer_workspace_path <root>` - prints the *optional* relative path to a local
  workspace checkout, read from `spec/PRODUCT.md`'s `workspace.path`. It is scoped
  to the `workspace:` block, so an unrelated `path:` elsewhere in the pointer is
  never mistaken for it, and an unresolved `[...]` placeholder counts as absent.
  This is the raw reader; callers wanting a usable checkout use the next one.
- `steer_workspace_root <root>` - the local workspace checkout a member can
  actually read the spine from, or non-zero meaning "use the GitHub gateway". It
  adds the two tests the raw path lacks, both of which were silent failures: a
  relative path is anchored on `steer_primary_worktree` (so it survives a linked
  worktree), and `spec/workspace.yml` must be **present** at the resolved path - a
  directory that merely exists is not a workspace. Without the second test the
  `path: ..` the member template recommends resolved, inside a worktree, to a real
  but empty `.claude/worktrees` directory, which satisfied an existence check and
  made every product-level spec read as absent.
- `steer_tracker_repo <root>` - the tracker's declared `repository:` value. In a
  member this is deliberately **never that member's own repo**, which is why
  closing refs across repos need the qualified `Closes owner/repo#N` form.

A fifth helper, `steer_tracker_is_github`, is the behaviourally largest - it decides
whether the issue-first rules and nudges apply. In a member there is no local
`spec/tracker.md`, so it resolves the workspace's through `steer_workspace_root` -
and when no local checkout is declared it **fails open to inject**. That fail-open is
what turns issue-first on in a polyrepo member (rule `36-issue-first`, plus
`check-write-nudges.sh`, `check-bash-actions.sh` and `reconcile-issue-first.sh`):
the alternative, treating an unreachable tracker as "no tracker", silently
disabled the tracker discipline in exactly the repos where all the code lives.

`steer_work_mode <root>` separates a code project from a **knowledge-work** folder;
in knowledge mode `inject-standards.sh` skips every conditional rule and keeps only
the unmarked always-on core. It returns **`advisory`** first whenever
`steer_declared_mode` reads `STEER_MODE=advisory` from the repo's
`.claude/settings.local.json` - the core plus the rules whose marker names
`advisory` (see [Advisory mode](known-limitations.md#advisory-mode-standards-without-adoption)).

!!! note "`hooks/lib/` is exempt from the docs-impact gate"
    `check_docs_impact.py` does not flag changes under `hooks/lib/`, so the four
    `lib/*.sh` sections above (`json.sh`, `repo-root.sh`, `spine.sh`, `scope.sh`) are
    maintained by hand - a behavioural change to any of them will not be caught by a
    gate. The same applies to the libs this page does not section: `classify.sh`,
    `version-policy.sh`, `graduation.sh`, `lifecycle.sh`, `mise-trust.sh`,
    `questions.sh`, `report-fault.sh`, `worktree-lifecycle.sh` and
    `worktree-orphans.sh`. Update them in the same PR as the change; see
    [Documentation](../contributing/documentation.md).

## Surfaces without hooks

Claude Code (CLI, IDE extensions, Desktop **Code** tab) and **Cowork** run hooks;
the Desktop **Chat** tab and claude.ai web chat do **not**. On those chat-only
surfaces, load the rules manually with `/steer:standards`. See
[Installation](../getting-started/installation.md) and
[Known limitations](known-limitations.md).

Hook enforcement is guaranteed on **Claude Code** only. The plugin used to ship
a parallel `hooks/copilot-hooks.json` for the GitHub Copilot CLI; that variant
retired. Both the Copilot CLI and Copilot Chat in VS Code run this `hooks.json`
directly and so pick the hooks up incidentally - with no parity promise - and the
committed `.github/copilot-instructions.md` stays the reliable standards path
there; see [Copilot support](../concepts/copilot-support.md).
