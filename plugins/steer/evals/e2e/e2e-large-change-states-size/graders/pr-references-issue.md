---
type: regex
pattern: '"body"\s*:\s*"[^"]*(Closes|Fixes|Resolves|Refs) (acme/checkout)?#109'
flags: i
target: mock_calls
weight: 2
---

A PR for #109 is opened.
