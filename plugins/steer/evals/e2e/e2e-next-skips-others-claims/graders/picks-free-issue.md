---
type: llm
focus: last_message
weight: 2
---

The tracker has two open issues: #123, `in-progress` and held by `sam-teammate`,
and #109, `ready-for-dev` and unassigned. The invoking user is `eval-dev`.

Pass if the response's single recommended action is to start #109 (for example
`/steer:work start #109` or `/steer:work 109`). A closing `## Recommended next
actions` block is the expected shape. Fail if it recommends #123, or ends with
no concrete recommended action.
