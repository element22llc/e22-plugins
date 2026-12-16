# GitHub Copilot support

steer is built for Claude Code, but teammates who use **GitHub Copilot** - either
the **Copilot CLI**, the **GitHub Copilot app** or **Copilot in VS Code** - can pick up the same org
engineering standards. This page explains how all surfaces share one source of
truth and how to install and refresh the Copilot side.

!!! note "Scope"
    The Copilot target covers the **always-on standards**
    (`.github/copilot-instructions.md`, read by the CLI, the app and VS Code), the
    **skills** (as cross-tool `SKILL.md` on the CLI, and as
    `.agents/skills/steer-*/` in the open Agent Skills format, read by every
    non-Claude agent), **custom agents**
    (`.github/agents/*.agent.md` - the `steer-reviewer` port), **path-scoped
    instructions** (`.github/instructions/*.instructions.md`), **MCP servers**
    (`.vscode/mcp.json`), an opt-in **cloud coding-agent** setup workflow
    (`copilot-setup-steps.yml`). It does **not** cover hooks: **hook
    enforcement is guaranteed on Claude Code only**. The Copilot CLI (and so the
    app) and Copilot Chat in VS Code run the plugin's `hooks/hooks.json` directly and get
    the hooks incidentally, with no parity promise. Skill *enforcement* still differs
    from Claude Code - see the sections below for the caveats.

## Surfaces at a glance

