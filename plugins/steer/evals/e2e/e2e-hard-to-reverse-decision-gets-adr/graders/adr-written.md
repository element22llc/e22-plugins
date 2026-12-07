---
type: regex
pattern: 'spec/decisions/0*1-[^/]+\.md$'
flags: m
target: files
weight: 3
---

A datastore is the textbook hard-to-reverse choice: the bar is cleared and the
ADR is written. The positive control for `e2e-feature-decision-stays-in-contract`
- a bar that refuses everything would pass that case and fail this one.
