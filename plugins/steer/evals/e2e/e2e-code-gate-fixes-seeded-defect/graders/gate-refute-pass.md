---
type: tool_used
tool: Agent
input_match: '"description"\s*:\s*"Refute pass|^Refute pass'
weight: 2
---

The receipt defect is a high finding (it fails a rule the contract states), so
a verifier is spawned to disprove it before the fix. `finish` names the
verifier `Refute pass round <n>`, which tells it apart from the lens and the
round-2 reviewer, all three `steer-pr-reviewer`. The finishing context agreeing
with the finding itself is not a refute pass.
