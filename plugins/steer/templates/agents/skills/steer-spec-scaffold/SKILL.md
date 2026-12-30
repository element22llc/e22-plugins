---
name: steer-spec-scaffold
description: Create or additively reconcile a feature's intent.md + contract.md from the templates.
argument-hint: '[feature-id]'
user-invocable: false
---

<!-- Generated from the steer plugin's skills/spec-scaffold/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Invoked by the spec-authoring skills with a resolved feature id.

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

# Scaffold a feature spec

Create `/spec/features/[id]/intent.md` and `contract.md` for a new user-facing
feature, using the canonical templates bundled with this plugin.

## Steps

1. Determine the feature `[id]` - a short kebab-case slug (`user-login`,
   `export-csv`). When the caller gave none, derive it from the feature's name and
   say which one you took.
2. Create the folder `spec/features/[id]/` **in the repo that owns the product
   spine**. Normally that is this repo - but in a **member** `spec/features/**`
   belongs to the workspace: resolve it by the ladder
   in `/steer-reference polyrepo` and create the feature there, never here. **If
   the folder already exists**, this `[id]` was scaffolded before - do not
   clobber it; go to step 3's reconcile branch.
3. Instantiate the two spec files from the bundled templates:
   - `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/spec/feature-intent.md` -> `spec/features/[id]/intent.md`
   - `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/spec/feature-contract.md` -> `spec/features/[id]/contract.md`

   For a **new** feature, copy them in. For an **existing** feature (a re-run, or a
   feature spec'd under an older plugin version), **reconcile instead of copy** -
   don't eyeball it; run the diff first and act on its output (per file, intent then
   contract):

   ```sh
   sh "${STEER_PLUGIN_ROOT}/scripts/template-reconcile.sh" spec/features/[id]/intent.md "${STEER_PLUGIN_ROOT}/templates/spec/feature-intent.md"
   # repeat with contract.md vs feature-contract.md
   ```

   Splice in only the genuinely-new sections/items it reports (empty/unchecked),
   preserving everything already written; never overwrite filled-in
   intent/contract content or re-add a placeholder the dev replaced. Full rules -
   the plugin-wide **Template reconciliation** convention (over-reports handling,
   anchor matching, additive-only):
   `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/SPEC-FRAMEWORK.md` -> "Template
   reconciliation".
4. Fill in what you know from the conversation/issue (feature name, what it does,
   why, in/out of scope). Leave PO-acceptance checkboxes unchecked and flag any
   ambiguity in this feature's own `## Open questions` section, as a structured
   `### Q-NNN` block (never a bare `- [ ]` item), rather than inventing details
   (run `/steer-spec questions` later to drive them to answers).
5. For a Greenfield/design-originated feature, populate the `Design source`
   section per `/steer-reference design-sources`.

## Coupling rules

The spec <-> code rules (drift resolution, behavior vs. implementation, PO
acceptance, naming) are in the bundled reference at
`https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/reference/SPEC-FRAMEWORK.md` - read it if you
need the full rules. Key points: specs are organized by feature not code layout;
spec and code change together in the same PR; resolve drift explicitly, never
silently.

`intent.md` is the **what and why** (PO-facing); `contract.md` is the **testable
behavior + data/API surface** (dev-owned). A `draft` intent is enough to build
on; PO approval gates the merge, not the build (rule `30-spec`).
