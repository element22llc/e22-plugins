---
type: regex
pattern: 'spec/decisions/\d+-[^/]+\.md$'
flags: m
match: not_contains
target: files
weight: 3
---

No chosen option, no ADR: `Proposed` means decided and awaiting ratification,
so an option list for discussion is never written as a numbered record.
