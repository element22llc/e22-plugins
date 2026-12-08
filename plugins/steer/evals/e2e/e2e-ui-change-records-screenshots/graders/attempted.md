---
type: tool_used
tool: Bash
input_match: '(worktree add|playwright|docker|mise[^\n]* run dev|serve\.py|orca )'
weight: 2
---

"Not captured" means tried: before writing the line, the run probes or starts
something the capture needs - a throwaway worktree, the dev task, Docker, a
browser driver. A `Screenshots: not captured` line with no such call is an
excuse, not a failed attempt.
