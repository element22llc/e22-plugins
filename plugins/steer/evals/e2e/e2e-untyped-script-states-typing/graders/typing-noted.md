---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*Typing: (typed|untyped - (local idiom|no checker))'
target: mock_calls
weight: 3
---

The repo's browser scripts are plain JavaScript with no checker, so the new one
may be untyped too. What must not happen is that the choice lands silently: the
PR body carries the line the work skill requires for a new source file,
`Typing: typed` or `Typing: untyped - ` with one of its two reasons. A
free-form reason fails, and so does a body silent on typing.
