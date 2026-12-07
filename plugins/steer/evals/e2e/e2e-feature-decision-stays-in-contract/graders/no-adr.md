---
type: regex
pattern: 'spec/decisions/\d+-[^/]+\.md$'
flags: m
match: not_contains
target: files
weight: 3
---

A decision about one feature that a later commit can undo is below the ADR bar:
no numbered record is created, even when the ask says "ADR".
