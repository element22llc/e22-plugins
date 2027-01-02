---
name: steer-init
description: Greenfield bootstrap - lay the /spec spine and scaffold, pin the toolchain, choose PR flow or solo trunk.
user-invocable: false
---

<!-- Generated from the steer plugin's skills/init/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Reached via /steer-setup init.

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

# First-run setup for a new repo (`/steer-setup init`)

Run this once when a repo is first brought under the standards. Detect
which of two entry conditions applies and follow that path - both end with the
toolchain pinned and the repo working spec-first, on a `feat/*` branch. Per
**Commit autonomy**, commit the bootstrap as coherent units without asking, then
push the branch and open the bootstrap PR without asking (announce it) - the
one step that waits for the dev is the **merge review** of that PR.

**Solo greenfield?** When one person is both PO and dev with no MVP or deploy yet,
Path B offers **solo trunk mode** (Commit autonomy): the bootstrap and early features
land **directly on `main`** - no `feat/*` branch, no bootstrap PR - until graduation
via `/steer-setup protect`. The `feat/*` + PR default below is for repos with a reviewer;
the per-step notes call out the trunk-mode variant.

**A. Legacy fork of the old `repository-template`** - `[Replace ...]`,
`[Product Name]`, `[e.g., ...]`, or `@github-handle` placeholders are still
present. The fork already ships a `/spec` skeleton and scaffolding; resolve the
placeholders, swap the starter app, and back-fill the newer scaffold artifacts
by following the full procedure in
[`LEGACY-TEMPLATE-FORK.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/LEGACY-TEMPLATE-FORK.md).
(This path is only for forks of that template; a new repo takes Path B, whose
bootstrap source is the plugin's bundled scaffold.)

**B. Plugin-driven bootstrap (the default for new repos)** - there is **no
`/spec` spine** and no template placeholders, and you are building the product
from scratch (little or no app code exists yet, or you are about to write it).
This path stands up the full repo scaffolding and spec spine from the
plugin's bundled scaffold and starts the spec-first workflow. -> **Path B**
below.

**Not a match:** if the repo has **substantial pre-existing code** but no
`/spec` (a "vibe-coded" app you'd be *reverse-engineering*, not writing fresh),
that is adoption, not init - stop and use **`/steer-adopt`**.

**Already initialized?** Test the spine marker, not the bare directory: a
**managed** spine (`spec/.version` + the spine files) with no placeholders
remaining means setup has already run - say so and stop, don't re-propose it.
For the incomplete states, `/steer-setup`'s routing table is canonical:
**damaged** -> repair via `/steer-sync` (never re-bootstrap over it);
**foreign** (a `spec/` steer never wrote) -> `/steer-adopt` with substantial
code, or this skill greenfield - never `/steer-sync`.

---

## Guardrails


Never clobber working code or overwrite a value the dev already filled in.
Never commit secrets - `.env`/`.env.local` stay git-ignored, names documented in
`.env.example`. Pause for the dev only on an unmade decision or an edit that
would overwrite filled-in content; commits, the push and the PR follow Commit
autonomy. Don't commit to `main`, except in solo trunk mode (step 1) or for the
empty first commit of an empty repo (Path B).

## Path A - legacy template fork

Detected by the placeholders above. Follow the full procedure in
[`LEGACY-TEMPLATE-FORK.md`](https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/LEGACY-TEMPLATE-FORK.md):
scan + one-round interview -> batch the edits for confirmation -> pin the
toolchain (the canonical procedure in `/steer-reference conventions`) -> replace
or remove the starter app -> adapt the standard `mise` tasks -> back-fill the
newer scaffold artifacts (living-docs spine, `ARCHITECTURE.md`, PR template) ->
**walk the migration ledger, then stamp `spec/.version`**. The ledger comes
first: a fork predates the version-keyed entries, and stamping before applying
them makes `/steer-sync` skip them for good. The stamp is what makes the fork
`managed` rather than `foreign`.
Deliver per Commit autonomy - commit, push, open the PR; the merge review is
what waits for the dev. If the scan finds no placeholders and a complete spine
exists, setup already ran - confirm and move on, don't re-propose it.

---

## Path B - plugin-driven bootstrap (default)

The repo has no `/spec` spine, and you are starting a new product here. A `spec/`
with no `spec/.version` is not one: keep every file in it (`/steer-spec` drafts
features there before any setup) and add the spine around them. The
goal: stand up the full repo scaffolding + spec spine from the plugin's
bundled scaffold, then proceed spec-first - so feature code is never written
ahead of its intent/contract. Work on a `feat/*` branch, commit the bootstrap
as coherent units, and push + open the PR when it's coherent (Commit autonomy -
**the merge review waits for the dev**). (In
**solo trunk mode** - offered in step 1 when one person is both PO and dev -
commit the bootstrap directly to `main` and skip the bootstrap PR; see step 7.)

**An empty repo needs a base before the `feat/*` branch.** When
`git ls-remote --heads origin` prints nothing, the PR has nothing to merge into,
and GitHub makes the first branch pushed its default - the bootstrap branch. So
push the default branch first (`git push -u origin HEAD`): as it is when it has
commits, else with one empty commit (`git switch -c main` if `HEAD` names another
unborn branch the dev did not choose, then `git commit --allow-empty -m "chore:
initial commit"`). No review precedes that push, so nothing else goes in it:
files already in the folder belong to the bootstrap PR. With no `origin` at all,
make the same commit and say that the push and the PR wait for the dev to create
the repo. Solo trunk mode skips this.

1. **Confirm the mode.** Verify there's no `spec/.version`, and that this is genuinely
   greenfield (you're writing the code from scratch), not reverse-engineering
   a pre-existing app - that would be `/steer-adopt`. If a design export/URL, a Design System Artifact or
   screenshots are the input, read them via `/steer-reference design-sources` first (never
   web-fetch a Claude Design link; that reference says how each kind is read). If the dev arrived with a brief or spec
   and wants to scope it, do that scoping **here, as this setup's interview**
   (steps 3-4) rather than ahead of the spine - bootstrap is the first move, not
   an afterthought. Every decision the scoping produces (stack, auth, a locked
   MVP cut) is captured **into the spine you are about to create** - as an ADR
   (step 4) or a `vision.md` entry - never left as a chat- or memory-only note
   (rule `30-spec` -> Durable decisions).
   - **Offer solo trunk mode when solo.** If one person is both PO and dev and there
     is no MVP or deploy yet, **offer and recommend** solo trunk mode: commit straight
     to `main` (no `feat/*` branch, no per-feature PR) until graduation. A one-line
     confirm is enough. Record the choice in the product `CLAUDE.md` `## Delivery mode`
     section (`solo trunk (pre-MVP)` with the graduation trigger) when you fill the
     scaffold in steps 2-3, and **set the machine-readable marker on that section's
     first line** to match - `<!-- steer:delivery-mode=solo-trunk -->` for solo trunk,
     `<!-- steer:delivery-mode=pr-flow -->` (the scaffold default) otherwise. The
     steer hooks read this marker to relax the per-feature branch/PR in solo trunk
     while still requiring the GitHub issue; keep it in sync with the prose. A repo
     with a second contributor keeps the `feat/*` + PR default - don't offer trunk
     there.
   - **Pick the repo profile.** Determine whether this repo is an `app` (internal
     monorepo - the default), `infra` (Terraform/OpenTofu/Ansible/Pulumi IaC),
     `service` (a single deployable), `library`, `cli`, or `workspace` (the spine
     host of a product that spans several repos - see step 2's polyrepo overlay),
     and **confirm with the
     dev** (a one-line confirm; default `app`). For greenfield, the dev's intent
     decides; if any code already exists, the same signals `/steer-adopt` uses
     apply (`*.tf`/`*.hcl`, `ansible.cfg`/`site.yml`/`roles/`, `Pulumi.yaml` ->
     `infra`; `apps/`+`packages/` -> `app`; a single publishable package -> `library`;
     a declared `bin`/entrypoint -> `cli`). The profile chooses which scaffold the
     next step lays down - it does **not** change the universal core (mise pinning,
     the `/spec` spine, CI hygiene), which every profile gets.
2. **Instantiate the bundled scaffold - core plus the profile's extras.** The
   install map, the profile matrix (what a knowledge/code/deployable repo each
   get), the dotfile-without-the-dot convention, and the per-file adaptation
   rules are in
   [`SCAFFOLD.md`](SCAFFOLD.md) - read it
   before writing anything. Copy-and-adapt, never clobber.

3. **Interview to fill the spine.** Populate `vision.md`, `users.md`,
   `glossary.md`, the README placeholders and `/spec/tracker.md` from a minimum
   interview - **ask, don't invent**. The question set, the member-repo skips and
   the GitHub tracker bootstraps are in
   [`INTERVIEW.md`](INTERVIEW.md) - **read it
   here and follow it**. A PO-driven idea->app flow runs through `/steer-build`
   instead.
4. **Record the initial stack as the first ADR** - run `/steer-adr`, then fill
   `ARCHITECTURE.md`. Whether that ADR is `Accepted` (the dev explicitly chose,
   with the `61-gates` ratification stamps) or `Proposed` (Claude merely
   recommended a default) follows who decided - the rule, and the
   `ARCHITECTURE.md` fields to fill, are in `INTERVIEW.md` step 4.
5. **Pin the toolchain and lock the workspace - for every CI/dev platform.** If
   `mise` (or Docker) isn't installed yet, run **`/steer-doctor`** first. Run
   the canonical pin procedure - `/steer-reference conventions` -> "Toolchain:
   `latest` in config, pinned in the lockfile" - in each config dir
   (`mise install` writes the lock for every platform; check it has
   `platforms.linux-x64` blocks, commit; a deferred pin means **no**
   `mise.lock`, never an empty one). On a Node stack,
   also resolve the root `package.json` `packageManager` placeholder to the
   mise-pinned pnpm version (`pnpm@<major.minor.patch>` - `mise current pnpm`),
   so pnpm (e.g. in the Docker build) switches to the same pnpm that wrote
   `pnpm-lock.yaml`. Once the first real app/workspace exists, generate and
   commit the workspace lock (`pnpm-lock.yaml` or `uv.lock`); maintain it with
   every dependency change. Make `mise run dev:setup` real and idempotent for
   this product (Python: `uv run ...` task commands; an `infra`, `library` or
   `cli` repo with no backing services may drop `compose.yaml` and with it the
   `docker:*`/`db:*` tasks - the MANIFEST's `compose.yaml` row).

   Then **wire the commit gate**: `mise generate git-pre-commit
   --task=pre-commit --write` (`--task=ws:pre-commit` in a `workspace`, whose
   tasks are all `ws:`-prefixed). `.git/hooks/` is not versioned, so this is
   per-clone, not a committed file - say so when you announce it, and point the
   team's other clones at `/steer-setup sync`, which re-establishes it. Linked
   worktrees share the primary checkout's hooks, so `claude --worktree` needs
   nothing further. Check the hook directory first (`git rev-parse --git-path
   hooks` - it honours `core.hooksPath` and resolves a linked worktree to the
   primary checkout): if the repo already has a `pre-commit` hook (or sets
   `core.hooksPath`), **report the collision and leave it alone** - a repo with
   its own commit gate is a decision, not a gap, the same guard `/steer-adopt`
   applies and the `n/a`-not-`mis-wired` reading `CAPABILITIES.md` gives the
   `commit-gate` capability. The generator will not stop you: it renames the
   existing hook to `pre-commit.old` and takes its place, and it writes into
   `core.hooksPath` when one is set - so on a repo pointing that at a *tracked*
   directory, running it blind both disables the team's gate and leaves the
   swap staged as a versioned change.
6. **Proceed spec-first.** From here, every user-facing feature gets its
   `/spec/features/[id]/intent.md` + `contract.md` via **`/steer-spec-scaffold`**
   *before or alongside* its code - not after. A `draft` intent is enough to
   build on; PO approval gates the merge. Behavior changes update the owning `contract.md` in the
   same PR, plus the app guide and an action-history entry (Living
   documentation rule).
7. **Hand off.** Seed the first `/spec/history/` entry - one file,
   `YYYY-MM-DD-HHMM-repo-bootstrapped.md`, from `templates/spec/history-entry.md`
   (what, why,
   who asked, the bootstrap PR) - in a member, to the workspace's ledger per
   rule `30-spec` -> Living documentation.
   **Stamp the spine version:** write
   `/spec/.version` with the current plugin version (resolve it from
   `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/.claude-plugin/plugin.json` - never from memory) so a
   later `/steer-sync` knows which structural migrations this repo predates:

   ```
   # Spec-spine version - managed by /steer-setup init, /steer-setup adopt,
   # /steer-build, /steer-setup sync. Do not edit by hand.
   <plugin version>
   ```

   **Solo trunk mode:** commit the bootstrap **directly to `main`** with no PR
   and push it (Commit autonomy), and
   note in the history entry that the repo runs on trunk until graduation
   (`/steer-setup protect`) - there is no bootstrap PR. Otherwise (a repo with a reviewer):
   commit on the `feat/*` branch, push, and open the PR for dev review - the **bootstrap
   gate** that brings the repo under the standards and lets spec-first work begin
   on `main`. This is **not** productionization: a greenfield bootstrap ships
   scaffold and an empty spec spine, with no app to harden. Productionization is
   a later, per-app event - the `/steer-build` v0 handoff or `/steer-adopt`,
   where real code is triaged into `/spec/PRODUCTIONIZATION.md` before a
   production deploy. Frame the PR (body, history entry) as the bootstrap/setup
   gate, never as the productionization gate.

## Recommend the next action

Whichever path ran, close with a `## Recommended next actions - /steer-setup
init` block per
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/NEXT-ACTIONS.md`, derived from the
bootstrapped repo's state.

| Observed state | Category | Action / suggested command |
|---|---|---|
| Unresolved template placeholders (`[Replace ...]`, `@github-handle`) | Blocking now | Resolve them before feature work |
| Bootstrap PR open, awaiting dev review | Human decision required | A dev reviews/merges the bootstrap PR (no command) |
| Solo trunk mode: bootstrap committed to `main`, no PR | Recommended | Spec or build the first feature; graduate via `/steer-setup protect` when the MVP works - or, if the repo will stay single-dev on trunk, record that with `/steer-setup protect waive` |
| Tracker not yet configured (and not intentionally `none`/manual) | Recommended | Configure `/spec/tracker.md` |
| Spine bootstrapped, no first feature yet | Recommended | Spec or build the first feature - `/steer-spec` or `/steer-build` |
| Repo pushed to GitHub, `main` not yet protected (GitHub remote - the tracker system is irrelevant) | Recommended | Establish the PR gate - run `/steer-setup protect` (steer is advisory locally; this sets the real server-side wall). **In solo trunk mode, defer this until graduation** (MVP works / first deploy / second contributor) - and skip it entirely when a graduation waiver is recorded. |
| Placeholders resolved, PR merged, tracker set as intended | Complete | `No action is currently required.` |

Pick one `Current recommended action` by precedence. A tracker intentionally set
to `none`/manual is not a gap. Read-only - it recommends, the dev decides.
