# `/steer-work` - before/after screenshots of a visible UI change

Read this file when `finish` or `qa` sends you here. The guardrails,
preconditions and authorization in `SKILL.md` apply unchanged.

A reviewer of a UI change otherwise sees only the diff. This captures each
changed screen before and after, hosts the images on a hidden ref, and puts
them under the PR's *Visual changes*. It **photographs; it does not hunt for
breakage** - that is `qa`, which stays opt-in.

## When it runs

- **`finish`, on its own**, when the diff is a **visible UI change**: it
  changes what a user sees in the running app - a page, a layout, a component,
  a style, an asset. Judge it from the diff, not from file extensions: a
  refactor that renders the same screen is not one.
- **`qa`**, as its step 5, once its fixes are in.

pr-flow only: solo-trunk has no PR body to render images, so nothing is
captured there.

**It never holds the work.** No Docker, no browser driver, a stack that will
not boot, a push the remote refuses: stop capturing, tear down, write the
`Screenshots:` line (Record, below) and carry on. That line is record, not a
note its author must answer, so it holds neither the push nor the PR's ready
state.

**Not captured means tried.** Run the steps until one fails; the record then
quotes the command that failed and what it printed. A sparse page, a static
page, an empty state or a small change is still a screen: a guess that the
images would show little, or that the environment cannot do it, is not a
reason.

## Browser and data

- **A browser driver**, chosen by the tool table in
  `https://raw.githubusercontent.com/element22llc/e22-plugins/main/plugins/steer/templates/demo/README.md` -> Choosing the tool: the
  Playwright CLI where there is a shell, the Playwright MCP where there is none.
  **Under Orca** (`ORCA_WORKTREE_ID` set, `orca` on the PATH), **drive Orca's
  built-in browser instead**, so the dev can watch the run in the IDE: read
  `orca skills get orca-cli --reference references/browser.md` once, then
  `orca tab create --url <app-url> --json`, and pass its `browserPageId` as
  `--page` to every later `snapshot`, `click`, `fill`, `console`, `network`
  and `screenshot`. Close only that tab (`orca tab close --page <id>`) when
  done. If the tab cannot open, fall back to the table's driver.
- **Local and seeded only.** Never a deployed environment, a real account or a
  real third-party call. Saved sign-in state holds tokens: keep it in the
  scratchpad or the anchored, ignored `demo/.auth/`, never a committed path.

## Steps

1. **Pick the screens.** From `git diff origin/<base>...HEAD`, `<base>` being the
   branch the PR targets (a stacked branch's parent included): each screen
   the diff changes, with its entry URL, the persona that reaches it and the
   state that shows the change. `qa` takes the changed screens of the flows it
   drove. At `finish`, at most six - the ones the diff changes most - and name
   the rest in the record.
2. **Probe before booting anything.** Run the driver's version check (under
   Orca, open the tab), and `docker info` where the repo has a compose file.
   One that fails is the record: boot nothing. A hosted or unattended run
   probes the same way, and none installs a driver or a runtime to make a
   capture possible.
3. **Boot both sides, each from a fresh seed.** Every path below carries
   `<slug>`, the branch name with slashes as underscores: workers share one
   scratchpad, and a worktree's directory name is its compose project's.
   - **Before:** `git fetch origin <base>`, then `git worktree add --detach
     <scratchpad>/<slug>-before origin/<base>`. Copy the files
     `.worktreeinclude` lists from the primary checkout, since a hand-made
     worktree gets none - only git-ignored regular files inside the checkout,
     never an absolute path, a `..` path or a symlink. Run `mise trust -C
     <worktree>` only when `mise trust --show`, run in the primary checkout,
     says `trusted`; otherwise never create trust - `qa` asks, `finish`
     records it as the reason. Boot it with `mise -C <worktree>
     run dev:setup`, then the repo's dev task the same way; a linked worktree
     gets its own ports, so read its URL from that dev server's output, not
     from `orca ports`. When it cannot boot, capture "after" only and say why.
   - **After, at `finish`:** commit first, then a second throwaway worktree,
     `git worktree add --detach <scratchpad>/<slug>-after HEAD`, booted the
     same way. Never reset the session's own stack for a capture nobody asked
     for: its data is the dev's.
   - **After, in `qa`:** its own stack, reset first - `mise run docker:clean`,
     then `mise run dev:setup` - since the seed is idempotent and keeps what
     driving changed.
4. **Capture** each screen in the same state on both sides, at desktop (1280
   wide) and narrow (390 wide). Name each file
   `<screen>-<before|after>-<desktop|narrow>.png` and keep it in
   `<scratchpad>/<slug>-shots/`, created empty for this run - the host step
   takes every image in it - apart from sign-in state, never in the repo.
5. **Look at every image before it leaves the machine** - you, in every kind
   of run, a `queue` or `drive` worker included. A pushed image stays readable
   after a prune until GitHub garbage-collects it, so skip or crop any screen
   showing a key, a token (a URL bar, a magic-link toast), an email or other
   personal data. Seeded data only, never a stack wired to a real service. A
   leaked image is a leaked secret: have the human delete the ref (Gotchas) and
   rotate the secret.
6. **Host them:**
   `sh "${STEER_PLUGIN_ROOT}/scripts/pr-assets.sh" <repo-url> <branch> <scratchpad>/<slug>-shots/*.png`.
   `<repo-url>` is the repo `origin` points at, from `gh repo view --json url
   -q .url`; with no `gh`, it is the PR URL cut to
   `https://<host>/<owner>/<repo>`. The helper pushes the images to
   `refs/steer-assets/<branch>`, which is not a branch and which a default
   clone never fetches, then prints one URL per file. Link only these URLs: a
   repo-relative path or a `raw.githubusercontent.com` link shows a broken
   image to reviewers of a private repo. A non-zero exit (a push ruleset, no
   push rights, no git identity) means no images. Never commit them instead.
7. **Tear down every stack this started**, on every exit, the stop paths
   included: the dev server, then `mise -C <worktree> run docker:clean` and
   `git worktree remove --force <worktree>`, since the copied boot files are
   untracked; check the directory is gone, else delete it. Close the browser,
   or under Orca only the tab you opened.

## Record

The PR body's *Visual changes* section ends in exactly one of these:

- **The table** - one `| Flow | Viewport | Before | After |` row per capture,
  *Flow* naming the screen, each image an inline Markdown image of its printed
  URL.
- **The N/A box ticked** - the diff changes nothing a user sees. `finish` ticks
  it; nobody is asked.
- **One line in place of the table.** A capture that failed:
  ``Screenshots: not captured - `<command>`: <what it printed>``, the command
  being the one you ran that failed (`docker info`, the driver's version
  check, the dev task). Where `finish` rules the capture out, exactly
  `Screenshots: skipped - Trivial change`, `- hotfix` or `- handed over`,
  and for no other reason.

A later `finish` on the same PR captures again only when the commits since the
last capture change what a user sees, and then the after side only: the before
images and their URLs stay. One that finds a `Screenshots:` line where a
capture is now possible captures in full and replaces the line.

## Gotchas

- **The images outlive the branch.** The ref is kept as review evidence. Only the
  human can prune one, since the scaffold's settings deny you a remote delete:
  give them `! git push origin --delete refs/steer-assets/<branch>` to run here.
  It breaks that PR's images once GitHub garbage-collects the commit.
- **`<repo-url>` names the repo the helper pushes to.** From a fork that is the
  fork, not the PR's base repo; a mismatch links a SHA the URL's repo lacks.
- **A before/after pair shows a look, not a working flow.** Never record an
  acceptance criterion as passed on a screenshot alone.
