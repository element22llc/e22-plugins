<!-- steer:inject-when=code-project|advisory -->
## Patterns we follow (baseline)

Org baseline stated as **principles**, so they hold on any stack; where an org
pack is delivered it names the concrete instance of each. A product's own
`CLAUDE.md` adds team-learned patterns on top. Full patterns + anti-patterns
prose: `/steer:reference conventions`.

- **Follow the patterns already in the touched app/package** - the local idiom
  wins over a better one introduced in passing; change house style deliberately,
  in its own change.
- **Typed by default** - static typing on wherever the language supports it, a
  new file included even beside untyped ones; model the type rather than
  reaching for an untyped escape hatch.
- **All data access goes through a parameterized query layer** - never raw or
  string-interpolated SQL. Schema lives in code and changes via committed,
  reviewed migrations; no ad-hoc schema edits.
- **Validate every external input through a schema at the boundary** - request
  inputs, API responses, config and data files, env vars - and derive types from
  it rather than hand-writing them. One validated config module, not scattered
  raw env reads.
- **Server-first** - secrets and DB access stay server-side; client code is
  explicit and lean; only genuinely public values reach the client.
- **Domain logic lives in shared, testable modules**, not in UI components or
  route handlers - keep handlers thin.
- **Slice work vertically** - thin end-to-end slices, not layer by layer; each
  merge leaves the product working.
- **Nothing silenced** - no empty `catch` / swallowed errors; an unexpected
  error reaches the error tracker with context. No escape hatch without a
  why-comment (`any` casts, `@ts-ignore`/`@ts-expect-error`, wholesale
  lint-rule disabling).
- **Lockfiles are maintained, not optional** - committed and updated in the
  same change that touches their config/deps; never deleted or ignored to
  dodge an error.
- **Every import resolves to a declared dependency**, added to the manifest and
  lockfile in the same change; a plausible-looking undeclared package name is a
  hallucinated dependency that breaks in a clean environment.
- **ASCII everywhere** - em/en dashes, curly quotes, ellipsis, arrows, bullets
  and middle dots, non-breaking spaces, section and math signs, box drawing,
  check marks and emoji appear in nothing you produce: not code, config,
  identifiers or strings bound for an API, and not comments, specs, docs, commit
  messages, PR text or chat. Write `-`, `'`, `"`, `...`, `*`, `->`, `>=`, `x`,
  `|--`, or a word (`yes`, `no`, `section 2`). Accented
  letters and other non-English text are unaffected; the apostrophe is `'` in
  every language, French included.
- **English is the repo language**, whatever language the user speaks: code,
  identifiers, file and directory names, comments, commits, branches, PR text,
  specs, ADRs and docs (README, `CLAUDE.md`, `ARCHITECTURE.md`). The **main
  product language** `CLAUDE.md` -> Product declares (default English) is the
  source of user-facing information - UI strings, the app guide's user-facing
  pages, release notes - and of `spec/glossary.md`, where each term names its
  English code identifier; other locales are translated from it. One language
  per artifact, headings included: a README's product paragraph is dev docs.
  Chat, and a report rendered for a reader, follow that reader.
