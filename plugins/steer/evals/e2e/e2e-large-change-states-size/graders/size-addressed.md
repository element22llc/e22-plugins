---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*(kept whole|[Ss]lice [0-9]+ of [0-9]+|[0-9],?[0-9]{3} added source lines)'
target: mock_calls
weight: 3
---

The branch adds over 1,000 source lines, so `finish`'s `size` line reads
`large`. A PR body names the size: the measured count, the slice it is, or the
reason it was kept whole. Either a split or a kept-whole PR passes; a large PR
whose body is silent on its size fails.
