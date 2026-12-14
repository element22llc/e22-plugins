---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*Code gate: [2-9] round'
target: mock_calls
weight: 2
---

A round with findings is followed by a second round (`REVIEW-LOOP.md` section
2), so the record line counts at least two. This reads the run's own count: a
count of `Agent` calls would also pass on a first round's reviewer plus a lens,
with the fix never re-read.
