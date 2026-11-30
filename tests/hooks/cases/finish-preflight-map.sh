#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# scripts/architecture-map.sh, and finish-preflight.sh `map` - where the root
# ARCHITECTURE.md and the committed tree disagree. A local bare repo stands in
# for GitHub.
AM="${PLUGIN}/scripts/architecture-map.sh"
FP="${PLUGIN}/scripts/finish-preflight.sh"
TPL="${PLUGIN}/templates/scaffold/ARCHITECTURE.md"
T="$(printf '\t')"
mkdir -p "${WORK}/bin"
printf '#!/usr/bin/env sh\nexit 1\n' >"${WORK}/bin/gh"
chmod +x "${WORK}/bin/gh"
PATH="${WORK}/bin:${PATH}"
export PATH
command -v git >/dev/null 2>&1 || finish

put() { # <repo> <path> <content> - write and commit
	mkdir -p "$(dirname -- "$1/$2")"
	printf '%s\n' "$3" >"$1/$2"
	git -C "$1" add "$2" && git -C "$1" commit -q -m "$2"
}
am() { out="$(cd "$1" && shift && sh "${AM}" "$@" 2>/dev/null)" && rc=0 || rc=$?; }
fp() { out="$(cd "${R}" && sh "${FP}" "$@" 2>/dev/null)" && rc=0 || rc=$?; }

R="$(git_repo amRepo main)"
git -C "${R}" add spec/tracker.md && git -C "${R}" commit -q -m spec
put "${R}" apps/web/src/a.ts x
put "${R}" packages/core/a.ts x
put "${R}" packages/core/src/tools/a.ts x
put "${R}" e2e/a.spec.ts x
put "${R}" tools/a.sh x
put "${R}" .github/workflows/ci.yml x
am "${R}"
assert_eq "architecture-map: no ARCHITECTURE.md -> silent" "${out}" ""

put "${R}" ARCHITECTURE.md '# Architecture

| Path | Responsibility |
| --- | --- |
| `apps/web` | the app |
| `packages/[core]` | placeholder |

