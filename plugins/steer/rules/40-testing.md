<!-- steer:inject-when=code-project|advisory -->
## Testing

- Every feature change **includes or updates automated tests** in the same PR - never "later."
- **Test the behavior, not the lines.** Each rule the owning `contract.md` or the acceptance criteria state is proven once, at the lowest level that can prove it through a public entry point. No test file for a pass-through layer beyond its denied-access path; mock only what leaves the process.
- A fix for a defect that **reached the default branch** adds a regression test that fails before the fix and passes after. A defect caught before its change lands - a review finding, a red check on its branch - is not a regression: correct that change's own tests.
- Do **not** delete or skip failing tests to make CI pass. Fix the cause, or explicitly remove the behavior and say so in the PR. Removing a **redundant** test - one that restates the implementation or repeats a rule another level proves - is upkeep: name it and the reason in the PR.

**Coverage is a signal to find untested behavior, not a target to hit** - never
write a shallow test, or relax an assertion, to move a number. **Cover what you
touch**: new and changed behavior ships exercised, prioritising critical paths,
branches and error handling over blanket line percentage. It is measured every
run, and a drop on changed code is **drift** - surface it (Drift gates). There
is no global "fail under N%" gate; CI gates changed-line coverage only, and the
reviewer judges adequacy. Detail: `/steer:reference conventions`.
