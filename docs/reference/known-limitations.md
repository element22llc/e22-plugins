# Known limitations

What to know before you rely on `steer`. None of these are bugs - they're the
edges of what the plugin can guarantee, given the surfaces and tools it runs on.
When in doubt, fall back to human review.

## Where hooks fire (Claude Code vs. the chat surfaces)

Plugin hooks are a Claude Code lifecycle feature, and **where they fire depends on
the surface** (validated June 2026). The Claude Desktop app has three tabs -
**Chat**, **Cowork**, and **Code** - and they don't behave the same:

- **Claude Code - the CLI, the IDE extensions (VS Code / JetBrains), and the
  Claude Desktop *Code* tab - runs hooks fully.** The always-on rules inject, the
  `PreToolUse` gates run, skills and MCP work. This is the supported path.
- **Cowork** (the *Cowork* tab) is the one chat-family surface where hooks and
  sub-agents run - Anthropic's docs state *"hooks and sub-agents run only in
  Cowork."* Plugin-scoped `SessionStart` hooks had bugs earlier in 2026 (since
  closed); **reconfirm on your build** before relying on auto-injected rules there.
  Cowork is **best-effort and PO/knowledge-work only** - it's a no-install sandbox
  (see below), so engineering work belongs in Claude Code, not here.
- **The Claude Desktop *Chat* tab and claude.ai web chat do NOT run hooks** - they
  show as grayed out. Plugins install and **skills work**, but the always-on rules
  are **not** auto-injected and the `PreToolUse` gates don't run.

On the no-hooks surfaces (Chat tab, web chat) - and as a fallback anywhere the
rules didn't load - run `/steer:standards` at the start of the session to load the
rules by hand, and rely on human review where the gates would have fired. The
rules are the one that matters: they're what make Claude follow the standards; the
`PreToolUse` spec-first and issue-first nudges are only advisory even when they
*do* fire (see below), so losing them matters less. See
[Installation](../getting-started/installation.md) and the
[Hooks reference](hooks.md).

## Hooks on GitHub Copilot and Codex

steer also installs on the GitHub Copilot CLI and app, Copilot in VS Code and
OpenAI Codex, but **hook enforcement is guaranteed on Claude Code only**. Those
surfaces get the skills and the standards; no gate there is one you can count on:

- **Copilot CLI and the Copilot app** (which runs the CLI runtime) run the
  plugin's `hooks/hooks.json` incidentally. The ruleset injector answers in the
  shape Copilot reads, and the version-pin gate denies a `create`, `edit` or
  `apply_patch` write, but not a notebook edit. The CLI skips the event it does not know
  (`CwdChanged`). The comment-density notice arrives after a `create` or
  `edit` call, not after the `apply_patch` call GPT models write with.
- **Copilot in VS Code** runs `hooks/hooks.json` as-is and ignores matchers, so
  the version-pin gate sees every tool call. It reads VS Code's write payloads
  and denies a below-policy pin, with no parity promise; not run live there.
- **Codex** registers only the rule injector (`hooks/codex-hooks.json`), once
  each user trusts steer's hooks in `/hooks`; no gate runs.
- Neither Copilot surface gets the changes-requested SessionStart line (Claude
  Code only), and neither has the `SessionEnd` event the
  worktree Docker stop runs on.

