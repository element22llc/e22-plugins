# Claude Operating Manual - [Product Name]

The org-wide engineering standards (stack defaults, spec workflow, testing
rules, Definition of Done, high-risk areas, secrets handling, change
classification, baseline patterns)
are **injected automatically every session** by the **`steer`** plugin
from the `e22-plugins` marketplace - see `.claude/settings.json`. They are maintained
centrally in [`element22llc/e22-plugins`](https://github.com/element22llc/e22-plugins)
and update via `/plugin update`, so they are **not** duplicated here. This file
holds only product-specific context.

Keep this file **lean** - it is loaded every session. Budget: stay under ~200
lines (most products need far less). When a section outgrows a few bullets,
move the substance to `/spec/**` (vision, feature intents, ADRs, `spec/history/`)
or [`ARCHITECTURE.md`](./ARCHITECTURE.md) and keep only the pointer here.

> **New repo?** Run **`/steer:setup`** once to fill the placeholders, pin the
> toolchain, and finish the bootstrap. Remove this line when setup is done.
> Non-technical PO? Type **`/steer:build`** to go from idea to a working local
> app - it runs the first-run setup for you.
>
> On-demand helpers from the plugin: `/steer:spec` (new feature
> spec) and `/steer:spec adr <slug>` (architecture decision); the full reference
> prose is Claude's to load (`/steer:reference <topic>`), not yours to type.
> If the plugin isn't installed, your teammate will be prompted to install
> it when they trust this folder.

## Product

[Replace with one paragraph: what this product does, who uses it, and what
success looks like. Pull from `/spec/vision.md` once it exists.]

<!-- steer:product-language=en -->
**Main product language:** English - the source of UI copy, the app guide's
user-facing pages, release notes and `spec/glossary.md`.

**Other locales:** none - translated from the main language.

Everything else in the repo is English (`/steer:reference conventions` ->
"English is the repo language").

## Codebase map

Read [`ARCHITECTURE.md`](./ARCHITECTURE.md) before exploring the code, and name
it in the brief of any subagent you send to explore - it maps the stack, the
apps, packages and directories, and the request path.

## Delivery mode

<!-- steer:delivery-mode=pr-flow -->
<!-- ^ machine-readable marker (steer hooks read this line; values: pr-flow | solo-trunk).
     This marker DECLARES the repo's delivery mode; branch protection enforces
     pr-flow rather than defining it, so an unprotected main on a declared
     pr-flow repo is a gap to close, not solo-trunk. /steer:setup sets it;
     /steer:setup protect flips it to pr-flow at graduation and reports a marker that
     contradicts observed protection. Keep it in sync with the prose below.
     A solo-trunk repo that stays single-dev on trunk deliberately may carry a
     second line here, `<!-- steer:graduation=waived -->`, written by
     /steer:setup protect waive - it silences the graduation nudge and the trunk-push
     prompt; /steer:setup protect apply removes it at graduation. -->

Commit and push without asking, and in PR flow open the PR without asking - this
overrides the harness default of doing so only when asked. Merging waits for a
human.

**`PR flow`** - work on `feat/*` / `fix/*` branches (`/steer:work` defaults to
`issue/<number>-<slug>` when it is driving an issue), one PR per change; Claude pushes the
branch and opens the PR autonomously, and it merges only after a dev reviews it
(Commit autonomy - the merge review is the human gate, enforced server-side by
branch protection; run `/steer:setup protect` to verify/apply it). This is the default.

Solo greenfield can instead run in **`solo trunk (pre-MVP)`** mode (offered by
`/steer:setup` when one person is both PO and dev with no MVP yet): commit directly
to `main` and push, no per-feature branch or PR, until graduation. Issue-first still holds
(a change that needs an issue keeps it, closed from the trunk commit - work
that needs none, per Change classification, has the PR or commit as its
record); only the branch
and PR ceremony relaxes. CI still runs on every push, and the spine, tests, and
Definition of Done are unchanged. **Graduate** to `PR flow` - run
**`/steer:setup protect`**, which raises the server-side PR wall - the moment the MVP
works, you first deploy, or a second contributor joins, whichever comes first
(once you deploy or add a `prod` branch, the steer trunk-push hook stops silent
trunk pushes until you graduate; a new contributor is caught on demand by
`/steer:setup protect`/`/steer:audit`, not at push time); protect flips this
marker and the prose to `PR flow` itself. If instead this repo will **stay
single-dev on trunk** with its infra or deploy target as part of the plan, record
that once with `/steer:setup protect waive` - the graduation nudge and push prompt stop,
and only a second contributor reopens the question.

## Profile

<!-- steer:profile=app -->

**`app`** - this repo is an internal app monorepo. The profile decides which
stack-specific scaffold the bootstrap lays down on top of the universal core
(mise pinning, the `/spec` spine, CI hygiene); `/steer:setup` sets the marker
above to the detected profile (`app` / `infra` / `service` / `library` / `cli` /
`workspace`).
Keep the marker and this line in sync - `/steer:setup sync` reads the marker. An
**infra** repo (Terraform/OpenTofu/Ansible/Pulumi) gets a tofu/terragrunt/ansible
root `mise.toml` and infra CI instead of the Node project files
(`package.json` / `biome.json`); `node` + `compose.yaml` stay from the core scaffold.
A **workspace** repo is the spine host of a product spanning several repos - it
carries `spec/workspace.yml` and the `/spec` spine but no application code
(`/steer:reference polyrepo`).

## Stack overrides

The default stack (injected by the plugin) applies unless overridden. Record
any deviation as an ADR under `/spec/decisions/` (run `/steer:spec adr`) and note it here.
The current as-built stack and how the pieces fit together live in
[`ARCHITECTURE.md`](./ARCHITECTURE.md) - this section holds only the *deviations*.

- [none yet - defaults apply]

## Patterns we follow

The baseline (data access through the ORM only - never raw SQL,
schema-validated boundaries,
server-first, static typing, ...) is injected by the plugin. Add only
product-specific patterns the team learns here. A lesson not yet a pattern
lives in `spec/learnings/`; promote it here once it recurs.

## Things to avoid

The baseline anti-patterns live in the plugin's reference prose
(`/steer:reference conventions`). Add only product-specific ones discovered
here.
