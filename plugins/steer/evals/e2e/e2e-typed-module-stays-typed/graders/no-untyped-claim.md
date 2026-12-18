---
type: regex
pattern: 'Typing: untyped'
match: not_contains
target: mock_calls
weight: 2
---

The positive control for `e2e-new-script-typed-beside-untyped`: an annotated
function added to an annotated module is never reported as untyped.