The committed `.github/copilot-instructions.md` is the reliable standards path
for Copilot. Detail: [GitHub Copilot support](../concepts/copilot-support.md#gate-hooks-on-copilot).

## Skills-only hosts

Some hosts load steer's skills without the rest of the plugin - the Copilot app
on a remote host such as WSL has been seen to ship only `skills/` and `agents/`.
The bundled helper scripts and the shared templates and reference docs the
skills point to are then missing. The router rule tells the agent how to
degrade: it reads a missing reference doc or template from the public repo's
`main` branch (so it can be ahead of the installed release), takes a skill's
no-helper path where one exists (the `tracker-sync` issue-body write does it by
hand under the same fetch-compare-write guard), and otherwise follows the
skill's failure path for that helper. It never runs a script fetched from a
URL. That rule reaches such a host through `.github/copilot-instructions.md`,
so refresh it with `/steer:setup sync` from a full install (Claude Code, or
the Copilot CLI) after a steer update - sync needs the templates the
skills-only host lacks.

## Knowledge-work mode (non-code folders, e.g. Claude Cowork)

When a session opens a folder that is **confidently not a code project** - no git
work tree and no code/config markers nearby - steer injects a **lean,
PO-relevant** ruleset instead of the full engineering manual. This is the typical
**Claude Cowork** case: a product owner opens a connected folder of specs/docs.
In that mode only the **unmarked** rules inject - six of twenty: `00-router`, `03-output`, `05-roles`, `30-spec`, `60-high-risk`
and `61-gates`. Every rule carrying *any* `inject-when` marker is skipped, whichever
token it is: the `code-project` set (`04-code-comments`, `35-tracker`, `40-testing`, `45-delivery`,
`50-done`, `80-change-class`, `85-practices`), the org pack (`10-stack`,
`15-commands`, `12-stack-infra`), the OpenSpec backend, issue-first, the
Compose rule (`47-worktree-services`), and the opt-in loop rule. The skip is **intentional** - it reclaims context budget and
cuts noise - and `orient-session` confirms in plain language that the standards
are active.

One of the injected rules reads as code-specific and is always-on anyway, by
design: **high-risk areas** (`60-high-risk`, which since 6.6 also carries the
secrets standard as a section). Two of the five other surviving rules lean on
it - `05-roles` for the PO guardrails and `30-spec` for what needs an ADR - so
dropping it would break them. Run `mise run rules:preview -- --knowledge` for the authoritative
inject/skip table; the numbers here are from it, not from memory.

The classification is **fail-safe**: a git repo, *any* code/config marker, or any
uncertainty resolves to full `code` mode - steer never silently drops a rule from
a real code project. `/spec` is deliberately not treated as a code marker, since a
knowledge folder is exactly where a spec spine may live. The limitation to know:
in a non-git folder steer cannot detect a code project that carries no on-disk
markers, so a marker-less code checkout opened without git would get the lean set -
add a `mise.toml`/`package.json` (or open it as a git repo) to get full rules.

## Advisory mode (standards without adoption)

Some sessions want the standards but not the adoption: an external review, or
planning against code that is not ours. **Advisory mode** is the third work mode,
and unlike knowledge mode it is **declared, never inferred**: `/steer:setup
advisory` writes `"env": { "STEER_MODE": "advisory" }` into the repo's
`.claude/settings.local.json` (git-ignored, or excluded via `.git/info/exclude`,
so nothing lands in the guest repo's history), and `/steer:setup advisory off`
removes it. The hooks read the file itself, not the `STEER_MODE` env var, so the
switch takes effect at the next session start (`/clear` or a new session) without
restarting Claude Code; the status band switches at once.

In advisory mode `inject-standards.sh` injects the six unmarked rules plus the
rules whose marker names `advisory` - `04-code-comments`, `40-testing`,
`80-change-class` and `85-practices` (`code-project|advisory`), the review lens - under a banner that
rules out bootstrap, spec files in the repo, and branching, committing or
pushing unless asked. The org pack, delivery, tracker, issue-first and Definition
of Done rules stay out: the guest repo's own conventions govern. The
`check-unmanaged-repo` bootstrap card is silent, and on a repo steer does not
manage the status band offers an **advisory mode** button (it fills
`/steer:setup advisory`; a press never submits) and, while the mode is on,
**leave advisory**. Run `mise run rules:preview -- --advisory` for the
inject/skip table.

`/steer:spec` (lite) and `/steer:audit` still run, with their output kept to
chat or a temp-only Artifact. The audit skips what needs a `/spec` spine instead
of redirecting to `/steer:setup adopt`, offers no in-tree report, and routes
nothing to `/steer:work` or the tracker.

## Claude Cowork's sandbox: no installs, connector-only GitHub

Claude Cowork runs in an **Anthropic-managed, sandboxed Linux VM** (OS-level
isolation via bubblewrap/seatbelt), not a normal dev machine. Claude can read,
write, and run scripts inside the connected folder, but the sandbox's filesystem
and network are locked down: in practice you **cannot install system tooling** -
**docker, mise, language toolchains, or the `gh` CLI** - the way you can in a
Claude Code CLI session (validated June 2026). Treat Cowork as a **no-install**
surface. This is an environment boundary, not a steer bug.

Two consequences follow, and together they explain why "the GitHub connector
isn't working" in Cowork even though it works in the CLI.

**1. Cowork loads only the plugin MCP servers it can configure.**
[MCP config is not shared across surfaces](mcp-servers.md): Cowork connects a
plugin's fixed-URL server from the plugin's **Connectors** tab, but skips one
that references `${user_config.*}` without a default, because it does not
prompt for user config (Claude docs, as of 2026-10). So of the two servers steer
ships, one does **not** survive Cowork - and the no-install rule separately
takes out document conversion:

- **`github`** authenticates with `Authorization: Bearer
  ${user_config.github_pat}`, resolved from the **plugin's user config** (prompted
  at install, held in the macOS Keychain or `~/.claude/.credentials.json`).
  `github_pat` has no default, so Cowork skips the server. **Do not rely on it
  in Cowork.**
- **`context7`** is a plain hosted HTTP endpoint with no token, so it is the one
  that does work if the surface routes it - nothing to install, no shell secret.
- **Office-document conversion is not a server at all** - it is the
  `mise run convert:doc` task (`uvx --from "markitdown[all]" markitdown`). It needs `uv`/Python, which
  the sandbox cannot install, so `/steer:spec intake` drops to its manual floor in
  Cowork: it commits the binary and stops before diffing rather than fabricating
  an extraction. Convert the document elsewhere, or work in the CLI.

**2. GitHub on Cowork = the built-in connector, not the plugin server.** To do
issue work in Cowork, enable the **built-in GitHub connector** (Cowork ->
**Customize -> Connectors**), which Anthropic manages via OAuth and runs **outside**
the bash sandbox. Once it's on, `/steer:tracker-sync`'s **MCP-first** probe finds
the repo-scoped issue tools (list / get / create / comment / label / transition)
and `/steer:work issues triage` works - Cowork **can** triage GitHub issues. Caveats:

- It is **repo-scoped only.** Org/team-level reads come back empty by design, so
  anything needing org config - Issue **Types**, and the org-level native issue
  **fields** (Priority/Effort/dates) `field-set` writes - may be unavailable and
  will degrade to the `steer:kind` marker / a human follow-up rather than fail
  loudly. Plain triage (read, classify, label, comment, set the `steer:state`
  marker, link issues) does not need org scope and works.
- The **`gh`-CLI fallback is unavailable** (can't install `gh`), so when the
  built-in connector is off there is no automated path - only the manual floor.

Net: in Cowork, do **issue triage** through the built-in connector; for the
install-dependent parts of steer (docker/mise builds, the `convert:doc`
task, `gh`-CLI flows) use the **Claude Code CLI or the Desktop *Code* tab**,
which share the full engine.

## Headless vs. interactive runs

The plugin's gates assume an **interactive human** is present to approve specs,
sign off hard-to-reverse High-risk plans, mark draft PRs ready and merge them. Pushing the branch
and opening the PR (a draft unless the code gate came back clean) are autonomous; two hooks can pause one - a
solo-trunk repo's graduation gate on a trunk push, once a local signal stands,
and the stacked-PR gate on a PR whose base is a work branch (both in
`check-bash-actions.sh`). With no dev in the session, High-risk work stops before
any code until scope is recorded on its issue. In headless or scheduled (cron) runs there is no human at
the gate, and **interactively-authenticated MCP servers may be absent**, so the
MCP-first tracker path can silently fall back. Don't run the gated workflows
unattended and expect the approvals to happen - `/steer:work drive`, repeated
by `/goal` or `/loop` and behind the automation opt-in in
`policy/automation.yml` once nobody watches, is the sanctioned autonomous path
precisely because it stops at those gates (it never merges, approves or creates
an issue).

A **cloud scheduled task** (`/schedule`) runs without steer unless the org
delivers the plugin through server-managed settings: cloud sessions install
neither a repo's `enabledPlugins` nor the plugins on your machine. That is why
`/steer:work drive` offers a cloud task only where the org has done so.

## Agent teams (Claude Code)

With agent teams on (`CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`), what a teammate
receives depends on its display mode:

- **Split panes** (tmux, iTerm2, Orca): each teammate is its own session. It
  gets the full always-on ruleset at SessionStart, and every hook fires as in
  a single session.
- **In-process** (the default outside tmux and iTerm2): a teammate lives in the
  lead's process and gets no SessionStart ruleset; see the `SubagentStart` row
  of the [hooks reference](hooks.md) for what reaches it. The tool-call gates
  (merge gate, write checks) still fire.

An Agent call that carries a `name` launches a teammate rather than a subagent,
so steer's skills spawn their workers and reviewers with no `name`. A named
spawn would return at once, with its result arriving later as an idle
notification, and a split-pane teammate pays the whole ruleset (about 39k
characters) where a subagent pays the 2 KB digest.

## Drift flags: which paths imply a box

`/steer:work finish` checks five boxes of the PR template's drift checklist
against the branch's paths, and `/steer:work review` against a PR's full diff:

- **Contract drift** - a modified or deleted `spec/features/<id>/contract.md`,
  or a changed file under `openspec/specs/`. A newly added contract is not
  drift; a feature PR that edits its own contract is, as the template's "or
  the contract was changed to match" says. An OpenSpec change's delta specs
  (`openspec/changes/<id>/specs/`) imply nothing until
  `/openspec-archive-change` promotes them.
- **Operational** - `.github/workflows/`, `.github/actions/`,
  `.github/dependabot.yml`, `infra/`, `scripts/ci-*.sh`, `policy/delivery.yml`,
  a `Dockerfile`, `*.tf`, `terragrunt.hcl`. Kubernetes manifests, Helm charts
  and other deploy configs are not recognized.
- **Local setup / deployment changed** - `mise.toml`, a compose file,
  `.env.example`. A file such as `infra/mise.toml` implies both this box and
  Operational.
- **App docs invalidated** - `spec/app/`, `openspec/steer/app/`.
- **Architecture/stack drift** - `ARCHITECTURE.md`.

Editing the app guide or `ARCHITECTURE.md` usually means the docs were kept in
step, but the check still asks for the box, so the reviewer sees the change.
Intent drift, undocumented behavior change, security-sensitive and
compliance-impacting have no path signal and are never checked; in review a
ticked one keeps the PR in *Look*, and so does any other ticked box in the same
section (one the repo added or reworded), except *N/A* or *None*. The diff is
taken against `--base`, else the default branch, never an open PR's base; a
body without the checklist (a repo whose template drops it) is reported
unchecked. A box named twice counts as ticked when either copy is, even inside
an HTML comment or an example above the checklist, and a path holding a TAB, `"` or `\` is not
matched; in review, a diff holding a quoted path is not checked at all.

## Visual changes: which files count as rendered

`/steer:work finish` checks the PR body's *Visual changes* section against the
files a browser renders that the branch changes. A file counts by its
extension: `.tsx`, `.jsx`, `.vue`, `.svelte`, `.astro`, `.css`, `.scss`,
`.sass`, `.less`, `.html`, `.htm`, `.jinja`, `.jinja2`, `.j2`, `.erb`, `.hbs`.
It does not count under `spec/`, `openspec/`, `docs/`, a `test`, `tests`,
`__tests__`, `e2e` or `fixtures` directory, or when named `*.test.*`,
`*.spec.*` or `*.stories.*`.

Paths are a floor, not the verdict. An image, a copy change in a `.ts` or
`.json` file, a server-rendered template in another language and a native
mobile screen are visible changes the check does not see: `finish` decides
those from the diff. A `.tsx` refactor that renders the same screen does
count, and `finish` keeps the *N/A* box with a line saying why. The check runs
on `finish` only, never on another author's PR in `/steer:work review`, and it
cannot tell whether a capture was attempted: it accepts an image, the ticked
*N/A* box, a failure line that quotes a command, or one of the three fixed
skip lines, and reports anything else. A body without the section (a repo
whose template predates it) is reported unchecked.

## Pins-only diffs in review

`/steer:work review` keeps a High-risk PR out of *Look* when its whole diff
only moves version pins: every changed file is a lockfile, or each removed line
pairs with an added line that differs only in a ref. A ref is a full SHA or
dotted version after `@` or `ref=`, a digest after `sha256:`, a `# v1.2.3` note
after a SHA, an image tag (`node:22.11.0`) on a `FROM` or `image` line, or a
version after `~>`. A pin may move down as well as up, and a `~>` constraint
may loosen; the check sees only that a ref moved. Anything
else is not a pin: a quoted manifest version (`"next": "^15.0.3"`), a
comparison literal, a bare number or hex string, a major-only tag (`@v4`,
`postgres:17`), a date, a short SHA, a pre-release suffix that changes, an IP
address, a submodule bump, an added or removed line, and a new, deleted,
renamed or binary file. A new or changed lockfile passes whatever it holds, a new
dependency included, but deleting or renaming one does not; the reviewer card is what reads it.

## GitHub auth / `gh`

Anything that touches the tracker or GitHub needs an authenticated path. Tracker
I/O routes **MCP-first -> `gh` fallback -> manual floor** (see the
`tracker-sync` skill), so without an MCP tracker tool *and* without an
authenticated `gh`, these operations drop to the manual floor:

- creating and transitioning issues,
- opening and updating PRs (`gh pr create`),
- syncing lifecycle state.

Check with `gh auth status`. Skills never hit `gh`/MCP for issues directly -
they go through `/steer:tracker-sync`, so the fallback is consistent, but the
underlying capability still has to be there.

## Number collisions: which files `finish` checks

`/steer:work finish` and `/steer:spec adr` check ADR numbers
(`spec/decisions/`, `openspec/steer/decisions/`) and numbered migrations - a
file named `<digits>_...` or `<digits>-...` directly in a `migrations` or
`drizzle` directory (Drizzle Kit, Django) - against the default branch and
open PRs. They do not check Alembic revisions (hash ids, so a duplicate shows
as two heads, not as a number), Flyway's `V<n>__` files, Prisma's timestamped
directories, or Django `_squashed_` migrations. Open PRs are read with `gh`:
without it only the default branch is checked, and past 200 open PRs or 100
files in one PR the rest is reported unchecked. `/steer:work review` runs the
same check on another author's PR, reading the files it adds from the PR's
full diff rather than from your checkout.

## GitHub Projects automation

`steer` does **not** automate or manage a GitHub Projects board. The backlog is
**issue-first / local-first**; triage lives in issues and the `/spec` spine.
Priority, effort, and start/target dates are **native GitHub issue fields** on the
issue (not labels, not Project-item fields) - `steer` reads them and escalate-only
auto-sets Priority.

What steer *does* guarantee is that issues are **Projects v2-compatible by
construction**: it sets the native attributes a board or roadmap reads - Issue
**Type**, labels, assignees, milestone (`/steer:tracker-sync set-milestone`),
native parent/sub-issue links, and the native issue fields above - so you can build
an (org-level) board or roadmap on top without the plugin owning it. An `epic`
(a parent tracking issue grouping features as sub-issues) makes the full
`Epic -> Feature -> Task` tree board-visible by construction, so a Projects v2
Hierarchy view renders it with no extra machinery; `Type=Epic` is used only when
the org enables that type, otherwise the epic carries the `steer:kind=epic` marker
with its Type left unset. Only Project
*item* custom fields (Status, iteration, size) live Project-side and are never
written into the issue; `steer:state` stays canonical in the body and is mirrored
at most one-directionally by a Project Status field.

!!! warning "The native-field vs Projects-column trap"
    When a Project v2 board surfaces the native issue fields (Priority, Effort,
    dates), they appear as single-select **columns that look identical to genuine
    Project custom fields (`Size`, `Iteration`) but are API-locked**. Every Projects
    write path rejects them - `updateProjectV2Field` and `gh project item-edit`
    return `Only custom fields can be updated. Fields derived from issues or pull
    requests must be updated through their respective APIs` - and every Projects
    *read* path reports `options: []`, so there is no option id to set through the
    Project at all, even though the UI shows Urgent/High/Medium/Low. **Set these on
    the native issue field via `/steer:tracker-sync field-set`, never the Projects
    API.** The reverse holds for a genuine Project custom field (`Size`,
    `Iteration`): it is *not* a native issue field, so it is edited with
    `gh project item-edit` and `field-set` will not find it. To populate a chosen
    Priority/Effort value (PO seeding, not the escalate-only floor), `/steer:work issues`
    triage and board route the request straight to `field-set`. `field-set` writes
    the native field through GraphQL `setIssueFieldValue` (or the equivalent REST
    `issue-field-values` endpoint) - *not* a GraphQL-only path, despite the Projects
    columns being read-locked. The REST fallback is a `POST` to
    `/repos/{owner}/{repo}/issues/{n}/issue-field-values`; never `PUT` that endpoint
    for a single field - `PUT` *replaces all* of the issue's field values, silently
    clearing the Priority/Effort/dates you did not pass.

## Context window, compaction, and sessions

`steer` cannot manage your context window for you, and that is a hard Claude Code
boundary, not a plugin gap: no hook or environment variable exposes the token count
or how full the window is, and **neither a hook nor the model can trigger `/compact`
or start a new session** - only you can. So `steer` will never silently compact or
"switch you to a fresh session" when a long run fills the window.

What it does instead (the context-hygiene standard; the router carries the
two always-on lines, full prose via `/steer:reference context-hygiene`):

- **Delegates bounded runs to subagents** - a search sweep whose transcript is
  bloat, independent parallel units, or a review that must stay independent. Each
  gets a fresh context window by construction and returns only the result, so the
  heavy intermediate context never lands in your main session. Connected
  multi-phase work stays in one context, where later steps can use what earlier
  ones found. Read/search/summarize
  fan-out delegations can run on the smallest model tier, named on the spawn;
  reviewer/verify/judge delegations stay on the session model.
- **Keeps durable run-state and task constraints in files** (`/spec/**`, sidecars),
  which survive compaction and a fresh session where chat history does not. The
  `SessionStart` hook also re-injects the rules after a `compact`. Twice, an idle
  auto-compaction left a session running no hooks at all, so the rules never came
  back; every front door except `/steer:status`, which runs forked, now checks
  that the rules are in context and runs `/steer:standards` when they are not.
- **Only when the thread is genuinely overloaded** does it *recommend* you `/compact`
  or start a fresh session - with a pre-composed hand-off - saying plainly that
  acting is your call, not something it can do.

One compaction behaviour is worth knowing about, because it shapes how steer's
skills are written. An invoked skill's content stays in the conversation for the
rest of the session, and when auto-compaction fires Claude Code re-attaches the
most recent invocation of each skill - but keeps only **the first ~5,000 tokens
of each**, with re-attached skills sharing a combined budget. A skill whose body
runs past that cap silently loses its tail mid-run, and the tail is typically
where guardrails sit.

steer works with that rather than against it: guardrails, coupling rules, and
output contracts live near the **top** of every `SKILL.md`, and per-mode or
per-phase procedure lives in sibling files the skill reads just-in-time for the
path it is actually executing. So on a long `/steer:work` or `/steer:audit` run
that compacts, the safety rules survive by construction, and the step-by-step
detail is simply re-read when needed. A CI gate caps each `SKILL.md` body so
this cannot regress (see [Configuration](configuration.md)). Invoking many
skills in one session can still push older ones out of the shared re-attach
budget entirely - a fresh session is the fix there.

## What the hooks do (and don't) enforce

Even when hooks fire, only two of them **hard-block** an action - the version-pin
gate and the merge gate - and two more raise a prompt (the trunk-push and
stacked-PR gates). Be honest about the tiers:

- **`SessionStart` -> `inject-standards.sh`** injects the rules. Real and load-bearing.
- **`SessionStart` -> `session-checks.sh`** is otherwise read-only, with **one**
  exception worth knowing: `check-worktree-trust.sh` runs `mise trust` in a linked
  worktree to inherit the primary checkout's decision, so a fresh worktree's `mise
  run ...` doesn't fail on trust rather than on the task. It never *creates* trust -
  an untrusted primary checkout leaves it untouched and says so, keeping that
  first decision yours. Everything else the roster does is report-only. The same
  script also runs on `CwdChanged`, so a worktree *entered* mid-session gets the
  same inherited trust.
- **`SessionStart` -> `check-changes-requested.sh`** is the one session check that
  reads the network. It is registered async, so session start does not wait for
  its `gh pr list`, and its line can miss the reply to a prompt sent at once.
- **`SessionEnd`** is the only hook that acts on your Docker state, and only
  ever inside a **linked worktree**: it stops that worktree's services and keeps
  the volumes. A plain checkout is never touched, and setting
  `STEER_NO_WORKTREE_TEARDOWN` to any non-empty value turns it off. It cannot
  **block** - no decision control - and its JSON output fields are discarded.
- **The `SessionEnd` teardown finishes after the session has gone.**
  `SessionEnd` hooks share a **1.5-second** budget that a *plugin* cannot raise,
  and `mise tasks ls` plus `mise run ... docker:down` often outlives it. The
  hook therefore starts the stop detached, in its own process session, and
  returns at once, so the containers stop a few seconds after the session
  exits. It skips the stop while another Claude Code session still has its
  working directory in that worktree; a plain terminal or a `mise run dev` there
  does not count, so its stack goes down, and where the process table or the
  working directories cannot be read the stop proceeds. A new session started in the worktree
  within those seconds can see its stack stopping. `mise run docker:up`
  (`ws:docker:up` in a workspace root) brings it back.
- **The detached stop has no time limit and no lock.** A `docker compose down`
  that hangs (Docker Desktop half-started) waits, invisibly, until Docker
  answers. A `docker:clean` from an Orca archive hook run
  right after exit can overlap it on the same compose project; if Compose fails
  one of them, the volumes are left behind; the primary checkout's session
  check reports them only where Claude Code worktrees were used.
- **No hook runs when a worktree is deleted.** Claude Code's `WorktreeRemove`
  event fires only for a worktree a `WorktreeCreate` hook created, never for the
  ones it creates itself (`claude --worktree`, `EnterWorktree`, `isolation:
  worktree`), and Orca, Conductor and a plain `git worktree remove` do not raise
  it either, so steer registers no hook for it. A deleted
  worktree's stack and volumes stay behind. In the primary checkout a session
  check names what Claude Code worktrees left; trust inheritance, per-worktree
  ports and the `SessionEnd` stop still apply. `/steer:setup worktrees` installs the tool's
  own teardown - for Orca, an `orca.yaml` archive hook, which needs Orca's
  repository hook policy to allow shared scripts and which `orca worktree rm`
  skips without `--run-hooks` - and sweeps the stacks already orphaned.
- **The `CwdChanged` trust notices do not reach you.** `check-worktree-trust.sh`
  applies `mise trust` fine on that path, but it writes its human-facing notices to
  stdout, and `CwdChanged` stdout goes to the debug log rather than the transcript.
  So a worktree entered mid-session whose primary checkout is itself untrusted gets
  no visible prompt - you will see the `mise run ...` trust error instead.
- **`PreToolUse` -> `check-write-nudges.sh`** (the spec/scaffold + issue-first
  dimensions) is an **advisory nudge** that lets the write proceed. It is
  explicitly *"a nudge, not a gate,"* fails open on any ambiguity, and the
  issue-first dimension only
  fires in GitHub-tracked repos. The spine reminder fires once per
  session about the missing `/spec` spine, but the **scaffold** reminder is
  sticky - it re-fires on each new feature file while the repo has no root
  `mise.toml`, since the bundled scaffold is product-independent and shouldn't be
  silently skipped (it still never blocks).
- **`PreToolUse` -> `check-version-pins.sh`** is a hard **`deny`** - it
  blocks image/runtime pins below the supported floor.
- **`PreToolUse` -> `check-bash-actions.sh`** hard-**`deny`**s a PR merge
  (`gh pr merge`, `gh stack merge`, a `gh api` merge, the MCP
  `merge_pull_request` tool) - the
  merge is never promptable, so a deny stalls nothing an agent may do. Its other
  gates are an **`ask`**: in a
  `solo-trunk` repo that has outgrown pre-MVP, the first `git push` to trunk of a
  session raises a permission prompt (approving it pushes anyway; the gate clears
  by graduating via `/steer:setup protect`). The same script also carries an advisory
  issue-create guard. Once-per-session-and-repo - later pushes downgrade to a
  note. Its stacked-PR gate is also an `ask`, on every PR command whose base is a
  work branch; it reads `--base` from the command line, so a base set any other
  way (a `gh` config default, the web UI) is not seen.
- **`PostToolUse` -> `format-on-write.sh`** formats a file after it is written.
  Cosmetic and non-blocking; it never rejects or reverts the write.
- **`PostToolUse` -> `check-comment-density.sh`** notes a source or config file
  whose comment lines exceed a fifth of its non-blank lines (rule
  `04-code-comments`). A once-per-file-per-session notice, not a gate - the write
  already happened and is never reverted.
- **`Stop` -> `reconcile-issue-first.sh`** reports, at end of turn, work that
  never got an issue. A report, not a gate - it cannot undo anything.
- The **merge gate** is a hook only where hooks fire: `check-bash-actions.sh`
  denies the merge paths above on Claude Code. On a hookless surface it is a
  rule Claude follows (`45-delivery`, `61-gates`), and GitHub branch protection
  plus the human reviewer are the real backstop. Where it does fire it reads the command
  text, so a merge run from a script file or a shell alias is not seen.

## When hooks fail or don't run

If a hook errors or simply doesn't fire (see Cowork/Desktop above), the session
keeps working - but the rules aren't injected and the `PreToolUse` hooks don't
fire. The plugin's hooks fail **open** by design (any ambiguity -> allow), and
there is no automatic retry. Mitigation:

- Load the rules manually with `/steer:standards`. Starting work through a front
  door does this for you: each one checks for the rules first and loads them when
  they are missing.
- Rely on human review at every decision gate.
- On managed surfaces, confirm rules loaded (the session should reflect the
  standards) before trusting the gates.

!!! danger "One failure mode is *not* fail-open - run `/steer:setup doctor` first"
    If **every** steer script dies at once with `syntax error near unexpected
    token $'{\r'`, that is not a hook failing open - it is a **CRLF-corrupted
    install**, and a CRLF shell script does not warn, it fails to *parse*. The
    hooks share `hooks/lib/*.sh`, so one bad checkout takes out the whole set
    simultaneously (the v5.0.0 fault). It is **not** a case for
    `/steer:report`: it has a local, immediate answer. Run
    [`/steer:setup doctor`](skills.md) - its **section 0 plugin-integrity check** greps the
    installed `hooks/` and `scripts/` for CR before anything else and reports it
    as an install fault, with the repair. See
    [Windows setup -> Line endings](../getting-started/windows-setup.md#line-endings).

## The cross-tool `.agents/skills/` tree: helper scripts need a local steer copy

steer ships the real skill bodies to `.agents/skills/` so Copilot, Cursor, Gemini
CLI and Codex read the same procedures Claude Code does. Three things are
rewritten on the way out, because they do not travel (the full table is in
[Copilot support](../concepts/copilot-support.md#skills-on-copilot)).

References to **shared** files - anything a skill points at outside its own
directory - are rewritten to URLs on this public repo instead of being vendored
into every consumer repo. A file links to its `raw.githubusercontent.com` form,
which returns the bytes; a directory has no raw form, so it links to the GitHub
`tree/` listing, which a human can browse but an agent cannot read in one fetch.

**Helper scripts are the gap.** A helper invoked as a command (`sh ...`,
`python3 ...`) cannot run from a URL, and most source `hooks/lib/` besides, so
the generated tree writes every path a command touches - the helper, its
template argument, a plugin directory handed to `grep` or `find` - as
`"${STEER_PLUGIN_ROOT}/..."`. No host exports that variable to an agent's
shell, so the skill carries a probe that resolves it: the variable if set, then
the Copilot CLI install under `${COPILOT_HOME:-~/.copilot}/installed-plugins/`
(`e22-plugins/steer` first, then any other marketplace's `steer`),
then `plugins/steer` in a checkout of this repo. On any other host - Codex
included - the agent must set the variable to its installed steer directory.
With no local copy the agent skips the step and says what it would have
reported. Skills
whose procedure *is* a helper (`steer-next`, `steer-sync`, `steer-worktrees`)
lose that step on a surface with no plugin install.

On Claude Code none of this applies: it reads the skills from the installed
plugin, where every path resolves normally.
