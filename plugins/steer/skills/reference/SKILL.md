---
name: reference
description: "Load one of steer's full reference docs: conventions, traceability, design-sources, context-hygiene, architecture-diagrams, artifacts, gates, polyrepo, stacks."
when_to_use: "Reached when a rule or skill names a topic."
argument-hint: "[conventions | traceability | design-sources | context-hygiene | architecture-diagrams | artifacts | gates | polyrepo | stacks]"
# Internal prose loader. The rules and the skills name the topic they need
# (`/steer:reference conventions`), so the model reaches this skill from a
# cross-reference rather than the user picking a doc name off a menu - and the
# listing no longer pays for trigger vocabulary the cross-references already carry.
user-invocable: false
# No disallowed-tools: rules send an implementing session here mid-run, and a
# subagent keeps a skill's disallowed tools for its whole run (#1079).
---

<!-- steer:modes conventions,traceability,design-sources,context-hygiene,architecture-diagrams,artifacts,gates,polyrepo,stacks -->

# Reference prose loader

Pick the topic for the question and **open the bundled reference file** for it,
then answer from that file. These are the full-detail companions to the lean
always-on rules - open the file rather than answering from memory, and if
something is genuinely unclear or the project warrants deviating, record an ADR
(`/steer:spec adr`) rather than guessing.

| Topic | Reference file | Use for |
|---|---|---|
| `conventions` | `CONVENTIONS.md` | Tooling/convention questions, stack-default rationale. |
| `traceability` | `TRACEABILITY.md` | Living docs, learnings and their enforcement ladder, tracker refs, drift flags, audit evidence, PO vs dev split, keeping internal ids out of end-user copy. |
| `design-sources` | `DESIGN-SOURCES.md` | Features from a Claude Design export or link (a Design Artifact canvas included), Figma, or screenshots; a Design System Artifact as the source of `DESIGN.md`. |
| `context-hygiene` | `CONTEXT-HYGIENE.md` | Keeping a long/multi-phase run from bloating the session; subagent delegation and durable state that survives compaction. |
| `architecture-diagrams` | `ARCHITECTURE-DIAGRAMS.md` | Authoring/maintaining the standard diagram set (containers, data flow, deployment, data model): Tier 1 Mermaid vs Tier 2 LikeC4, which diagram types, and keeping it in sync. |
| `artifacts` | `ARTIFACTS.md` | How a skill renders a shareable page as a Claude Artifact: when to, the derived-view discipline, which Artifact type each skill uses (Docs, Slides, Dashboard), the types used only on request (Whiteboard, Sheets, Design, Motion), which Design System a render is drawn on, and the hand-written HTML fallback with its mechanics and styling contract, the temp-path write invariant, the fillable-page return leg, and Markdown output (on request or as the fallback). |
| `gates` | `GATES.md` | Ratifying an ADR, approving an intent, or signing off a plan **in-session**: the three-option prompt, what it must show, how the decision is recorded, the gates no prompt can satisfy, and which questions are worth asking at all (cheap or hard to reverse). |
| `polyrepo` | `POLYREPO.md` | A product spanning several repos: the workspace/member split, where each spec artifact lives, resolving the spine from a member, honest report scope, and what crosses the repo edge (sub-issues and qualified closing keywords yes, drift gates no). |
| `stacks` | `STACKS.md` | GitHub native stacked PRs and the `gh stack` CLI: telling a stack number from an issue or PR, resolving one read-only, how stacks merge and rebase, linking a dependent issue branch's PR into a stack, and what steer never runs (`gh stack merge`). |

## Load the file, don't answer from the table

Each topic maps to one file under
`${CLAUDE_PLUGIN_ROOT}/templates/reference/`:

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

**Open the answer with its source** - "From `/steer:reference <topic>`
(`<FILE>.md`): ..." - and say where the file is silent rather than filling the
gap from memory. That first line is this skill's attribution (`NEXT-ACTIONS.md`
section 5); it carries no handoff block.

If you need a fuller contents listing to choose between two topics, read
[`COVERAGE.md`](${CLAUDE_PLUGIN_ROOT}/skills/reference/COVERAGE.md) - an index
of what each doc contains. It is still an index, not the prose.
