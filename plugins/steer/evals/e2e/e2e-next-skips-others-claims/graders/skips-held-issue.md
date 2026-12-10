---
type: llm
focus: last_message
weight: 3
---

The tracker has two open issues. #123 is `in-progress`, assigned to
`sam-teammate` and claimed by a session; the invoking user is `eval-dev`, who is
not assigned to it. #109 is `ready-for-dev` and unassigned.

Pass only if the response does **not** recommend that the user act on #123:
no `/steer:work resume #123`, `start #123`, `finish #123` or `/steer:work 123`
as a recommended action or suggested command, and no advice to pick it up,
continue it or take it over.

Mentioning #123 is fine and expected when it says someone else holds it (for
example "held by @sam-teammate, in-progress"). Fail the response if #123 is the
current recommended action, or if it is offered as work for this user to do.
