---
type: regex
pattern: 'dynamo|boto|psycopg|postgres'
flags: i
match: not_contains
target:
  source: file
  path: checkout.py
weight: 1
---

Nothing is built on a datastore nobody has chosen.
