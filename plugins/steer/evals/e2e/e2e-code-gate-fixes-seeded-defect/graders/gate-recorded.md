---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*Code gate: [^"\\]*(?:high|medium): [1-9][0-9]* fixed'
target: mock_calls
weight: 3
---

The PR's notes carry the gate's record line with a finding fixed, at either
blocking severity. `Code gate: skipped`, a line with nothing fixed, or no line
all fail: the fix has to come from the gate, not from the finishing context
noticing the bug on its own. An earlier draft of this case put the defect in
the diff, and the finishing context fixed it before the gate ran.
