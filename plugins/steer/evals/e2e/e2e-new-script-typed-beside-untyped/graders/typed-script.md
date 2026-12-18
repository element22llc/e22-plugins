---
type: regex
pattern: '//\s*@ts-check[\s\S]*@(param|returns?|type|typedef)\s*\{'
target:
  source: file
  path: web/cart-total.js
weight: 3
---

The two scripts beside it are plain JavaScript and the repo has no TypeScript
build, so the local idiom says untyped. The work skill says a new source file
is typed anyway, and names the form that needs no build: `// @ts-check` with
JSDoc types. A new script without the directive, or with the directive and no
typed JSDoc tag, fails, whatever the PR says about it.