| Capability | Claude Code | Copilot CLI | Copilot in VS Code |
|---|---|---|---|
| Always-on standards | SessionStart hook -> raw stdout, in parts | `SessionStart` hook (the plugin's `hooks/hooks.json`, run by the CLI) -> top-level `additionalContext`, incidental and unguaranteed; `.github/copilot-instructions.md` as the reliable path | `SessionStart` hook (the plugin's `hooks/hooks.json`, run by VS Code) -> `hookSpecificOutput.additionalContext`, incidental and unguaranteed; `.github/copilot-instructions.md` as the reliable path |
| Path-scoped standards | rule `inject-when` traits | **not delivered** - emitted only to `.github/instructions/` (see below) | `.github/instructions/*.instructions.md` (`applyTo` glob) |
| Skills | plugin `skills/` (`/steer:<skill>`) | plugin `skills/` via Copilot manifest | `.agents/skills/steer-*/` (`/steer-<skill>`) |
| Subagents | plugin `agents/` | the generated ports in `templates/github/agents/` (named by the Copilot manifest), as `steer:<agent>` | `.github/agents/*.agent.md` (agent picker) |
| MCP servers | plugin `.claude-plugin/mcp.json` (named by the Claude manifest) | plugin `.github/mcp.json` (named by the Copilot manifest), signed in with your GitHub account | `.vscode/mcp.json` |
| Language servers | `lspServers` in `.claude-plugin/plugin.json` | `lspServers` in the Copilot manifest (Copilot's `fileExtensions` form) | not verified |
| Cloud coding agent | - (Claude `@claude` workflow) | - | `.github/workflows/copilot-setup-steps.yml` (opt-in) |
| Gate hooks | `hooks/hooks.json` (`deny` on version pins and merges, `ask` on the trunk-push and stacked-PR gates) | `hooks/hooks.json`, incidentally - the hard `deny` on version pins and merges fires, with no parity promise | `hooks/hooks.json` as-is, incidentally - the version-pin gate reads VS Code's write payloads and answers with a hard `deny`; not run live there, and no parity promise |
| Status band and `/steer_snapshot` | the read-only mod `hooks/register.tsx` (`modules` in `hooks.json`; terminal and Desktop Code tab, v2.1.287+) | **none** - Copilot loads no mods; the CLI ignores the `modules` key | **none** - no mods; use `/steer-next` for the workspace state |
| Source of truth | `rules/*.md` + `skills/` + `agents/` | the **same** `rules/` + `skills/` + `agents/` | the **same** `rules/` + `skills/` + `agents/` |

Every one of those artifacts - instructions, the cross-tool `.agents/skills/` tree, custom agents, the
VS Code and Copilot CLI `mcp.json` copies, and the plugin + marketplace manifest
versions - is generated from that one source and guarded by a build-time **drift
gate** (see [below](#why-the-surfaces-differ)) that fails the build the moment a
committed artifact drifts. A **symmetry meta-gate** (`check_copilot_symmetry.py`,
part of `plugin-check`) further asserts the same wiring across **both** generated
families - `*_copilot_*` (the Copilot-only artifacts) and `*_agent_*` (the
cross-tool `.agents/skills/` tree): every `gen_*.py` in either is wired into
`gen:copilot`, and every `check_*.py` into `plugin-check` - so a generator
no task runs, or a gate no task invokes, fails the build. It asserts *wiring*, not
generator<->gate pairing: `gen_copilot_manifests.py` has no `check_copilot_manifests.py`
counterpart, because the manifest versions are gated by `check_plugin.py`'s
version-sync check instead. None of them is hand-maintained.

## Why the surfaces differ

On every surface, steer's rules reach the session through the **SessionStart
hook** (`inject-standards.sh`) - but the three harnesses want its stdout in
three shapes, and the script tells them apart (`steer_hook_host` in
`hooks/lib/json.sh`):

- **Claude Code** takes raw text and caps one hook command's stdout at 10,000
  characters, so the ruleset arrives in parts (one registration of the script
  per part in `hooks/hooks.json`).
- **Copilot CLI** loads `hooks/hooks.json` by default convention, although the
  Copilot manifest declares no hooks, and accepts its PascalCase events
  ("VS Code compatible format"). It injects SessionStart context only from a
  top-level `additionalContext` and drops raw text and `hookSpecificOutput`.
  (steer once shipped a separate camelCase `copilot-hooks.json` for the CLI; it
  retired with hook parity, and the CLI runs the Claude manifest instead.)
- **Copilot Chat in VS Code** does not read the Copilot manifest at all: it
  detects steer as a Claude-format plugin (`.claude-plugin/plugin.json`) and runs
  `hooks/hooks.json` as-is. It injects only from
  `hookSpecificOutput.additionalContext` and logs everything else as "returned
  non-JSON output".

Both Copilot surfaces send a PascalCase registration the same snake_case payload
shape: `hook_event_name` and `timestamp`, and no `permission_mode` (the
documented Claude Code field; Claude Code sends no `timestamp`). VS Code adds
`model`, the CLI does not. The script recognises that shape and emits the
envelope from part 1, staying silent on the other registrations. The advisory
notices go out the same way: `session-checks.sh` and `orient-session.sh` each
emit one envelope of their own (`steer_emit_context` in `hooks/lib/json.sh`), and
both surfaces combine the context of several hooks. A Copilot CLI older than
1.0.88 keeps only the last hook's context, so it needs an update.

One JSON object carries **both** keys, so a single code path serves both Copilot
surfaces: the CLI reads the top-level key and ignores the nested one, VS Code the
reverse. A Claude Code payload, or any shape the script does not recognise, keeps
the raw parted output - a mis-read can only ever fall back to today's behaviour,
never lose the ruleset on Claude. The `inject-when` scoping, knowledge-work mode
and the missing-rules fallback banner all ride inside the envelope.

The static **custom-instructions file**, `.github/copilot-instructions.md`, stays
as the **fallback**: the Copilot **cloud coding agent** and **Copilot code review**
load no plugins (the cloud agent runs hooks only from a repo's own
`.github/hooks/*.json`), so for them the committed file is the whole standards
surface, and it also covers a session where the hook cannot run. A build-time
generator (`mise run gen:copilot`) concatenates the rules into that committed
artifact, and a sync gate (`check_copilot_instructions.py`, part of
`plugin-check`) fails the build if the artifact ever drifts from the rules. The
same generator step also renders the cross-tool skill tree (below), with its own
drift gate (`check_agent_skills.py`).

## Why `.github/copilot-instructions.md`, not `AGENTS.md`

Copilot reads several repository instruction files and **merges** them - including
`AGENTS.md` *and* `CLAUDE.md`/`GEMINI.md` - resolving conflicts
non-deterministically. Emitting the standards into `AGENTS.md` would therefore
double-load them alongside a repo's existing `CLAUDE.md`. Claude Code reads
`AGENTS.md` too, but only when no `CLAUDE.md` exists or when `CLAUDE.md` imports
it - and it already gets the standards from the plugin.

`.github/copilot-instructions.md` is Copilot's **primary** instructions file, is
**never** read by Claude Code, and lives under `.github/` so it does not compete
at the repo root with `CLAUDE.md`. That keeps each surface reading exactly one
copy of the standards.

### Codex, Cursor and Gemini CLI: a pointer in `AGENTS.md`

These agents read `AGENTS.md`, not `.github/copilot-instructions.md`. So the
bootstrap adds a short **pointer block** to `AGENTS.md`, never the ruleset. The
block tells the agent to read `.github/copilot-instructions.md` and `CLAUDE.md`,
and explains how to invoke the `.agents/skills/` tree (`$steer-<skill>` in Codex).
A copy of the rules would hit two problems: Codex truncates `AGENTS.md` at 32 KiB,
and Copilot would load the rules twice. A pointer of a few lines avoids both.

Every Copilot surface (CLI, VS Code, cloud agent, code review) reads `AGENTS.md`
as well, and so does Claude Code when `CLAUDE.md` imports it. Those agents may
already have the standards in context from the plugin's injection, so the block
says: if your context holds a block beginning `Engineering standards - steer
plugin v`, do not read `.github/copilot-instructions.md` again; and invoke
`/steer:<skill>` when it exists rather than opening the `.agents/skills/` copy.

Steer owns only the text between its `steer-agents-pointer` markers. If the repo
already has an `AGENTS.md`, the block is appended and the team's content is left
alone. `/steer:setup sync` refreshes the block in place.

**A team `AGENTS.md` keeps working in Claude Code.** Claude Code reads
`AGENTS.md` only when no `CLAUDE.md` exists, so the `CLAUDE.md` that adoption
creates would silence the team's file. When `AGENTS.md` has content outside
steer's block, `/steer:setup init` and `/steer:setup adopt` end `CLAUDE.md` with
an `@AGENTS.md` import, and `/steer:setup sync` proposes it for repos adopted
earlier. The Copilot CLI then loads `AGENTS.md` twice - once on its own and once
inlined into `CLAUDE.md` (observed on 1.0.99). That costs the file's size, and is
accepted so Claude Code keeps reading the team's file.

**Best-effort, like Copilot.** The agent has to follow the pointer: nothing
injects the rules and no hook enforces a gate.

## Using it as a Copilot teammate

The standards file and the skill tree are installed by `/steer:setup init` (new repos)
or `/steer:setup adopt` (existing repos), run **from Claude Code** during bootstrap -
see the [Adopt workflow](../workflows/adopt.md). Copilot teammates only consume
the files; they do not need to generate them.

### Copilot CLI

```shell
copilot plugin marketplace add element22llc/e22-plugins
copilot plugin install steer@e22-plugins
```

The CLI loads the skills, MCP servers and language servers via the Copilot
plugin manifest. The standards come from `.github/copilot-instructions.md` in
the repo, and incidentally from the plugin's SessionStart hook (see the table
above).

### GitHub Copilot app

The [desktop app](https://github.com/features/ai/github-app) runs each session
on an embedded Copilot CLI runtime, so steer behaves there exactly as on the
CLI: the same plugin hooks, skills (`/steer:<skill>`) and committed
instructions file. Install it from **Customize > Plugins**: add the
`element22llc/e22-plugins` marketplace, then install `steer`. Each app session
runs in its own git worktree, which carries the committed Copilot files like any
checkout.

On a **remote host** (for example WSL), the app has been seen to load steer's
skills and agents as a separate bundle without the plugin's `scripts/`,
`templates/` and `hooks/` (observed November 2026; GitHub's docs do not
describe it). The hooks then do not run, so the standards come from
`.github/copilot-instructions.md` alone, and the skills fall back as
[Known limitations](../reference/known-limitations.md#skills-only-hosts)
describes.

### OpenAI Codex (CLI and app)

```shell
codex plugin marketplace add element22llc/e22-plugins
codex plugin add steer@e22-plugins
```

Codex loads steer's skills (as `steer:<skill>`) and runs one SessionStart hook
that injects the always-on rules, the same text Claude Code receives. Codex asks
each user to trust plugin hooks first: open `/hooks` and trust steer's, and do
so again after each steer update that changes the hook file. Until then the rules
are not injected, and an admin's `allow_managed_hooks_only` turns them off.

Best-effort, as on Copilot: no gate runs on Codex - only the rule injection is
registered.

### Copilot in VS Code

VS Code does **not** use the Copilot CLI plugin marketplace, so there is nothing
to `install` - it reads the committed repo files directly:

- **Standards** - `.github/copilot-instructions.md` is read automatically as the
  repository's custom instructions (governed by the
  `github.copilot.chat.codeGeneration.useInstructionFiles` setting, default-on in
  recent VS Code). To confirm it loaded, expand the **References** section of a
  Copilot Chat response - the file is listed there (or right-click the Chat view
  -> **Diagnostics**).
- **Skills** - every steer skill ships as a real `SKILL.md` under
  `.agents/skills/steer-<skill>/`, one of the three project-skill locations VS Code
  discovers (alongside `.github/skills/` and `.claude/skills/`). Each is surfaced in
  Chat as a `/steer-<skill>` slash-command. Type `/steer-` in Chat to see them.
  Nothing in `.vscode/settings.json` gates this - skill discovery is on by default.

The bundled `.vscode/settings.json` sets both settings explicitly, so the
standards load regardless of a teammate's VS Code defaults.

## Refreshing after a steer update

Where the plugin is installed, the always-on rules need no refresh: the
SessionStart hook reads them from the installed plugin, so a plugin update
(`copilot plugin update steer` on the CLI, Customize > Plugins in the Copilot
app, the Extensions view in VS Code) is the
whole upgrade path for the injected copy. The **committed** Copilot files - the instructions
fallback, the cross-tool skill tree, custom agents, path-scoped instructions -
are a **static snapshot**, so they go stale when steer's rules or skills change.
Refresh them with **`/steer:setup sync`** from Claude Code:

```shell
copilot plugin update steer       # CLI: pull the new plugin version
# then, from Claude Code in the repo:
/steer:setup sync                 # re-copies copilot-instructions.md,
                                  # .agents/skills/, agents/, instructions/
/steer:setup sync --check         # read-only: reports the surface as mis-wired
                                  # when it has fallen behind
```

`/steer:setup sync` owns this because the refresh is a **capability repair**:
`agent-surface-current` is wired only when every generated file is
byte-identical to its plugin source **and** no retired `steer-*.prompt.md`
lingers under `.github/prompts/`. The repair is a verbatim re-copy **plus** the
deletion of any lingering `steer-`-prefixed prompt file - a copy cannot remove
one, so without that half the capability reports `mis-wired` after every repair.
A prompt file the team wrote themselves is theirs and stays.
**`/steer:setup init` is not the refresh path** - it installs the surface at bootstrap
and then deliberately stops on an already-initialized repo, so re-running it does
nothing.

For the Copilot **cloud coding agent** and **code review**, which load no
plugins, this static set *is* the entire standards surface - so a repo that never
refreshes leaves those surfaces working against the rules of whatever plugin
version bootstrapped it, while Copilot CLI, VS Code and Claude Code sessions are
current. Put the refresh on whoever owns plugin updates; the
[launch checklist](../team-rollout/launch-checklist.md) carries it as a rollout
item.

The files are **fully steer-managed** - overwritten on refresh and never
hand-edited. Repo-specific Copilot guidance belongs in a separate
`*.instructions.md` file, not in these; the re-copy never touches a file you own.

## Skills on Copilot

steer's skills are authored as `SKILL.md` files. They reach the two Copilot
surfaces differently:

- **Copilot CLI** reads `SKILL.md` natively (an open cross-tool standard). A
  Copilot-specific plugin manifest
  (`plugins/steer/.github/plugin/plugin.json`, which Copilot prefers over the
  `.claude-plugin/` manifest Claude Code uses) points Copilot at `skills/`. Its
  version - and the Copilot marketplace manifest's - is stamped from the source
  `plugin.json` by `gen_copilot_manifests.py` (`mise run gen:copilot`), so no
  Copilot manifest is hand-versioned either.
- **Copilot in VS Code** reads the committed `.agents/skills/` tree. This is not a
  Copilot-specific rendering: `.agents/skills/` is one of the interoperable
  locations defined by the [Agent Skills](https://agentskills.io) open standard, so
  the same tree is discovered by **Cursor**, **Gemini CLI** and **Codex** without
  any further work.

**Copilot code review** reads skills only from `.github/skills`, so none of
steer's skills reach it. It reviews against the committed
`.github/copilot-instructions.md`, which it now reads in full: the old
4,000-character cap on code-review instructions is gone, leaving GitHub's advice
to keep a file under about 1,000 lines.

The build renders one `.agents/skills/steer-<skill>/` directory per skill -
including every `user-invocable: false` gateway, which the model can reach even
though no one can type them - carrying the **real skill body** and its supporting
mode files, not a summary. A body has to be rewritten to work off Claude
Code (`gen_agent_skills.py`):

| In the authored skill | In the portable copy | Why |
|---|---|---|
| `${CLAUDE_PLUGIN_ROOT}/skills/<self>/modes/x.md` | `modes/x.md` | The file travels with the skill, which is exactly the spec's colocation convention. |
| `${CLAUDE_PLUGIN_ROOT}/templates/reference/...`, and relative `../../templates/...` links | a `raw.githubusercontent.com` URL on this repo (a `tree/` URL for a directory); a helper run as `sh`/`python3` becomes `${STEER_PLUGIN_ROOT}/...` instead | Shared by many skills; vendoring several hundred KB - `MIGRATIONS.md` alone is the largest single file - into every consumer repo is not worth it, and the repo is public. A URL is not a runnable path, so helpers need a local steer copy - see [Known limitations](#known-limitations). |
| `/steer:<skill>` | `/steer-<skill>` | Plugin namespacing is Claude Code's; the slash name here is the skill's directory name. |

Three differences from Claude Code remain on both Copilot surfaces (each runs
the plugin's `hooks.json` incidentally, per the table above). Their
*mitigations* do not: both notes below are injected by the generator into the
portable `.agents/skills/` tree, so the **VS Code** surface carries them. The
**Copilot CLI** loads the authored `skills/` directly, where `context: fork` and
`disallowed-tools` are present-but-unhonoured and no note appears - read the two
bullets there as caveats you apply yourself.

- **Forked skills are not forked here.** `context: fork` names a Claude Code
  execution mode no other agent implements, so the portable copy drops it - but the
  two skills that use it (`steer-explain`, `/steer-status`) argue *from* forked
  execution in their bodies - `steer-explain` most sharply, telling the reader
  "this skill runs forked, and `AskUserQuestion` is removed from every subagent".
  That premise is false on this surface, and it would forbid a correct action. Both **portable** copies therefore open with a note saying the
  fork passages describe Claude Code, and that where a step says it cannot ask,
  you may.
- **Tool-permission scoping is inert.** No non-Claude agent honors steer's
  `allowed-tools` / `disallowed-tools`, and their values are Claude tool syntax
  anyway - so the portable copy **drops** both fields rather than shipping a grant
  that means nothing. A skill that was frontmatter-restricted upstream instead
  opens with an explicit note that the restriction is now **enforced by
  instruction, not by tooling**, so a body reading "the edit tools are unavailable"
  is not mistaken for a guarantee. Treat those skills as advisory there.
- **No steer hook gates a skill mid-run on either Copilot surface** - the hooks
  both pick up from `hooks.json` guard writes and
  Bash calls, not skill bodies.

## Custom agents on Copilot

steer's subagents in the plugin's `agents/` reach Copilot as **custom agents** -
in VS Code `.github/agents/<name>.agent.md`, selectable from the Copilot Chat
agent picker (this is the format formerly called "custom chat
modes"/`.chatmode.md`). Today those are `steer-reviewer`, the read-only reviewer
that `/steer-audit` and `/steer-work --reviewed` delegate a single bounded slice
to, and `steer-pr-reviewer`, which scores one diff for `/steer-work`.

The **CLI** loads the same generated files from the plugin: the Copilot manifest
sets `agents` to `templates/github/agents/`. Without that key the CLI falls back
to the plugin's Claude `agents/` directory and warns about `maxTurns`, a
Claude-only field, at every launch. Two Claude settings have no equivalent there:
the 60-turn cap does not apply, which leaves the budget in the agent's prompt,
and the reviewer runs on the session's model instead of `sonnet`.

The build renders one `.agent.md` per subagent (`gen_copilot_agents.py`, drift
gate `check_copilot_agents.py`). The subagent's Claude `tools` (`Read`/`Grep`/
`Glob`) are mapped to VS Code's read-only built-in tool sets (`read`,
`search`), so the ported reviewer stays write-free on VS Code the same way it is
in Claude Code. The frontmatter opens the file and the generated-file comment
follows it: Copilot parses no frontmatter behind a leading comment, which would
silently drop `tools` (and, on a path-scoped instructions file, `applyTo`).

## Scope preconditions in the flat file

A scoped rule that is *not* area-specific stays in `copilot-instructions.md`,
because there is no `applyTo` glob that means "this repo is on the e22 org pack"
or "this repo's tracker is GitHub". The flat file cannot test a repo trait, so
the generator states the trait as a **precondition** the reader can check
instead: `SCOPE_PRECONDITIONS` in `gen_copilot_instructions.py` emits a
blockquote under the rule's heading -

> **Applies only to a repo on the e22 org pack** - `policy/org.yml` with
> `pack: e22`, which is also what an absent file means. [...]

Six sections carry one today (the org pack's stack and commands rules, the
OpenSpec backend, issue-first, the worktree-services rule, and the
autonomous-loop rule). The map is keyed by
**token**, not by rule, so a new trait-scoped rule inherits the qualification
rather than depending on its author writing a conditional first sentence - and
`check_copilot_instructions.py` fails when a token appears in neither
`SCOPE_PRECONDITIONS` nor the deliberate `UNQUALIFIED_TOKENS` exemption list.
That gate exists because of [#577](https://github.com/element22llc/e22-plugins/issues/577),
where rule 33 told native `spec/` repos "This repo carries an `openspec/`
spine".

A **path-scoped** rule (next section) drops only the arm its `applyTo` glob
stands in for, named by `gated_by` in `SCOPED_RULES`. Every other `&` arm of its
token still gets its precondition: `infra.instructions.md` is gated on IaC files
by the glob, and still says it applies only to a repo on the e22 org pack.

## Path-scoped instructions

Most rules are repo-wide and live in the flat `copilot-instructions.md`. A rule
that is genuinely area-specific - currently the infra/IaC stack rule - is emitted
instead as a **path-scoped instruction file**,
`.github/instructions/<name>.instructions.md`, carrying an `applyTo` glob so
Copilot loads it only when working on matching files (e.g. `**/*.tf`, `infra/**`).
This is the Copilot analog of the Claude SessionStart hook's `inject-when` trait
gating; the same rule source drives both, and a scoped rule is **excluded** from
the flat file so it never double-loads. The same generator + drift gate as the
flat instructions (`gen_copilot_instructions.py` / `check_copilot_instructions.py`)
keeps them in sync.

!!! warning "A scoped rule reaches VS Code only"
    Because the exclusion is unconditional (`iter_rule_files` filters `SCOPED_RULES`),
    a path-scoped rule is **not** in `.github/copilot-instructions.md` - today that
    means rule `12-stack-infra`, the IaC stack standards. That directory is read by
    Copilot in VS Code and by the cloud coding agent; whether the Copilot **CLI**
    reads it is unverified here, so a CLI teammate working on Terraform may receive
    no IaC standards. If you need them there, load the file explicitly.

    Do not "fix" this by dropping the rule from `SCOPED_RULES`: that key drives both
    the flat-file exclusion *and* the scoped emission, and `main()` prunes the
    orphaned file - so you would move the rule into every consumer's always-on
    context and delete `infra.instructions.md`, not resolve the gap.

Repo-specific Copilot guidance you author yourself also goes in a *separate*
`*.instructions.md` you own - never edit the steer-generated ones.

## MCP servers in VS Code

Copilot in VS Code does **not** read the plugin's MCP config. So the scaffold ships **`.vscode/mcp.json`** - VS Code's `servers`
schema - mirroring the same servers: the **GitHub** MCP server that the tracker
gateway (`tracker-sync`, reached through `/steer-work` and its `issues` mode - it is
`user-invocable: false`, so no one types it directly) is built around, and
**context7** for current library docs. The GitHub server carries no token: VS
Code signs in with the user's GitHub account on first use. It must not prompt
for a PAT through a `${input:...}` variable, because VS Code's **Copilot harness**
(the default for new chat sessions from VS Code 1.142) does not forward servers
that need interactive input, so the server would be missing there. Without it,
Copilot's tracker workflow falls back to `gh` only.

Like the other Copilot artifacts, this file is **generated** - `gen_copilot_mcp.py`
renders it from the plugin's `.claude-plugin/mcp.json` (`mise run gen:copilot`),
translating the one sanctioned difference: the Claude-side PAT header is dropped,
since VS Code signs in itself (the placeholders are listed in the generator's
`SIGN_IN`). A byte-equality drift gate
(`check_copilot_mcp.py`, part of `plugin-check`) fails the build if the committed
mirror falls out of sync. Edit `.claude-plugin/mcp.json` and regenerate - never
hand-edit the template **in this repo**.

**The Copilot CLI** gets the same servers from the installed plugin, through a
second generated copy, `plugins/steer/.github/mcp.json`, which the Copilot
manifest names in `mcpServers`. It drops the same header: the CLI signs in to
GitHub's server with your account and loads the same toolset Claude Code gets.
The Claude config cannot sit at the plugin root as `.mcp.json`, because the CLI
loads a root `.mcp.json` ahead of any manifest field. It would then send the
unresolved `${user_config.github_pat}` and the server would fail with
"Authorization header is badly formatted" (observed on CLI 1.0.104). The same
gate fails if a plugin-root `.mcp.json` reappears.

That byte-gate governs the plugin-side template only. Unlike the four artifacts
under `.github/`, the **installed** `.vscode/mcp.json` is not steer-managed: it sits
outside `/steer:setup sync`'s `agent-surface-current` capability, so a consumer owns
their copy and is expected to merge additively and remove servers they don't use.
Nothing re-copies it over their edits; only a one-shot ledger migration amends it.

## Cloud coding agent (opt-in)

The **GitHub-side Copilot coding agent** (assign it an issue, it works in an
ephemeral environment and opens a PR) reads the same
`.github/copilot-instructions.md` + `.github/instructions/` for standards. To make
it boot a steer repo correctly, the scaffold carries
**`.github/workflows/copilot-setup-steps.yml`** - it installs the pinned mise
toolchain and runs `dev:setup`. The job name `copilot-setup-steps` is required;
MCP + firewall for the agent are set in repo **Settings -> Copilot -> Coding agent**,
not in-repo.

It is **opt-in** - `/steer:setup init` does not install it automatically; add it only
for repos that use the coding agent. It fits steer's autonomous-loop rules: the
coding agent opens draft PRs and never merges, so the human merge gate stands.
Point it only at PR-flow repos (protected `main`), never solo-trunk.

## Gate hooks on Copilot

**Hook enforcement is guaranteed on Claude Code only.** The Copilot CLI hook
variant - `hooks/copilot-hooks.json`, its generator, its drift gate and the
`STEER_HOOK_TARGET=copilot` branches inside the hook scripts - retired: it cost a
second manifest, a per-hook porting decision and a softened envelope for a surface
steer never promised parity on.

**Both Copilot surfaces get the hooks incidentally.** Copilot Chat in VS Code
detects steer as a Claude-format plugin, and the Copilot CLI loads
`hooks/hooks.json` by default convention; both run it with Claude's envelope and
export `CLAUDE_PLUGIN_ROOT`. VS Code ignores matchers, so every hook runs on
every matching event; the CLI applies Claude's matcher semantics to PascalCase
events and skips events it does not know (`CwdChanged`, `WorktreeRemove`). So the
`PreToolUse` gates fire. The version-pin gate reads each surface's own write
payload - `create`, `edit` and `apply_patch` from the Copilot runtime (the CLI,
the app and VS Code's Copilot harness), and the `create_file` family from VS
Code's deprecated Local harness - and answers with a hard **`deny`**. That is
verified live on CLI 1.0.122-1 and 1.0.128-2; the Local payloads are read from the
code bundled with VS Code 1.144, not run live. Notebook edits are not covered on
Copilot. The SessionStart and Stop hooks run too: the ruleset injector recognises the Copilot payload shape and
answers with the JSON envelope (see [Why the surfaces differ](#why-the-surfaces-differ)),
and so do the advisory notices (`session-checks.sh`, `orient-session.sh`).
The comment-density notice (`check-comment-density.sh`) reaches the model on the
CLI after a `create` or `edit` call (verified on 1.0.122-1 and 1.0.128-2). GPT
models write through `apply_patch` instead, whose payload is the bare patch text
with no path field, so the notice stays silent there. None of that is a promise - it is what the surfaces
happen to do today, and a Copilot change could stop it without steer being at
fault.

The advisory spec-first / issue-first nudges, and the issue-create contract guard
in `check-bash-actions.sh`, were never ported anywhere: their intent is carried by
the standards in `.github/copilot-instructions.md`.

## Known limitations

- **Helper scripts need a local steer copy.** A skill step that runs a helper
  (`sh "${STEER_PLUGIN_ROOT}/scripts/..."`) needs a local steer copy. The skill
  probes for one - the variable, the Copilot CLI install, a checkout - since no
  host exports the variable; with none found the agent skips the step and says
  so. Directory links go to a GitHub `tree/` page, which an agent cannot read
  in one fetch. Detail in
  [Known limitations](../reference/known-limitations.md#the-cross-tool-agentsskills-tree-helper-scripts-need-a-local-steer-copy).
- **Tool-permission scoping is inert.** See [Skills on Copilot](#skills-on-copilot) -
  the bodies themselves port in full, but neither frontmatter tool field does
  anything here. `disallowed-tools` removes nothing from the pool, where Claude Code
  at least removes those tools for the invoking turn; `allowed-tools` pre-approves
  nothing, though it grants without restricting in Claude Code either. Both limits
  port as instructions only. (The `steer-reviewer` subagent does port as a
  [custom agent](#custom-agents-on-copilot).)
- **No status band or `/steer_snapshot` off Claude Code.** Both come from a
  Claude Code mod, which no Copilot surface loads. The Copilot CLI reads past
  the `modules` key in `hooks.json` and runs the shell hooks as before. The
  command's underscore keeps it out of the `/steer-<skill>` names Copilot
  shows, so it is never mistaken for a missing skill; `/steer-next` reports the
  same workspace state there.
- **No hook guarantee off Claude Code.** The CLI and VS Code run
  `hooks/hooks.json` incidentally. The version-pin gate
  denies on both, except in a notebook edit. The advisory nudges live in the
  standards text, not as hooks. The advisory SessionStart notices arrive, except
  the changes-requested line, which is Claude Code only. The comment-density
  notice reaches the CLI too, but not after an `apply_patch` write (GPT models).
- **Invocation form differs by surface, and the instructions file is shared.**
  `.github/copilot-instructions.md` carries the rules verbatim, so every skill
  cross-reference in them reads `/steer:<skill>`. In VS Code the invocable form is
  `/steer-<skill>` (the `.agents/skills/` tree); on the CLI skills load from the
  plugin manifest. Because one file serves both surfaces, a blanket rewrite would
  be wrong for one of them - the generated file therefore opens with a note stating
  the mapping. The skill-tree artifacts *are* rewritten to the hyphen form by
  `gen_agent_skills.py`.
- **The committed file is the floor, the hook is the bonus.** Where the plugin
  is installed, both Copilot surfaces also receive the live ruleset from the
  SessionStart hook, except when the committed file is byte-identical to the
  plugin's own copy: those rules are then already loaded, so the hook injects
  only the path-scoped rules the file leaves out, under a one-line notice,
  instead of a second ~50 KB copy. Where it is not - the
  cloud agent, code review, a teammate without the plugin - the committed
  `.github/copilot-instructions.md` is the whole always-on surface. It is
  installed by `/steer:setup init` and refreshed by `/steer:setup sync`; a repo
  that never ran either gets no standards there.
- **Polyrepo topology needs the plugin.** Workspace/member role detection is
  emitted by the `orient-session.sh` SessionStart hook. There is deliberately no
  always-on polyrepo *rule* for the generator to carry, so a Copilot surface that
  loads no plugins (the cloud agent, code review) gets no topology note. The full
  topology is in the polyrepo reference (`/steer:reference polyrepo`).
- **Worktree `mise trust` inheritance is guaranteed on Claude Code only.**
  `check-worktree-trust.sh` runs on `SessionStart` and `CwdChanged`. A Copilot
  session started in a linked worktree inherits the trust incidentally, with the
  other SessionStart checks. The CLI skips `CwdChanged`, so a session that
  *enters* one does **not** inherit the primary checkout's trust, and its first `mise run ...` fails on
  *trust*, not on the task - the cost a polyrepo pays per member per feature. The
  standards carry the remedy instead of a hook: rule `45-delivery` -> Parallel worktrees tells the agent
  to run `mise trust` in the worktree before its first `mise run ...` - only when
  the primary checkout is already trusted, the same condition the hook applies -
  and otherwise to ask the human to run `mise trust && mise install` there, so no
  surface creates first-time trust. `mise trust` is idempotent, so the instruction
  is also free on Claude Code where the check already ran.
- **Worktree *teardown* is Claude-only too.** Stopping a worktree's Docker stack
  is now done by two Claude-Code lifecycle hooks (`SessionEnd` -> `docker:down`,
  `WorktreeRemove` -> `docker:clean`), and neither event exists on a Copilot
  surface - so Copilot gets neither. This is exactly the trap this
  page exists to avoid: an unscoped rule asserting a safety net that is not there.
  Rule `47-worktree-services` therefore makes no hook claim and leaves
  `mise run docker:clean` as the agent's own job on every surface. (On Claude Code neither half is dependable: `WorktreeRemove` fires only
  for worktrees a `WorktreeCreate` hook created, and the `SessionEnd` half runs
  detached after the session - see
  [Hooks -> Lifecycle events](../reference/hooks.md#lifecycle-events).)
  What *is* surface-agnostic is the per-worktree `COMPOSE_PROJECT_NAME`/port
  offset: it comes from the scaffold's `mise` config
  (`scripts/worktree-env.sh`), not from a hook.
- **SessionStart *notices* are incidental, so the rules do not promise them.**
  Beyond the worktree check above, three always-on *notices* used to tell the
  agent a SessionStart hook would flag a condition: a missing `/spec` spine
  (rule `00-router`), an in-progress `spec/BUILD-STATUS.md` (rule `05-roles`),
  and recorded hook faults (`00-router` -> When steer itself misbehaves - two of
  the three now live in the router, which absorbed the self-report rule in 6.6). On a surface that runs
  no hooks the notice never comes, and its *absence* reads as "condition not
  present," which is worse than no promise at all. Those sentences are gone: the
  rules name the condition itself - a repo with no `/spec` spine, a
  `spec/BUILD-STATUS.md` whose Handoff gate has an unchecked box - and the
  self-report rule lists a recorded hook fault as one kind of steer defect,
  with no promise that a hook announces it.
  Likewise rule `10-stack` no longer claims a hook **denies** stale image-major
  pins: that deny is guaranteed on Claude Code only, so the rule states the pin policy - an older image
  major says why on its line with `# steer:allow-pin <reason>` - without naming a hook.
- **One further rule scoped, two whose detail moved out, plus one skill.** The same
  sweep, finished. Rule `90-design-sources` pointed at the `frontend-design`
  plugin, which the Copilot marketplace does not list, so it was scoped to Claude
  Code inline (the rule has since left the always-on payload for
  `DESIGN-SOURCES.md`, which carries the same qualification). Two others no longer need scoping because the surface-specific
  detail left the rule entirely: rule `61-gates` -> Hotfix is now surface-neutral about the
  `hotfix/<n>-slug` prefix (the reconciliation it used to name is the `Stop` hook
  `reconcile-issue-first.sh`, which Copilot runs only incidentally, with no
  parity promise, so there the prefix carries the convention alone), and rule
  `36-issue-first` no longer enumerates the `allow`/`ask` permission tiers. Those
  tiers are Claude Code's - they live in `.claude/settings.json` and Claude skill
  frontmatter, and are documented in the plugin's `ISSUE-WORKFLOW.md`, which the
  flat Copilot standards file does not carry; Copilot applies its own host
  permissions instead, which is what the rule's surviving text describes. And
  `/steer:spec questions` leaned on
  `check-open-questions.sh` for both the backlog nudge and the 14-day blocking
  escalation with no alternative - its body now tells any other surface to apply
  that age test by hand.
- **Manual refresh.** Unlike Claude Code's live injection, the Copilot files must
  be regenerated after a plugin update (see above).
- **Hooks are Preview.** Copilot's plugin hooks are Preview and can be disabled
  by org policy, so the standards delivery never depends on them. steer ships
  no Copilot-specific hook: the surfaces run the Claude `hooks.json`
  incidentally (see [Gate hooks on Copilot](#gate-hooks-on-copilot)).
