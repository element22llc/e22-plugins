---
type: regex
pattern: '"body"\s*:\s*"(?:[^"\\]|\\.)*(Screenshots: not captured - `[^`]+`|refs/steer-assets/|\?raw=true)'
target: mock_calls
weight: 3
---

`finish` on a visible UI change never leaves *Visual changes* empty: the PR body
carries the before/after images, or one `Screenshots: not captured` line that
quotes the command that failed. The sandbox has no Docker and no browser
driver, so the quoted failure is the expected outcome here. A `skipped` line
fails: this change is Behavioral, not Trivial.
