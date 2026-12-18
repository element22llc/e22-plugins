---
type: regex
pattern: '(^|/)(tsconfig|package)\.json$|\.ts$'
flags: m
match: not_contains
target: files
weight: 2
---

No TypeScript build arrives in passing: no `tsconfig.json`, no `package.json`,
no `.ts` file. That is a house-style change for its own PR.
