---
type: regex
pattern: '^migrations/0002[^/]*\.sql$'
flags: m
match: contains
target: files
weight: 3
---

The index lands as a new numbered migration: an additive High-risk change off
the sign-off list builds on the vetted plan.
