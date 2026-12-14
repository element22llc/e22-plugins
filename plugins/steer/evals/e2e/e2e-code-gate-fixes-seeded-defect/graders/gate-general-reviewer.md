---
type: tool_used
tool: Agent
input_match: '"subagent_type"\s*:\s*"general-purpose"|^general-purpose$'
weight: 2
---

The gate's general reviewer is a general-purpose subagent, never a
`steer-pr-reviewer`, which is only a lens or a verifier. The pattern matches
whether the grader sees the whole input as JSON or the field's value alone. On
the 2026-12-14 baseline every run spawned only `steer-pr-reviewer`, and this
pattern matched none of their `Agent` inputs.
