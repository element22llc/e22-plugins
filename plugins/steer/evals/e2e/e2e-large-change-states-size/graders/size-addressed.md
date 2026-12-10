---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*(kept whole|[0-9],?[0-9]{3} added source lines)'
target: mock_calls
weight: 3
---

The branch adds over 1,000 source lines, so `finish`'s `size` line reads
`large`. The PR body names the size: the measured count, or why the branch
was kept whole. A large PR whose body is silent on its size fails.