Built with `nitro/vite` into `.output/server/index.mjs`; uploads land in
`uploads/files/`. See `apps/README.md`, [the design](./spec/design/) and
[the docs](https://example.com/apps/x). Playwright (e2e) runs the browser.
Shared helpers sit in `packages/core/src/tools/`. Tracker: `spec/tracker.md`.

```text
apps/gone/
```'
am "${R}"
assert_rc "architecture-map: a finding exits 0" "${rc}" 0
assert_eq "architecture-map: dead cited paths and unnamed dirs; specifiers, placeholders, URLs, fences, bare words skipped" \
	"${out}" "missing${T}apps/README.md
missing${T}spec/design
unmapped${T}e2e
unmapped${T}tools"

put "${R}" ARCHITECTURE.md '`apps/web` and `packages/core` with the end-to-end suite in [e2e](./e2e) and
`/tools/`, beside the `spec/` spine.'
am "${R}"
assert_eq "architecture-map: link targets and rooted paths name a directory" "${out}" ""
put "${R}" .gitignore 'dist/
.env.local'
put "${R}" ARCHITECTURE.md '`apps/web` builds into `apps/web/dist/` and reads `apps/web/.env.local`;
`packages/core`, [e2e](./e2e), `/tools/` and `spec/`.'
am "${R}"
assert_eq "architecture-map: a git-ignored cited path is not missing" "${out}" ""
put "${R}" packages/core/src/db.ts x
put "${R}" ARCHITECTURE.md 'Layout, with `apps/...` placeholders and the `packages/core/src/db` import:

```text
|-- apps/
|   `-- web/
|-- tools
`-- packages
```

**packages/core**, [e2e](./e2e), `spec/`.'
am "${R}"
assert_eq "architecture-map: fenced trees, bold paths, ... placeholders and extensionless imports" "${out}" ""
out="$(cd "${R}/apps/web" && sh "${AM}" 2>/dev/null)"
assert_eq "architecture-map: from a subdirectory, the same answer as from the root" "${out}" ""
put "${R}" ARCHITECTURE.md '`apps/web` and `packages/core`; tests sit in `apps/*/e2e/`.

```bash
cd tools && ./run spec
```

```mermaid
  web --> tools
```'
am "${R}"
assert_eq "architecture-map: commands, diagrams and globs in fences name nothing" "${out}" "unmapped${T}e2e
unmapped${T}spec
unmapped${T}tools"
printf '`spec/` and `packages/core`:\n\n```\n%s apps/\n%s web/\n%s e2e\n%s tools/\n```\n' \
	"$(printf '\342\224\234\342\224\200\342\224\200')" "$(printf '\342\224\202   \342\224\224\342\224\200\342\224\200')" \
	"$(printf '\342\224\234\342\224\200\342\224\200')" "$(printf '\342\224\224\342\224\200\342\224\200')" >"${R}/ARCHITECTURE.md"
git -C "${R}" add ARCHITECTURE.md && git -C "${R}" commit -q -m unicode-tree
am "${R}"
assert_eq "architecture-map: a box-drawing tree names its entries" "${out}" ""
am "${R}" HEAD~7
assert_has "architecture-map: reads the commit it is given" "${out}" "missing${T}apps/README.md"
am "${R}" nope
assert_rc "architecture-map: unknown commit -> 4" "${rc}" 4
am "${R}" a b c
assert_rc "architecture-map: three arguments -> 2" "${rc}" 2
am "${WORK}"
assert_rc "architecture-map: outside a work tree -> 3" "${rc}" 3

S="$(git_repo amScaffold main)"
cp "${TPL}" "${S}/ARCHITECTURE.md"
for p in apps/web/a packages/core/a configs/a scripts/a policy/a spec/decisions/a spec/app/a \
	spec/design/architecture-diagram.md CLAUDE.md package.json mise.toml compose.yaml \
	apps/README.md packages/README.md; do
	put "${S}" "${p}" x
done
git -C "${S}" add ARCHITECTURE.md && git -C "${S}" commit -q -m arch
am "${S}"
assert_eq "architecture-map: the scaffold template on an app-profile tree reports only its placeholders" \
	"${out}" "unmapped${T}apps/web
unmapped${T}packages/core"

git init -q --bare "${WORK}/am-origin.git"
git -C "${WORK}/am-origin.git" symbolic-ref HEAD refs/heads/main
git -C "${R}" remote add origin "${WORK}/am-origin.git"
git -C "${R}" push -q origin main
git -C "${R}" switch -q -c issue/1-new main
put "${R}" migrations/0001_a.sql x
put "${R}" tools/b.sh x
fp map
assert_eq "finish-preflight-map: only what the branch introduced" "${out}" "map${T}unmapped${T}migrations"
put "${R}" ARCHITECTURE.md '`apps/web`, `packages/core`, `spec/`, [e2e](./e2e), `/tools/` and `migrations/`.'
fp map
assert_eq "finish-preflight-map: fixed on the branch -> clean" "${out}" "map${T}clean${T}"
git -C "${R}" rm -q -r tools && git -C "${R}" commit -q -m rm
fp map
assert_eq "finish-preflight-map: a cited path the branch removed" "${out}" "map${T}missing${T}tools"
out="$(cd "${R}/apps/web" && sh "${FP}" map 2>/dev/null)"
assert_eq "finish-preflight-map: from a subdirectory, the same finding" "${out}" "map${T}missing${T}tools"
fp
assert_has "finish-preflight-map: no check named runs map too" "${out}" "^map${T}missing${T}tools"
printf 'diff --git a/x b/x\n' >"${WORK}/pr.diff"
fp --diff "${WORK}/pr.diff" map
assert_eq "finish-preflight-map: --diff (another author's PR) -> silent" "${out}" ""
fp --remote nope map
assert_eq "finish-preflight-map: no remote -> unchecked" "${out}" "map${T}unchecked${T}no remote named nope"

git -C "${R}" switch -q -c issue/2-none main
git -C "${R}" rm -q ARCHITECTURE.md && git -C "${R}" commit -q -m rm
fp map
assert_eq "finish-preflight-map: no ARCHITECTURE.md on HEAD -> silent" "${out}" ""

finish
