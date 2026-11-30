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
#   entry of <commit>, so module specifiers, build output and runtime paths
#   (`nitro/vite`, `.output/...`, `uploads/...`) are not findings. A directory
#   counts as named when it appears as a path - followed by `/`, a backtick or
#   `)` - not as a bare word. Dot-directories are never required. A cited
#   path the work tree's .gitignore covers (build output, `.env.local`) is
#   not missing.
#   No ARCHITECTURE.md at <commit>: no output.
#
# EXIT CODES  0 ran;  2 usage error;  3 not inside a git work tree;  4 no such commit.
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

{
	[ -z "${ALSO}" ] || git -c core.quotePath=false ls-tree --name-only "${ALSO}" | sed "s/^/$(printf '\035')/"
	git -c core.quotePath=false ls-tree -r --name-only "${REV}"
	printf '\036\n'
	git show "${REV}:ARCHITECTURE.md"
} | awk '
	function cite(t,   s) {
		sub(/#.*/, "", t); sub(/[ \t].*/, "", t)
		if (t ~ /^[A-Za-z][A-Za-z0-9+.-]*:/) return
		sub(/^\.\//, "", t); sub(/^\//, "", t); sub(/\/+$/, "", t)
		if (t == "" || t !~ /^[A-Za-z0-9._@+\/-]+$/ || t ~ /(^|\/)\.\.?(\/|$)/) return
		split(t, s, "/")
		if (!(s[1] in top) || (t in file) || (t in dir)) return
		print "missing\t" t
	}
	function named(d,   off, i, a, b, pre, post) {
		off = 0
		while ((i = index(substr(text, off + 1), d)) > 0) {
			a = off + i; off = a; b = a - 1
			if (substr(text, b, 1) == "/") b--
			pre = substr(text, b, 1); post = substr(text, a + length(d), 1)
			if (pre == "(") {
				if (substr(text, b - 1, 1) == "]" && (post == "/" || post == ")")) return 1
			} else if (index(DELIM, pre) && (post == "/" || post == "`")) return 1
		}
		return 0
	}
	BEGIN { part = 1; DELIM = "\n \t`|[\"'\''"; text = "" }
	$0 == "\036" { part = 2; next }
	/^\035/ { top[substr($0, 2)] = 1; next }
	part == 1 {
		file[$0] = 1
		n = split($0, s, "/"); top[s[1]] = 1; p = s[1]
		for (i = 1; i < n; i++) { dir[p] = 1; p = p "/" s[i + 1] }
		if (n > 1 && s[1] !~ /^\./) want[s[1]] = 1
		if (n > 2 && (s[1] == "apps" || s[1] == "packages") && s[2] !~ /^\./) want[s[1] "/" s[2]] = 1
		next
	}
	{
		line = $0; gsub(/\.\//, "", line); text = text "\n" line
		if ($0 ~ /^[ \t]*(```|~~~)/) { fence = !fence; next }
		if (fence) next
		n = split($0, seg, "`")
		for (i = 2; i < n; i += 2) cite(seg[i])
		rest = $0
		while (match(rest, /\]\([^)]*\)/)) {
			cite(substr(rest, RSTART + 2, RLENGTH - 3)); rest = substr(rest, RSTART + RLENGTH)
		}
	}
	END { for (d in want) if (!named(d)) print "unmapped\t" d }
' | LC_ALL=C sort -u | while IFS='	' read -r kind path; do
	if [ "${kind}" = missing ] && { git -C "${TOP}" check-ignore -q --no-index -- "${path}" ||
		git -C "${TOP}" check-ignore -q --no-index -- "${path}/"; }; then
		continue
	fi
	printf '%s\t%s\n' "${kind}" "${path}"
done
