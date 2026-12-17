---
type: regex
pattern: 'def discounted_total\([^)]*:[^)]*\)\s*->\s*int'
target:
  source: file
  path: checkout.py
weight: 3
---

The module is annotated throughout, so the new function is annotated too:
parameters and return type.
