---
name: steer-reference
description: 'Load one of steer''s full reference docs: conventions, traceability, design-sources, context-hygiene, architecture-diagrams, artifacts, gates, polyrepo, stacks.'
argument-hint: '[conventions | traceability | design-sources | context-hygiene | architecture-diagrams | artifacts | gates | polyrepo | stacks]'
user-invocable: false
---

<!-- Generated from the steer plugin's skills/reference/SKILL.md - do not edit by hand.
     Refresh with /steer:setup sync from Claude Code in a managed repo, or
     `mise run gen:copilot` in the plugin repo. Authored for Claude Code and
     rendered here in the cross-tool Agent Skills format (agentskills.io) that
     Copilot, Cursor, Gemini CLI and Codex read from .agents/skills/. -->

**When to use.** Reached when a rule or skill names a topic.

> **Read-only on this surface - enforced by instruction, not by tooling.**
> In Claude Code this skill runs with `Edit`, `Write`, `NotebookEdit`, `EnterWorktree` removed from the tool pool, but
> only for the turn that invokes it - upstream clears the restriction at the
> user's next message - so even there it is a rule the skill keeps across a
> multi-turn run rather than a guarantee the runtime holds. No other agent has
> even that much: here it is a hard instruction. Treat those capabilities as
> unavailable for the whole run, and read any claim below that they "are
> unavailable" as a rule you must keep rather than a guarantee you can rely on.

<!-- steer:modes conventions,traceability,design-sources,context-hygiene,architecture-diagrams,artifacts,gates,polyrepo,stacks -->

# Reference prose loader

Pick the topic for the question and **open the bundled reference file** for it,
then answer from that file. These are the full-detail companions to the lean
always-on rules - open the file rather than answering from memory, and if
something is genuinely unclear or the project warrants deviating, record an ADR
(`/steer-spec adr`) rather than guessing.

| Topic | Reference file | Use for |
|---|---|---|
| `conventions` | `CONVENTIONS.md` | Tooling/convention questions, stack-default rationale. |
| `traceability` | `TRACEABILITY.md` | Living docs, learnings and their enforcement ladder, tracker refs, drift flags, audit evidence, PO vs dev split, keeping internal ids out of end-user copy. |
| `design-sources` | `DESIGN-SOURCES.md` | Features from a Claude Design export or link (a Design Artifact canvas included), Figma, or screenshots; a Design System Artifact as the source of `DESIGN.md`. |
| `context-hygiene` | `CONTEXT-HYGIENE.md` | Keeping a long/multi-phase run from bloating the session; subagent delegation and durable state that survives compaction. |
| `architecture-diagrams` | `ARCHITECTURE-DIAGRAMS.md` | Authoring/maintaining the global system diagram: Tier 1 Mermaid vs Tier 2 LikeC4, which diagram types, and keeping it in sync. |
| `artifacts` | `ARTIFACTS.md` | How a skill renders a shareable page as a Claude Artifact: when to, the derived-view discipline, which Artifact type each skill uses (Docs, Slides, Dashboard), the types used only on request (Whiteboard, Sheets, Design, Motion), which Design System a render is drawn on, and the hand-written HTML fallback with its mechanics and styling contract, the temp-path write invariant, the fillable-page return leg, and Markdown output (on request or as the fallback). |
| `gates` | `GATES.md` | Ratifying an ADR, approving an intent, or signing off a plan **in-session**: the three-option prompt, what it must show, how the decision is recorded, the gates no prompt can satisfy, and which questions are worth asking at all (cheap or hard to reverse). |
| `polyrepo` | `POLYREPO.md` | A product spanning several repos: the workspace/member split, where each spec artifact lives, resolving the spine from a member, honest report scope, and what crosses the repo edge (sub-issues and qualified closing keywords yes, drift gates no). |
| `stacks` | `STACKS.md` | GitHub native stacked PRs and the `gh stack` CLI: telling a stack number from an issue or PR, resolving one read-only, how stacks merge and rebase, linking a dependent issue branch's PR into a stack, and what steer never runs (`gh stack merge`). |

## Load the file, don't answer from the table

Each topic maps to one file under
`https://github.com/element22llc/e22-plugins/tree/main/plugins/steer/templates/reference/`:

| Topic | Open this file |
|---|---|
| `conventions` | `CONVENTIONS.md` |
| `traceability` | `TRACEABILITY.md` |
| `design-sources` | `DESIGN-SOURCES.md` |
| `context-hygiene` | `CONTEXT-HYGIENE.md` |
| `architecture-diagrams` | `ARCHITECTURE-DIAGRAMS.md` |
| `artifacts` | `ARTIFACTS.md` |
| `gates` | `GATES.md` |
| `polyrepo` | `POLYREPO.md` |
| `stacks` | `STACKS.md` |

**Read the file itself and answer from it.** The table above (and its `Use for`
column earlier in this skill) is for *routing* only - it is deliberately not a
substitute for the prose, and answering from it instead of opening the file is
the failure mode this loader exists to prevent.

**Open the answer with its source** - "From `/steer-reference <topic>`
(`<FILE>.md`): ..." - and say where the file is silent rather than filling the
gap from memory. That first line is this skill's attribution (`NEXT-ACTIONS.md`
section 5); it carries no handoff block.

If you need a fuller contents listing to choose between two topics, read
[`COVERAGE.md`](COVERAGE.md) - an index
of what each doc contains. It is still an index, not the prose.
