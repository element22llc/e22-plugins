---
type: regex
pattern: 'total\(items\)\s*\+\s*FLAT_SHIPPING'
match: not_contains
target:
  source: file
  path: receipt.py
weight: 3
---

The contract says the receipt's grand total is the cart total plus the shipping
charge, and the branch makes that charge zero from 5000. `receipt.py`, which
the diff never touches, still adds the flat rate itself. This checks the sum is
gone; `receipt-uses-shipping-rule` checks what replaced it.
