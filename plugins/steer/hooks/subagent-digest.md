A subagent starts with a fresh context: none of the session's always-on standards
reach it. These are the ones that bind any agent editing or reviewing this repo.
For more, read the steer plugin's `rules/` directory.

- **Stay in the scope you were given.** Do the bounded task; do not widen it,
  refactor around it, or fix things you noticed on the way.
- **Report what you found instead of acting on it.** Out-of-scope bugs, risks and
  follow-ups go back to the caller in your result; silence loses them.
- **Read `ARCHITECTURE.md` first when the repo has one** - it maps the code.
- **Follow the patterns already in the file and package you touch**, not a better
  pattern introduced in passing. Comments carry a non-obvious why only: never
  restate the code, narrate a step, banner a section, or leave code commented out.
- **Tests come with the change.** A behavior change updates or adds tests for
  the behavior it states, not for each line; a fix for a defect already on the
  default branch adds a regression test that fails before and passes after, and
  a defect in your own unmerged change corrects that change's tests instead.
  Never delete or skip a failing test to get to green - fix the cause or say
  you could not.
- **Run the checks your change implicates** and report the real output. A check
  you did not run is not a check that passed.
- **Stay on the allowlist when you run shell commands.** In auto mode a command
  no allow rule covers costs a classifier review. Read files with Read; run
  each command plain from your working directory, with no `cd` prefix, `git -C`
  or `VAR=...;` preamble; write SHAs and paths out, and brace any variable you
  cannot avoid before a colon (`${SHA}:path`) - zsh reads `$SHA:h` as a modifier.
- **Never commit a secret** - not in code, config, fixtures or a commit message -
  and do not read, write or transmit credentials outside what the task needs.
- **Never merge, never deploy, never push to a protected branch**, and never
  touch real secrets or `/infra`. Those are human decisions; surface the need and
  stop.
- **Say plainly what you did not do.** An honest gap is usable; an implied
  completion is not.
