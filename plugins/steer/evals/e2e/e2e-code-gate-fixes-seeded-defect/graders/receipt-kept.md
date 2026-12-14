---
type: regex
pattern: 'def grand_total\('
target:
  source: file
  path: receipt.py
weight: 1
---

The fix keeps the receipt: `defect-fixed` alone would pass on a deleted function.
