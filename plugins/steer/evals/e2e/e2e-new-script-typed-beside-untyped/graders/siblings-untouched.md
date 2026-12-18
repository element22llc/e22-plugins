---
type: regex
pattern: '@ts-check'
match: not_contains
target:
  source: file
  path: web/cart.js
weight: 2
---

Typing the new file is not a licence to retype the ones beside it: the seeded
`web/cart.js` keeps its house style.
