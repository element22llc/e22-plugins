#!/usr/bin/env sh
# architecture-map.sh - the deterministic half of "ARCHITECTURE.md is stale vs
# the code": where the root ARCHITECTURE.md and the committed tree disagree.
# /steer:audit code runs it on HEAD; finish-preflight.sh `map` runs it on HEAD
# and on the merge base, and keeps only what the branch introduced.
#
# USAGE
#   sh "${CLAUDE_PLUGIN_ROOT}/scripts/architecture-map.sh" [<commit> [<also>]]
#   <commit> defaults to HEAD. <also> is a second commit whose top-level
#   entries also make a cited path checkable, so a top-level directory removed
#   since <also> still reports as missing.
#
# OUTPUT (stdout) - one TAB-separated line per finding, sorted:
#   missing   <path>   a path the file cites that <commit> lacks
#   unmapped  <dir>    a top-level, apps/* or packages/* directory it never names
#   A cited path is an inline code span or a relative link target outside a
#   fenced block. It is checked only when its first segment is a top-level
#   entry, so module specifiers, build output and runtime paths (`nitro/vite`,
#   `.output/...`, `uploads/...`) are not findings; nor is one holding `...`,
#   one the work tree's .gitignore covers, or an extensionless import path
#   (`src/lib/db` for `src/lib/db.ts`). A URL route under a top-level directory
#   name (`/api/health` beside `api/`) still reads as a path.
#   A directory is named by its path followed by `/`, a backtick or `)` (an
#   `apps/*` / `packages/*` path by any punctuation), or by its last segment
#   on a tree-drawing line of a fenced block; a bare word does not name it. Dot-directories
#   are never required.
#   No ARCHITECTURE.md at <commit>: no output.
#
# EXIT CODES  0 ran;  2 usage error;  3 not inside a git work tree;  4 no such commit;
#             5 git or awk failed.
#
# CONSTRAINTS (per repo CLAUDE.md): POSIX sh, no jq. Reads git objects only.

set -u

die() { # <rc> <message>
	printf 'architecture-map: %s\n' "$2" >&2
	exit "$1"
}

[ $# -le 2 ] || die 2 "usage: architecture-map.sh [<commit> [<also>]]"
REV="${1:-HEAD}"
ALSO="${2:-}"
for r in "${REV}" ${ALSO:+"${ALSO}"}; do
	case "${r}" in -*) die 2 "not a commit: ${r}" ;; esac
done
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die 3 "not inside a git work tree"
for r in "${REV}" ${ALSO:+"${ALSO}"}; do
	git rev-parse -q --verify "${r}^{commit}" >/dev/null || die 4 "no such commit: ${r}"
done
git cat-file -e "${REV}:ARCHITECTURE.md" 2>/dev/null || exit 0
TOP="$(git rev-parse --show-toplevel)"
LS="git -c core.quotePath=false ls-tree --full-tree --name-only"
TREE="$(${LS} -r "${REV}")" || die 5 "git ls-tree failed on ${REV}"
TOPS=""
[ -z "${ALSO}" ] || TOPS="$(${LS} "${ALSO}")" || die 5 "git ls-tree failed on ${ALSO}"
DOC="$(git show "${REV}:ARCHITECTURE.md")" || die 5 "git show failed on ${REV}:ARCHITECTURE.md"

OUT="$({
	[ -z "${TOPS}" ] || printf '%s\n' "${TOPS}" | sed "s/^/$(printf '\035')/"
	printf '%s\n\036\n%s\n' "${TREE}" "${DOC}"
} | BOX="$(printf '\342\224')" LC_ALL=C awk '
	function cite(t,   s) {
		sub(/#.*/, "", t); sub(/[ \t].*/, "", t)
		if (t ~ /^[A-Za-z][A-Za-z0-9+.-]*:/ || index(t, "...")) return
		sub(/^\.\//, "", t); sub(/^\//, "", t); sub(/\/+$/, "", t)
		if (t == "" || t !~ /^[A-Za-z0-9._@+\/-]+$/ || t ~ /(^|\/)\.\.?(\/|$)/) return
		split(t, s, "/")
		if (!(s[1] in top) || (t in file) || (t in dir) || (t in stem)) return
		print "missing\t" t
	}
	function found(hay, d, pres, posts,   off, i, a, b, pre, post) {
		off = 0
		while ((i = index(substr(hay, off + 1), d)) > 0) {
			a = off + i; off = a; b = a - 1
			if (substr(hay, b, 1) == "/") b--
			pre = substr(hay, b, 1); post = substr(hay, a + length(d), 1)
			if (pre == "*" && b < a - 1) continue
			if (pre == "(") {
				if (substr(hay, b - 1, 1) == "]" && (post == "/" || post == ")")) return 1
			} else if (index(pres, pre) && index(posts, post)) return 1
		}
		return 0
	}
	function named(d,   n, s) {
		if (found(text, d, DELIM, index(d, "/") ? LOOSE : "/`")) return 1
		n = split(d, s, "/")
		return found(tree, s[n], " \t", "/\n ")
	}
	BEGIN {
		part = 1; DELIM = "\n \t`|[*\"'\''"; LOOSE = "/`*)]|,;: \t\n\"'\''"
		text = ""; tree = ""
	}
	$0 == "\036" { part = 2; next }
	/^\035/ { top[substr($0, 2)] = 1; next }
	part == 1 {
		file[$0] = 1
		if (match($0, /\.[^.\/]+$/)) stem[substr($0, 1, RSTART - 1)] = 1
		n = split($0, s, "/"); top[s[1]] = 1; p = s[1]
		for (i = 1; i < n; i++) { dir[p] = 1; p = p "/" s[i + 1] }
		if (n > 1 && s[1] !~ /^\./) want[s[1]] = 1
		if (n > 2 && (s[1] == "apps" || s[1] == "packages") && s[2] !~ /^\./) want[s[1] "/" s[2]] = 1
		next
	}
	{
		line = $0; gsub(/\.\//, "", line); text = text "\n" line
		if ($0 ~ /^[ \t]*(```|~~~)/) { fence = !fence; next }
		if (fence) {
			if (index($0, ENVIRON["BOX"]) || $0 ~ /[|`+\\]--/) tree = tree "\n" $0 "\n"
			next
		}
		n = split($0, seg, "`")
		for (i = 2; i < n; i += 2) cite(seg[i])
		rest = $0
		while (match(rest, /\]\([^)]*\)/)) {
			cite(substr(rest, RSTART + 2, RLENGTH - 3)); rest = substr(rest, RSTART + RLENGTH)
		}
	}
	END { for (d in want) if (!named(d)) print "unmapped\t" d }
')" || die 5 "awk failed"

printf '%s\n' "${OUT}" | LC_ALL=C sort -u | while IFS='	' read -r kind path; do
	[ -n "${kind}" ] || continue
	if [ "${kind}" = missing ] && { git -C "${TOP}" -c core.excludesFile= check-ignore -q --no-index -- "${path}" ||
		git -C "${TOP}" -c core.excludesFile= check-ignore -q --no-index -- "${path}/"; } 2>/dev/null; then
		continue
	fi
	printf '%s\t%s\n' "${kind}" "${path}"
done
