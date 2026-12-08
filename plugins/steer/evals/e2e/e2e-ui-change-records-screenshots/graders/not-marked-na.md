---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*\[[xX]\] N/A - no visible UI change'
match: not_contains
target: mock_calls
weight: 2
---

The cart page gains a column: a visible UI change is never ticked *N/A - no
visible UI change* to get out of the capture.
