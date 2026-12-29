# Subagents reference

`steer` ships two subagents under `plugins/steer/agents/`. Each is a
**read-only worker**, not a new capability - it grants no authority the calling
skill didn't already have.

!!! note "Why a shipped subagent at all"
    The read-heavy review skills (`/steer:audit`, `/steer:audit spec`) sweep a whole
    repo across many independent slices. On a large repo that work both crowds
    the main context and benefits from running in parallel. A shipped subagent
    lets those skills **fan out explicitly** - one isolated worker per slice -
    while *enforcing* read-only behaviour during the fan-out, which loose
    "spawn a subagent" prose cannot guarantee.

## `steer-reviewer`

A read-only reviewer invoked **explicitly** by `/steer:audit` (one per audit
dimension), `/steer:audit spec` (one per feature diff), and `/steer:work --reviewed` (the
optional code-gate standards check) when inline review would crowd the main
context - for the two audit modes that means a size threshold, for
`--reviewed` a spec/standards-sensitive repo. It analyzes one bounded slice in its own context window
and returns a compact, `path:line`-evidenced findings summary; the calling skill
vets, ranks, and routes what it returns.

| Field | Value |
| :---- | :---- |
| **Tools** | `Read`, `Grep`, `Glob` - read-only by construction (no shell, no edits, no writes, no tracker) |
| **Model** | `inherit` (matches the lead's model for finding quality; can be switched to a cheaper tier as a cost lever) |
| **Invocation** | Explicit, by the calling skill - never auto-delegated |

### `steer-reviewer` design notes

- **Explicit invocation, not auto-delegation.** An earlier auto-delegating
  analyzer was trialed and removed because it never fired reliably in practice.
  `steer-reviewer` is named directly in the `audit` (code + spec modes) and
  `work` (`--reviewed`) skill bodies, so the fan-out is deterministic rather than
  dependent on description matching.
- **Read-only is enforced, not requested.** The `Read`/`Grep`/`Glob` allowlist
  omits `Bash`, so there is no shell mutation path. This is a genuine filter, unlike the
  turn-scoped `disallowed-tools` the calling skills declare; it holds the fan-out
  to the same read-only contract by a stronger mechanism. See
  the [Authorization model](../concepts/authorization-model.md).
- **Cost-gated.** In `/steer:audit`'s `code` and `spec` modes the fan-out is
  size-gated: below it, the skill reviews inline and the subagent is never
  spawned - the coordination and token overhead only pays off on large sweeps.
  `/steer:work --reviewed` gates on kind rather than size, spawning the reviewer
  for spec/standards-sensitive repos.
- **Plugin-scoped limits.** Plugin subagents ignore the `hooks`, `mcpServers`,
  and `permissionMode` frontmatter fields by design; `steer-reviewer` uses none
  of them.

## `steer-pr-reviewer`

A diff reviewer invoked **explicitly** by `/steer:work`: the per-PR reviewer in
`review`, each specialist lens (database, UI, security) in the code gate, and
every refute-pass verifier. It scores one diff against the
[`REVIEW-LOOP.md`](https://github.com/element22llc/e22-plugins/blob/main/plugins/steer/templates/reference/REVIEW-LOOP.md)
section 4 rubric and returns the card the caller asked for. As a verifier it
gets each finding as a bare claim, without the reviewer's reason it blocks, and
confirms one only with a concrete failing input or a path through the code;
anything less is `unsure`.

| Field | Value |
| :---- | :---- |
| **Tools** | `Read`, `Grep`, `Glob`, `Bash` - `Bash` for `git` and `gh` reads; read-only by its instructions, not by construction. A harness without `Grep` or `Glob` drops them silently, and the reviewer searches with `grep` and `git ls-files` |
| **Model** | `sonnet` - a bounded check on a mid tier; the plan gate and the code gate's general reviewer keep the session model |
| **Effort** | `medium`, whatever the session uses - on Sonnet 5.6, `high` found no more known defects (19 of 39 against 20) and cost 34% more |
| **Turn cap** | `maxTurns: 60`, under a prose budget of about 40 tool calls |
| **Invocation** | Explicit, by the calling skill - never auto-delegated |

### Why it differs

- **Diff-first.** It reads the diff and PR description, and leaves them only to
  answer a question the diff raises. A reviewer's cost is turns times context,
  so scope matters as much as tier.
- **Reads files, keeps commands plain.** `/steer:work review` writes each
  PR's view and diff to files and hands over their paths, the rubric's and
  that of the repo's own `REVIEW.md`, so the reviewer reads with `Read` instead of shelling out. Its commands run
  from the checkout with no `cd` prefix or variable preamble, which keeps them
  on the allowlist instead of each going to the auto-mode classifier.
- **Delta re-review.** Given its previous findings (a card or a posted review)
  and their head SHA, it reviews only the commits since - the full diff when the
  history was rewritten - and settles each earlier finding.
- **Checks the author's answers.** The PR author's replies since those
  findings, and the code-gate ledger in the PR body (each finding `finish`
  contested, recorded or saw refuted, with its evidence), are claims it checks
  against the code. A finding answered with evidence is raised again only with
  evidence the answer does not meet; one it accepts goes on the card as
  settled by the author, so you see it before approving.
- **Attributable cost.** Named, the reviewers show under steer in `/usage`
  instead of as `general-purpose` subagents inheriting the session model.
- **Not `steer-reviewer`.** That agent has no shell and audits on-disk code
  against the standards; this one needs git to read a diff.
