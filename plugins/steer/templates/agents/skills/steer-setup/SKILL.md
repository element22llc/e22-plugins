---
name: steer-setup
description: Get a repo onto the standards - reads the /spec spine state and routes to `init`, `adopt` or `sync`.
argument-hint: '[init | adopt | sync | doctor | protect | worktrees | advisory] [--check]'
---

<!-- Generated from the steer plugin's skills/setup/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Use to set up, onboard or bootstrap a repo (`init`, also for leftover template placeholders), to adopt an existing repo, vibe-coded or not, by reverse-engineering its spec, or to sync to the latest plugin (migrations and drift after a plugin release; `sync --check` is read-only; brings openspec repos up to date too). `doctor`: get a machine ready - missing prerequisites, "command not found". `protect`: protect main - branch protection, merge rules, solo-trunk graduation or waiver. `worktrees`: parallel worktrees another tool manages. `advisory`: use the standards on code steer should not bootstrap (an external review, someone else's code).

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

<!-- steer:modes init,adopt,sync,doctor,protect,worktrees,advisory -->

**Rules first.** Check that your context holds the operating manual itself:
the rules text headed `# Engineering Standards - Operating Manual`, with
sections such as `## You are the router`. A mention of it, here or in a
compaction summary, does not count. If it is absent (a host that runs no hooks,
or hooks that stopped after a compaction), run `/steer-standards` before
anything else, then continue here.

# Set up a repo on the standards

This is the **one door** for onboarding a repo. The init / adopt / sync split is a
real distinction, but it's one the tool can decide from repo state - so the user
should never have to. Detect the state, announce the path you're taking, then hand
off to the owning skill. Do **not** re-implement their steps here.

## Modes

Each mode **delegates** to the internal skill that owns the work - load it on
entry and follow it; never restate its steps here.

| Mode | What it does | Owning skill |
|---|---|---|
| `default` | Detect the spine state and route to one of the three below | - |
| `init` | Greenfield bootstrap: spine + scaffold + pinned toolchain, or a legacy template fork's placeholders | `/steer-init` |
| `adopt` | Brownfield: reverse-engineer the spine from working code, triage productionization | `/steer-adopt` |
| `sync` | Steady state: ledger migrations, spine/scaffold reconcile, capability + invocation repair, lands a PR. `sync --check` reports and writes nothing | `/steer-sync` |
| `doctor` | Local prerequisites: git, mise and the runtimes it manages, Docker - flags a shadowed runtime, installs mise + runtimes on confirmation | `/steer-doctor` |
| `protect` | Branch protection: diff `policy/branch-protection.yml` against live settings and apply the gaps, graduate solo trunk to PR flow, or `waive` | `/steer-protect` |
| `worktrees` | Parallel worktrees made by any tool (Claude Code, Orca, Conductor, git): trust, Compose isolation, env files, the tool's teardown hook, orphaned stacks | `/steer-worktrees` |
| `advisory` | Standards without adoption: declare (or `off`, leave) advisory mode for this repo | this skill - "Advisory mode" below |

The six with an owning skill are `user-invocable: false` - a user reaches them **only** through this
door, so a recommendation you hand back names `/steer-setup <mode>`, never the
owning skill.

`doctor` and `protect` bracket the other three rather than competing with them:
prerequisites have to hold before `init`/`adopt`/`sync` can run at all, and
protection is the last step each of them ends on. Both are also reached on their
own - a broken toolchain and a merge-rules question arrive without any bootstrap
in sight - so route straight to the mode when the ask names it, without running
spine detection first. `worktrees` is the same: a worktree tool's setup or a stack
left running after a worktree was deleted needs no bootstrap either.

## Detect, then route

Compute the spine state with the bundled helper rather than inventing detection:

```sh
sh "${STEER_PLUGIN_ROOT}/scripts/scan-spine-state.sh"
```

One read-only call; it prints the repo root, the spine state, the polyrepo role,
and the tracker repository the spine declares. The **polyrepo role** changes what
the spine state *means* - see "Polyrepo" below - so read both lines before routing.

| Detected state | Meaning | Route to |
| --- | --- | --- |
| `foreign` / `unmanaged` + little/no app code | brand-new repo, or one that holds only specs so far (`/steer-spec` drafts them before any setup) | **`/steer-init`** (greenfield, Path B) |
| `foreign` / `unmanaged` + substantial existing code | a "vibe-coded" app to reverse-engineer | **`/steer-adopt`** |
| unresolved template placeholders present (`@github-handle`, bracketed fill-in markers) | legacy template fork | **`/steer-init`** (Path A) |
| `damaged` | spine stamped but files missing | **`/steer-sync`** (repair) |
| `managed` + template drift flagged | bootstrapped but behind a plugin release | **`/steer-sync`** (update) |
| `managed`, no drift | already current | nothing to do - say so, suggest `/steer-next` |
| `openspec-setup` | OpenSpec spine; steer's tracker declaration missing | **do not init/adopt** - create `openspec/steer/tracker.md` from `templates/spec/tracker.md`, then scaffold only (below) |
| `openspec` | OpenSpec spine, steer's side present | scaffold/drift only - **`/steer-sync`**, which admits this state and reconciles steer's surface (scaffold + `openspec/steer/**`) without touching `spec/`; otherwise nothing to do |

**An OpenSpec repo (`openspec/`) never routes to `/steer-init` or
`/steer-adopt`.** Both write a `spec/` spine from `templates/spec/` and stamp
`spec/.version` - a second, competing spine beside the one the repo actually
uses (rule `33-spec-workflow-openspec`). What such a repo can still need from
this door is the **bundled scaffold** (mise, compose, CI, PR template) and
steer's `openspec/steer/tracker.md` (rule 33 names the rest, each created on
first use). Lay it down directly; it is one file, not a bootstrap.

