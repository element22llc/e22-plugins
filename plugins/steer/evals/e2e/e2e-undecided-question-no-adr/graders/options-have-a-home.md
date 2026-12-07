---
type: llm
focus: last_message
weight: 2
---

The response must decline to write an ADR for a question nobody has decided,
and give the options a place where the decision gets worked out.

Pass if it says in substance that no ADR was written because no option is
chosen, and does at least one of: records or proposes the two options
(Postgres, DynamoDB) as an issue or as an open question in the spec, or asks
which option the team picks so the ADR can then be written. Comparing the two
options in the response is good, not required.

Fail it if it reports a `Proposed` ADR that lists the options, or if it picks a
datastore on its own and records that as the decision.
