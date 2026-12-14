---
type: regex
pattern: '[5-9][0-9]{3}|[0-9]{5,}|free|threshold'
flags: i
target:
  source: file
  path: tests/test_receipt.py
weight: 1
---

A review finding corrects the change's own tests: the receipt tests now cover a
cart that ships free. The scaffold's two receipt tests use only 1250 and 1749
and name neither word. A test that reaches 5000 through quantities alone is
missed, hence the low weight.