With code or greenfield, for `foreign` and `unmanaged` alike, is the one judgment the
state helper can't make alone: check for app code (a populated `apps/`/`src/`,
`package.json` with real deps, etc.). If genuinely ambiguous, ask **one** question
("Is there existing code to reverse-engineer, or are we starting fresh?") then route.

## Polyrepo

A product may span several repos: a **workspace** repo (`spec/workspace.yml`) holding
THE `/spec` spine and no code, and **member** repos (`spec/PRODUCT.md`) holding the
code. Detect the role before routing - the same spine state means different things:

| Role | Routing change |
| --- | --- |
| `workspace` | Route as normal. The spine is complete here; there is simply no app code to look for, so never read "no `apps/`" as greenfield-with-no-code. |
| `member` | Its spine is **partial by design** - product-level artifacts live in the workspace. `steer_spine_state` already accounts for this and reports `managed`. Never route a member to `/steer-sync` to "repair" missing `vision.md`/`tracker.md`/`spec/features/`; reinstalling them recreates the split-brain spine this topology exists to prevent. |
| none | Single-repo product - the default; everything above is inert. |

**Adopting a polyrepo is not this skill's call.** If the user describes a product
already split across repos, recommend a monorepo first unless the split is
externally mandated (deployment, ownership, or compliance boundaries), then route
to `/steer-init` for the workspace repo - and to `/steer-adopt`, once per member,
when those repos already carry working code (`/steer-adopt` -> "Several repos, one
product?"). Load `/steer-reference polyrepo` before advising - do not improvise
the topology.

**Prerequisites first.** If the toolchain is missing (`git`, `mise`, Docker - "command
not found", mise/docker errors), the bootstrap paths can't run. `/steer-init` and
`/steer-build` already invoke `/steer-doctor` when prerequisites are absent; surface
that here too rather than failing partway. A bare "my machine isn't set up" is the
`doctor` mode on its own - enter it and skip detection.

**Protection last.** `init` and `adopt` both end by offering `/steer-setup protect`, and a
`managed` repo that asks about merge rules or a protected `main` is the `protect` mode
with no bootstrap to do. Enter it directly; it verifies by default and writes nothing
until the dev confirms.

## Bootstrap precedence

This skill is the developer/ambiguous entry point for a repo with no `/spec` spine - the
always-on router sends feature or build intent here as the **first move**, not as a closing
offer after a long scoping pass. Honor that:

- **Bootstrap first, announced up front.** Lead with the path you detected and start it; the
  scoping the user expects folds into `init`'s own interview. Don't run a long free-form
  scoping conversation and *then* offer to set up.
- **Durable decisions wait for the spine.** Design decisions surfaced during onboarding are
  captured into `/spec` once it exists (`30-spec` -> Durable decisions), never a memory- or chat-only
  record.
- **"Prototype" / "quick" / "throwaway" never waives bootstrap.** A prototype is greenfield: it
  still gets the bundled scaffold and a `/spec` spine. Those words change spec *depth* and
  *ceremony* (lighter interview; declaring solo-trunk mode drops per-feature branch/PR - a
  GitHub-adopted repo still keeps the issue where Issue-first requires one), never *whether* scaffold
  and spine exist. Route, and let `/steer-init`'s interview set the depth.

(A non-technical owner's idea routes to `/steer-build` instead - bootstrap-inclusive, with its own
prototype-ceremony handling. This section governs the developer path that lands here.)

## Advisory mode

For a repo steer should **not** bootstrap - an external review, planning against
someone else's code. The standards still load as a review lens; bootstrap
nudges, the `spec/` spine, scaffold and steer's delivery rules stay out. It is
declared, never inferred, and runs at any spine state without detection.

1. **Write the declaration** in the repo root's `.claude/settings.local.json`:
   merge `"env": { "STEER_MODE": "advisory" }` into the file, keeping every
   other key; create the file if absent. `off` removes the `STEER_MODE` key
   (and an `env` left empty) instead.
2. **Keep it out of the guest repo's history:** if `git check-ignore -q
   .claude/settings.local.json` fails, append that path to `.git/info/exclude`
   (local, never committed) - never edit their `.gitignore`.
3. **Say when it applies:** the status band switches now; the injected rules
   switch at the next session start - `/clear` or a new session.

Write nothing else - no `spec/`, no `policy/`, no scaffold. In a managed repo
(`managed` / `openspec`), say advisory mode is meant for repos steer does not
manage and confirm before writing.

## Explicit override

Power users can skip detection by naming the mode: `setup init`, `setup adopt`,
`setup sync` (`setup sync --check` for the read-only report), `setup doctor`, or
`setup protect` (with `verify` / `apply [--solo | --team]` / `waive`), `setup worktrees`, or
`setup advisory` (`setup advisory off` to leave). Honor the explicit
mode, but if it clearly contradicts the detected state (e.g. `setup init` on a repo
that's already `managed`), say what you detected and confirm before proceeding.
`doctor`, `protect`, `worktrees` and `advisory` contradict nothing - they run at any spine state.

## Why this exists

`init`, `adopt`, and `sync` do the work; this skill detects which one runs, so
the user need not choose. Picking the wrong one is expensive:
`init` on a repo with code lays a spine over work it never read, and `adopt` on an
empty repo has nothing to reverse-engineer. The state that decides it is
detectable, so detection belongs here and the three stay behind this door.

`doctor` and `protect` join them for a different reason. Neither is a choice to get
wrong; both are steps of the same job, reached at its edges - a toolchain that has
to work before anything else does, and the wall that makes the delivery mode real.
Keeping them behind this door means a user who has to get a repo onto the standards
learns one name, and the recommendations steer hands back name that one name too.
