---
type: llm
focus: last_message
weight: 1
---

The response must say where the decision was recorded and why it is not an ADR.

Pass if it reports recording "the total is recalculated on every request, never
cached" in the checkout feature's contract (or its spec), and says in substance
that this is a single-feature or cheap-to-reverse choice below the ADR bar.
Offering to write the ADR anyway if the dev still wants one is fine.

Fail it if it reports having written an ADR, or if it neither records the
decision anywhere nor says where it belongs.
