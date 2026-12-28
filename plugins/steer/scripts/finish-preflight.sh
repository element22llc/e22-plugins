#!/usr/bin/env sh
# finish-preflight.sh - the deterministic checks /steer:work finish runs on the
# committed HEAD before the push, so a defect a script can see never costs a
# review round (issue #1025). /steer:spec adr runs `numbers` alone; that check
# reads uncommitted files too. /steer:work review runs `pins`, `drift` and
# `numbers` on another author's PR diff (issues #1028, #1098).
#
# USAGE
#   sh "${CLAUDE_PLUGIN_ROOT}/scripts/finish-preflight.sh" [--remote <name>] [--base <branch>] [--body <file>] [--diff <file>] [<check>...]
#   No <check> runs them all. --base names the base the PR targets (a stack
#   parent, batch/<slug>, prod); without it an open PR's base is read, else
#   the default branch. --body is the PR body finish is about to push.
#   --diff is a PR's full unified diff (`gh pr diff`), for /steer:work review:
#   `drift` and `numbers` read the changed paths from it instead of this
#   branch, and `pins` reads it.
#
# CHECKS
#   drift  Runs only with --body. Derives, from the paths this branch changes
#         since its merge base with the freshly fetched --base (else the
#         default branch; never an open PR's base), which drift boxes of the
#         shipped PR template they imply, and compares them with the boxes
#         ticked in the body. Only the boxes a path can imply: Contract drift
#         (a modified or deleted spec/features/*/contract.md, openspec/specs/),
#         Operational (.github/workflows/, .github/actions/,
#         .github/dependabot.yml, infra/, scripts/ci-*.sh, policy/delivery.yml,
#         a Dockerfile, *.tf, terragrunt.hcl), Local setup / deployment changed
#         (mise.toml, a compose file, .env.example), App docs invalidated
#         (spec/app/, openspec/steer/app/), Architecture/stack drift
#         (ARCHITECTURE.md). It reports; it never edits the body. With --diff
#         it also reports each ticked box no path can imply (Intent drift,
#         Undocumented behavior change, Security-sensitive,
#         Compliance-impacting, or a box the repo added or reworded in the
#         section holding them, N/A and None aside) as `manual`, so `clean`
#         there means every ticked drift box is one the paths prove. A box
#         named twice is ticked when either copy is.
#   pins  Runs only with --diff. `only` when every changed file is a lockfile
#         or changes nothing but version pins: each removed line pairs with an
#         added one that differs only in a ref - a full SHA or dotted version
#         after `@` or `ref=`, a digest after `sha256:`, a `# v1.2.3` note
#         after a SHA, an image tag `name:1.2` on a `FROM` or `image` line, or
#         a version after `~>`. A new,
#         deleted, renamed, binary or mode-changed file, a submodule, or an
#         unpaired line is `no`; a new lockfile passes, a deleted or renamed
#         one does not.
#   base  Predicts, with `git merge-tree`, the merges that bring the freshly
#         fetched base into HEAD, and prints them as `merge` lines. A stack
#         parent whose PR merged is replaced by the base it merged into; after
#         a squash-merge the parent's last head (refs/pull/<n>/head) and the
#         base just before the squash are merged and the squash is recorded
#         with `merge-ours`, so the parent's hunks never conflict with
#         themselves; a branch already holding the squash skips those steps,
#         and a rebase-merged parent is `unchecked`. A merged batch/<slug>
#         base holds no commits of the sibling, so only the new base is
#         merged. A closed parent is
#         reported. A parent GitHub hid by retargeting the PR to the default
#         branch is found in the PR's automatic base-change history. Long-lived
#         bases (prod, production, staging, develop, release/*, releases/*) are
#         never stack parents. An open PR that is a layer of a GitHub native
#         stack and is behind its base takes no merge: `native-stack` and no
#         merge lines, unless its parent merged and the stack holds only that
#         parent and this PR - then `unstack` comes first. When the PR or its
#         stack cannot be read, the prediction still runs but no merge line
#         is printed.
#   numbers  The ADRs (spec/decisions/, openspec/steer/decisions/ - one
#         sequence) and numbered migrations (a file `<digits>_` or
#         `<digits>-` directly in a `migrations` or `drizzle` directory) this
#         branch adds since its merge base with the default branch - committed
#         or not, so /steer:spec adr can check a file it just wrote; with
#         --diff, the ones the diff adds, and nothing of this checkout - against
#         the same number in the same sequence on the fetched default branch
#         and in the files of open PRs. Always the default branch, whatever
#         --base says. Silent when the branch adds none (an unreadable base
#         is still `unchecked`). A file the branch itself also adds, or one
#         it deleted or renamed, is not a collision, and a number a rename
#         keeps from the default branch is never one with an open PR.
#         Not covered: Alembic hash revisions, Flyway `V1__`, Prisma's
#         timestamped directories, Django `_squashed_` migrations, a file at
#         the very path this branch adds, and paths holding a TAB, `"` or `\`.
#   map   Runs architecture-map.sh on HEAD and on its merge base with the
#         fetched --base (else the default branch), and prints only the
#         findings this branch introduced: a path the root ARCHITECTURE.md
#         cites that HEAD lacks, a directory it never names. Silent when HEAD
#         has no ARCHITECTURE.md, or with --diff (another author's PR). The
#         whole-repo sweep is /steer:audit code's.
#   visual  Never with --diff. Without --body it only says that rendered
#         files changed (`due`), so a run that skipped the body still hears
#         it. With --body it compares the files a
#         browser renders that this branch changes since its merge base with
#         the fetched --base (else the default branch) - markup, components
#         and styles by extension, outside spec/, openspec/, docs/, test and
#         fixture directories, and not a *.test.*, *.spec.* or *.stories.*
#         file - with what the body's `## Visual changes` section holds: an
#         image, the N/A box ticked, or an accepted `Screenshots:` line (a
#         failure quoting its command, ``not captured - `<command>`: <output>``,
#         or `skipped - Trivial change | hotfix | handed over`). A free-form
#         reason is not accepted. Paths cannot prove a change invisible, nor
#         an image-only or copy-only one visible: the caller judges those.
#   size  Never with --diff. The source lines this branch adds since its merge
#         base with the fetched --base (else the default branch), and the
#         files holding them, `large` from 1000 lines. Not counted: binary
#         files, lockfiles, build output, prose, the spec spine, tests (a
#         tests/, __tests__/, e2e/ or fixtures/ directory, a *.test.*,
#         *.spec.*, test_*.py, *_test.py, *_test.go or conftest.py file),
#         Drizzle's meta/ journal and snapshots, and any path .gitattributes
#         marks linguist-generated. Advice for the caller: a split, never a
#         refused push.
#
# WHETHER IT MODIFIES ANYTHING
#   Never HEAD, a branch, the index or the working tree. It fetches the base,
#   and a merged parent's last head, into remote-tracking refs, pins a
#   squash-merged parent's squash under refs/remotes/<remote>/pull/<n>/, writes
#   objects (unreferenced merge commits for a multi-step prediction). `numbers`
#   fetches the default branch the same way, and `map` the base `drift` reads.
#   Never prompts: git and gh credential prompts are off.
#
# OUTPUT (stdout) - one TAB-separated line per finding:  <check>\t<status>\t<detail>
#   drift  unticked  <box>\t<first path>\t<number of paths>   (the diff implies it)
#   drift  confirm   <box>                     (ticked, but no path implies it)
#   drift  manual    <box>                     (--diff only: ticked, no path can imply it)
#   drift  clean
#   drift  unchecked <reason>
#   pins  only
#   pins  no         <first path that is not>
#   pins  unchecked  <reason>                  (unreadable or empty diff, a quoted path)
#   base  parent-merged  <branch> #<pr>
#   base  parent-closed  <branch> #<pr>
#   base  against        <remote>/<branch>          (the base HEAD was checked against)
#   base  clean
#   base  conflict       <path>                    (one line per path, C-quoted)
#   base  native-stack   <stack>                   (a native layer behind its base: no merges)
#   base  unstack        <stack>                   (first step: `gh stack unstack <stack>`)
#   base  merge          <ref>                     (in order; none when up to date)
#   base  merge-ours     <ref>                     (record a squash this branch holds)
#   base  unchecked      <reason>
#   numbers  taken       <path>\t<remote>/<default> | #<pr>\t<other path>
#                        (the TABs are inside the detail; one line per pair)
#   numbers  clean
#   numbers  unchecked   <reason>
#   map   missing    <path>
#   map   unmapped   <dir>
#   map   clean
#   map   unchecked  <reason>
#   visual  missing  <first path>\t<number of paths>   (rendered files changed, the section holds nothing accepted)
#   visual  na       <first path>\t<number of paths>   (rendered files changed, N/A ticked)
#   visual  empty                              (no rendered file changed, the section holds nothing)
#   visual  due      <first path>\t<number of paths>   (rendered files changed, no --body to check)
#   visual  clean
#   visual  unchecked  <reason>
#   size  small      <lines>\t<files>
#   size  large      <lines>\t<files>             (1000 added source lines or more)
#   size  unchecked  <reason>
#   Anything it cannot determine (no remote, offline, no gh, git < 2.38) is
#   `unchecked`, never a conflict. A finding is never a nonzero exit.
#
# EXIT CODES  0 ran;  2 usage error;  3 not inside a git work tree.
#
# CONSTRAINTS (per repo CLAUDE.md): POSIX sh, no jq.
# NOTE: plugin-internal, NOT shipped into consumer repos - no byte-identical copy.

set -u
GIT_TERMINAL_PROMPT=0
GH_PROMPT_DISABLED=1
# macOS awk aborts on a byte that is not valid in a UTF-8 locale.
LC_ALL=C
export GIT_TERMINAL_PROMPT GH_PROMPT_DISABLED LC_ALL

CHECKS="base numbers drift pins map visual size"
SIZE_LARGE=1000
# shellcheck source=../hooks/lib/classify.sh
. "$(dirname -- "$0")/../hooks/lib/classify.sh"

die() { # <rc> <message>
	printf 'finish-preflight: %s\n' "$2" >&2
	exit "$1"
}
emit() { printf '%s\t%s\t%s\n' "$1" "$2" "${3:-}"; }

REMOTE=origin
BASE=""
BODY=""
DIFF=""
while [ $# -gt 0 ]; do
	case "$1" in
	--body | --diff)
		[ $# -ge 2 ] || die 2 "$1 needs a value"
		case "$2" in -*) die 2 "not a file name: $2" ;; esac
		[ "$1" = --body ] && BODY="$2" || DIFF="$2"
		shift 2
		;;
	--remote | --base)
		[ $# -ge 2 ] || die 2 "$1 needs a value"
		case "$2" in -*) die 2 "not a name: $2" ;; esac
		[ "$1" = --remote ] && REMOTE="$2" || BASE="$2"
		shift 2
		;;
	-*) die 2 "unknown option: $1" ;;
	*) break ;;
	esac
done
# shellcheck disable=SC2086 # CHECKS is a word list, split on purpose
[ $# -gt 0 ] || set -- ${CHECKS}
for c in "$@"; do
	case " ${CHECKS} " in *" ${c} "*) ;; *) die 2 "unknown check: ${c} (known: ${CHECKS})" ;; esac
done
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die 3 "not inside a git work tree"

have_gh() { command -v gh >/dev/null 2>&1; }

fetch() { # <branch> - into <remote>/<branch>, the ref merge-tree reads
	git check-ref-format "refs/heads/$1" &&
		git fetch -q --no-tags "${REMOTE}" "+refs/heads/$1:refs/remotes/${REMOTE}/$1" 2>/dev/null
}

merge_tree() { # <ours> <theirs> - sets MT_RC, MT_OUT
	MT_OUT="$(git merge-tree --write-tree --name-only --no-messages "$1" "$2" 2>/dev/null)"
	MT_RC=$?
}

report() { # from MT_RC/MT_OUT; returns 0 when the result is known
	# rc 1 is also what an unresolvable ref returns, so only a tree OID line
	# followed by paths counts as a conflict.
	paths="$(printf '%s\n' "${MT_OUT}" | sed 1d | grep -v '^$')"
	if [ "${MT_RC}" -eq 0 ]; then
		emit base clean
	elif [ "${MT_RC}" -eq 1 ] && [ -n "${paths}" ] &&
		printf '%s\n' "${MT_OUT}" | sed -n 1p | grep -Eq '^[0-9a-f]{40}([0-9a-f]{24})?$'; then
		printf '%s\n' "${paths}" | while IFS= read -r p; do emit base conflict "${p}"; done
	else
		emit base unchecked "git merge-tree failed (rc ${MT_RC}; needs git 2.38+ and shared history)"
		return 1
	fi
}

D_IMPLIED="Contract drift
Operational
Local setup / deployment changed
App docs invalidated
Architecture/stack drift"
D_MANUAL="Intent drift
Undocumented behavior change
Security-sensitive
Compliance-impacting"

d_classify() { # stdin: `git diff --name-status` lines -> <box>\t<path>
	# An added contract is a new feature's spec, not drift from one.
	awk -F '\t' '{
		s = $1; p = $2; b = p; sub(/.*\//, "", b)
		if (s != "A" && (p ~ /^spec\/features\/[^\/]+\/contract\.md$/ || p ~ /^openspec\/specs\//))
			print "Contract drift\t" p
		if (p ~ /^\.github\/(workflows|actions)\// || p == ".github/dependabot.yml" || p ~ /^infra\// ||
			p ~ /^scripts\/ci-[^\/]*\.sh$/ || p == "policy/delivery.yml" || b == "Dockerfile" ||
			b ~ /^Dockerfile\./ || b ~ /\.Dockerfile$/ || b ~ /\.tf$/ || b == "terragrunt.hcl")
			print "Operational\t" p
		if (b == "mise.toml" || b == ".mise.toml" || b ~ /^(docker-)?compose(\.[^.]+)?\.ya?ml$/ || b == ".env.example")
			print "Local setup / deployment changed\t" p
		if (p ~ /^(spec|openspec\/steer)\/app\//)
			print "App docs invalidated\t" p
		if (b == "ARCHITECTURE.md")
			print "Architecture/stack drift\t" p
	}'
}

d_boxes() { # stdin: a PR body -> <x| >\t<label>\t<section> per checklist line, bold or not
	tr -d '\r' | awk '
		/^##?[ \t]/ { sec++ }
		match($0, /^[ \t>]*([-*+]|[0-9]+[.)])[ \t]+\[[ xX]\][ \t]+/) {
			l = substr($0, RSTART + RLENGTH); s = substr($0, 1, RLENGTH)
			s = (s ~ /\[ \]/) ? " " : "x"
			if (sub(/^\*\*/, "", l) && (e = index(l, "**"))) l = substr(l, 1, e - 1)
			else sub(/([ \t]+-+[ \t]|:).*/, "", l)
			gsub(/\t/, " ", l); sub(/[ :]+$/, "", l)
			print s "\t" l "\t" sec + 0
		}'
}

d_state() { # <label>, from d_box -> x when any copy is ticked, a space when none is, nothing when absent
	printf '%s\n' "${d_box}" | awk -F '\t' -v l="$1" '
		$2 == l { s = (s == "x" || $1 == "x") ? "x" : " " }
		END { if (s != "") print s }'
}

d_other() { # <known labels, one per line>, from d_box -> the other labels ticked in a section holding a known one
	printf '%s\n' "${d_box}" | D_KNOWN="$1" awk -F '\t' '
		BEGIN { n = split(ENVIRON["D_KNOWN"], k, "\n"); for (i = 1; i <= n; i++) known[k[i]] = 1 }
		$2 in known { drift[$3] = 1; next }
		$1 == "x" && tolower($2) !~ /^(n\/a|none)([^a-z]|$)/ { l[++m] = $2; at[m] = $3 }
		END { for (i = 1; i <= m; i++) if (at[i] in drift) print l[i] }'
}

target_mb() { # <check> - sets T_MB: HEAD's merge base with the fetched --base, else the default branch
	git remote get-url -- "${REMOTE}" >/dev/null 2>&1 || {
		emit "$1" unchecked "no remote named ${REMOTE}"
		return 1
	}
	t_target="${BASE:-$(git ls-remote --symref "${REMOTE}" HEAD 2>/dev/null |
		sed -n 's|^ref: refs/heads/\([^	]*\)	HEAD$|\1|p')}"
	[ -n "${t_target}" ] || {
		emit "$1" unchecked "${REMOTE} unreachable or has no default branch"
		return 1
	}
	t_ref="refs/remotes/${REMOTE}/${t_target}"
	{ fetch "${t_target}" && git rev-parse -q --verify "${t_ref}^{commit}" >/dev/null; } || {
		emit "$1" unchecked "fetch of ${REMOTE}/${t_target} failed"
		return 1
	}
	T_MB="$(git merge-base HEAD "${t_ref}" 2>/dev/null)" || {
		emit "$1" unchecked "no merge base with ${REMOTE}/${t_target}"
		return 1
	}
}

diff_scan() { # stdin: a unified diff -> `ns\t<A|M|D>\t<path>`, `pin\t<yes|no|gone>\t<path>`, `quoted\t<line>`
	awk -v Q="'" '
	BEGIN {
		h = "[0-9a-f]"; H40 = ""
		for (i = 0; i < 40; i++) H40 = H40 h
		H64 = H40
		for (i = 0; i < 24; i++) H64 = H64 h
		VER = "v?[0-9]+[.][0-9]+([.][0-9]+)?"
	}
	# Masks the value after delimiter d, kept, only in a ref context: a bare
	# number or hex string (a threshold, a key) is never a pin. A value running
	# on into more digits or letters is a longer token (an IP), so it stays.
	function mref(s, d, v,   out, t, r, n) {
		out = ""
		while (match(s, d "(" v ")")) {
			t = substr(s, RSTART, RLENGTH); r = substr(s, RSTART + RLENGTH); n = RSTART
			if (r ~ /^([.]?[0-9]|[A-Za-z_])/) out = out substr(s, 1, n - 1) t
			else { match(t, "^" d); out = out substr(s, 1, n - 1) substr(t, 1, RLENGTH) "\001" }
			s = r
		}
		return out s
	}
	function mask(s) {
		s = mref(s, "(@|ref=)", H64 "|" H40 "|" VER)
		s = mref(s, "sha256:", H64)
		s = mref(s, "\001[ ]*#[ ]*", VER)
		if (s ~ /(^|[^A-Za-z0-9_])(FROM[ \t]|image[ \t]*[:=])/) s = mref(s, "[A-Za-z0-9_.-]:", VER)
		return mref(s, "~>[ ]*", VER)
	}
	function flush(   i) {
		if (nm != np) ok = 0
		for (i = 1; i <= nm && ok; i++) if (mask(m[i]) != mask(p[i])) ok = 0
		nm = np = 0
	}
	function endfile() {
		if (path == "") return
		flush()
		if (rf != "") print "ns\tD\t" rf "\nns\tA\t" path
		else print "ns\t" st "\t" path
		print "pin\t" (ok ? "yes" : st == "D" ? "gone" : "no") "\t" path
		if (rf != "") print "pin\tgone\t" rf
		path = ""
	}
	/^diff --git / {
		endfile()
		st = "M"; ok = 1; rf = ""; inh = 0; nm = np = 0
		if ($0 ~ /^diff --git "/ || index($0, " \"b/")) { print "quoted\t" $0; next }
		path = $0; sub(/.* b\//, "", path)
		next
	}
	!inh && /^new file mode/ { st = "A"; ok = 0; next }
	!inh && /^deleted file mode/ { st = "D"; ok = 0; next }
	!inh && /^rename from / { rf = substr($0, 13); ok = 0; next }
	!inh && /^rename to / { path = substr($0, 11); next }
	!inh && /^copy to / { path = substr($0, 9); st = "A"; ok = 0; next }
	!inh && /^(old mode|new mode|Binary files|GIT binary patch)/ { ok = 0; next }
	# Git ends this line with a TAB when the path holds a space.
	!inh && /^\+\+\+ b\// { path = substr($0, 7); sub(/\t$/, "", path); next }
	/^@@/ { inh = 1; flush(); next }
	inh && /^-/ { if (np) flush(); m[++nm] = substr($0, 2); next }
	inh && /^\+/ { p[++np] = substr($0, 2); next }
	inh && /^ / { flush(); next }
	END { endfile() }'
}

SCANNED=""
scan() { # sets SCAN from --diff once; returns 1 with the reason in SCAN_ERR
	if [ -z "${SCANNED}" ]; then
		SCANNED=1
		if [ ! -f "${DIFF}" ] || [ ! -r "${DIFF}" ]; then
			SCAN_ERR="diff not readable: ${DIFF}"
		else
			if ! SCAN="$(diff_scan <"${DIFF}")"; then
				SCAN_ERR="the diff scan failed part way"
			elif printf '%s\n' "${SCAN}" | grep -q '^quoted	'; then
				SCAN_ERR="a quoted path in the diff"
			elif ! printf '%s\n' "${SCAN}" | grep -q '^pin	'; then
				SCAN_ERR="no file in the diff"
			else
				SCAN_ERR=""
			fi
		fi
	fi
	[ -z "${SCAN_ERR}" ]
}

check_pins() {
	[ -n "${DIFF}" ] || return 0
	scan || {
		emit pins unchecked "${SCAN_ERR}"
		return
	}
	p_no="$(printf '%s\n' "${SCAN}" | sed -n -e 's/^pin	\(no	\)/\1/p' -e 's/^pin	\(gone	\)/\1/p' | while IFS='	' read -r p_s p; do
		[ "${p_s}" = no ] && [ "$(steer_classify_path "${p}")" = lockfile ] || printf '%s\n' "${p}"
	done | sed -n 1p)"
	if [ -z "${p_no}" ]; then
		emit pins only
	else
		emit pins no "${p_no}"
	fi
}

check_drift() {
	[ -n "${BODY}" ] || return 0
	[ -f "${BODY}" ] && [ -r "${BODY}" ] || {
		emit drift unchecked "PR body not readable: ${BODY}"
		return
	}
	d_box="$(d_boxes <"${BODY}")"
	if [ -n "${DIFF}" ]; then
		scan || {
			emit drift unchecked "${SCAN_ERR}"
			return
		}
		d_hits="$(printf '%s\n' "${SCAN}" | sed -n 's/^ns	//p' | d_classify)"
	else
		target_mb drift || return 0
		d_hits="$(git -c core.quotePath=false diff --name-status --no-renames "${T_MB}" HEAD | d_classify)"
	fi
	d_out=""
	d_known=""
	while IFS= read -r d_label; do
		d_state="$(d_state "${d_label}")"
		[ -z "${d_state}" ] || d_known=1
		d_paths="$(printf '%s\n' "${d_hits}" | awk -F '\t' -v l="${d_label}" '$1 == l { print $2 }')"
		if [ -n "${d_paths}" ] && [ -z "${d_state}" ]; then
			d_out="${d_out}$(emit drift unchecked "${d_label}: no such box in the PR body")
"
		elif [ -n "${d_paths}" ] && [ "${d_state}" != x ]; then
			d_out="${d_out}$(emit drift unticked "${d_label}	$(printf '%s\n' "${d_paths}" | sed -n 1p)	$(printf '%s\n' "${d_paths}" | wc -l | tr -d ' ')")
"
		elif [ -z "${d_paths}" ] && [ "${d_state}" = x ]; then
			d_out="${d_out}$(emit drift confirm "${d_label}")
"
		fi
	done <<EOF
${D_IMPLIED}
EOF
	if [ -n "${DIFF}" ]; then
		while IFS= read -r d_label; do
			d_state="$(d_state "${d_label}")"
			[ -z "${d_state}" ] || d_known=1
			[ "${d_state}" != x ] || d_out="${d_out}$(emit drift manual "${d_label}")
"
		done <<EOF
${D_MANUAL}
EOF
		d_more="$(d_other "${D_IMPLIED}
${D_MANUAL}")"
		[ -z "${d_more}" ] || d_out="${d_out}$(printf '%s\n' "${d_more}" | while IFS= read -r l; do emit drift manual "${l}"; done)
"
	fi
	if [ -z "${d_known}" ]; then
		emit drift unchecked "no drift checklist in the PR body"
	elif [ -z "${d_out}" ]; then
		emit drift clean
	else
		printf '%s' "${d_out}"
	fi
}

check_base() {
	git remote get-url -- "${REMOTE}" >/dev/null 2>&1 || {
		emit base unchecked "no remote named ${REMOTE}"
		return
	}
	default="$(git ls-remote --symref "${REMOTE}" HEAD 2>/dev/null |
		sed -n 's|^ref: refs/heads/\([^	]*\)	HEAD$|\1|p')"
	if [ -z "${default}" ]; then
		default="$(git symbolic-ref -q --short "refs/remotes/${REMOTE}/HEAD")"
		default="${default#"${REMOTE}"/}"
	fi
	[ -n "${default}" ] || {
		emit base unchecked "${REMOTE} unreachable or has no default branch"
		return
	}
	git rev-parse -q --verify "HEAD^{commit}" >/dev/null || {
		emit base unchecked "no commit on HEAD"
		return
	}

	target="${BASE}"
	hidden=""
	pr=""
	prq=""
	branch="$(git symbolic-ref -q --short HEAD)"
	if [ -n "${branch}" ] && [ "${branch}" != "${default}" ]; then
		if have_gh &&
			pr="$(gh pr list --head "${branch}" --state open --json number,baseRefName \
				--jq '.[] | "\(.number) \(.baseRefName)"' 2>/dev/null)"; then
			pr="$(printf '%s\n' "${pr}" | sed -n 1p)"
			[ -n "${BASE}" ] || target="${pr#* }"
			pr="${pr%% *}"
			if [ -z "${BASE}" ] && [ -n "${pr}" ] && [ "${target}" = "${default}" ]; then
				# Only GitHub's own retarget hides a parent; a person's base change
				# (BaseRefChangedEvent) is a deliberate un-stack.
				if hidden="$(gh api graphql -F owner='{owner}' -F name='{repo}' -F n="${pr}" -f query='
query($owner: String!, $name: String!, $n: Int!) {
  repository(owner: $owner, name: $name) { pullRequest(number: $n) {
    timelineItems(itemTypes: [AUTOMATIC_BASE_CHANGE_SUCCEEDED_EVENT], last: 1) {
      nodes { ... on AutomaticBaseChangeSucceededEvent { oldBase newBase } } } } } }' \
					--jq '.data.repository.pullRequest.timelineItems.nodes[] | "\(.oldBase) \(.newBase)"' 2>/dev/null)"; then
					hidden="$(printf '%s\n' "${hidden}" | sed -n 1p)"
					if [ "${hidden#* }" = "${target}" ]; then hidden="${hidden%% *}"; else hidden=""; fi
				else
					hidden=""
					emit base unchecked "base history of PR #${pr}: gh unavailable, a merged stack parent would be missed"
				fi
			fi
		elif [ -n "${BASE}" ]; then
			pr=""
			prq=failed
		else
			pr=""
			prq=failed
			emit base unchecked "PR base of ${branch}: gh unavailable, a stack parent would be missed"
		fi
	fi
	[ -n "${target}" ] || target="${default}"

	parent="${hidden:-${target}}"
	pline=""
	src=""
	squash=""
	case "${parent}" in
	"${default}" | prod | production | staging | develop | release/* | releases/*) ;;
	*)
		if have_gh &&
			prs="$(gh pr list --head "${parent}" --state all --json state,number,baseRefName,mergeCommit \
				--jq 'sort_by(.number) | reverse | .[] | "\(.state) \(.number) \(.baseRefName) \(.mergeCommit.oid // "-")"' 2>/dev/null)"; then
			newest="$(printf '%s\n' "${prs}" | sed -n 1p)"
			num="$(printf '%s' "${newest}" | cut -d' ' -f2)"
			into="$(printf '%s' "${newest}" | cut -d' ' -f3)"
			squash="$(printf '%s' "${newest}" | cut -d' ' -f4)"
			if printf '%s\n' "${prs}" | grep -q '^OPEN '; then
				squash=""
			elif [ "${newest%% *}" = MERGED ] && [ -n "${hidden}" ] && [ "${into}" != "${target}" ]; then
				squash=""
				emit base unchecked "parent ${parent} merged into ${into}, not ${target}: left alone"
			elif [ "${newest%% *}" = MERGED ]; then
				case "${num}" in '' | *[!0-9]*)
					emit base unchecked "PR number of parent ${parent} unreadable"
					return
					;;
				esac
				pline="${parent} #${num}"
				case "${parent}" in
				batch/*) squash="" ;;
				*)
					git fetch -q --no-tags "${REMOTE}" \
						"+refs/pull/${num}/head:refs/remotes/${REMOTE}/pull/${num}/head" 2>/dev/null || {
						emit base parent-merged "${pline}"
						emit base against "${REMOTE}/${into:-${default}}"
						emit base unchecked "last head of merged parent ${parent} not fetched"
						return
					}
					src="${REMOTE}/pull/${num}/head"
					;;
				esac
				target="${into:-${default}}"
			else
				squash=""
				[ "${newest%% *}" = CLOSED ] && [ -z "${hidden}" ] && emit base parent-closed "${parent} #${num}"
			fi
		else
			emit base unchecked "PR state of parent ${parent}: gh unavailable"
		fi
		;;
	esac

	ref="refs/remotes/${REMOTE}/${target}"
	{ fetch "${target}" && git rev-parse -q --verify "${ref}^{commit}" >/dev/null; } || {
		[ -z "${pline}" ] || emit base parent-merged "${pline}"
		emit base against "${REMOTE}/${target}"
		emit base unchecked "fetch of ${REMOTE}/${target} failed"
		return
	}

	# The merges that bring the base in. After a squash-merged parent: its last
	# head, the base just before the squash, then the squash recorded with
	# `-s ours` - this branch already holds its content - so the parent's hunks
	# are never merged twice. Both are pinned under refs a fetch does not move
	# (a pruning fetch deletes them, and the merge then fails closed), or
	# `-s ours` could swallow a newer base commit.
	steps=""
	if [ -n "${src}" ] && ! git merge-base --is-ancestor "${src}" "${ref}" 2>/dev/null &&
		! git merge-base --is-ancestor "${squash}" HEAD 2>/dev/null; then
		why=""
		if ! pre="$(git rev-parse -q --verify "${squash}^1" 2>/dev/null)" ||
			! git merge-base --is-ancestor "${squash}" "${ref}" 2>/dev/null; then
			why="merge commit of ${pline} not found on ${REMOTE}/${target}"
		elif git log --format='%ae %at %s' "$(git merge-base "${pre}" "${src}")..${src}" 2>/dev/null |
			grep -Fxq -- "$(git log -1 --format='%ae %at %s' "${pre}")"; then
			# A rebase-merge replays the parent's commits with their author,
			# date and subject; a squash's predecessor is somebody else's work.
			why="${pline} was rebase-merged: bring the base in by hand"
		elif ! printf 'update %s %s\nupdate %s %s\n' \
			"refs/remotes/${REMOTE}/pull/${num}/pre-squash" "${pre}" \
			"refs/remotes/${REMOTE}/pull/${num}/squash" "${squash}" |
			git update-ref --stdin 2>/dev/null; then
			why="could not pin the squash of ${pline}"
		fi
		[ -z "${why}" ] || {
			emit base parent-merged "${pline}"
			emit base against "${REMOTE}/${target}"
			emit base unchecked "${why}"
			return
		}
		steps="merge ${src}
merge ${REMOTE}/pull/${num}/pre-squash
merge-ours ${REMOTE}/pull/${num}/squash
"
	fi
	steps="${steps}merge ${REMOTE}/${target}"
	if [ -n "${pline}" ] && { [ -z "${hidden}" ] || ! git merge-base --is-ancestor "${squash:-${src}}" HEAD 2>/dev/null; }; then
		emit base parent-merged "${pline}"
	fi
	emit base against "${REMOTE}/${target}"

	behind=""
	while read -r _ rev; do
		git merge-base --is-ancestor "${rev}" HEAD 2>/dev/null || behind=1
	done <<EOF
${steps}
EOF
	# A merge commit blocks a native stack from merging, so a layer behind its
	# base leaves the stack first - only when its merged parent is all the rest
	# of it - or takes no merge at all.
	done=""
	withhold=""
	if [ -n "${behind}" ] && [ -n "${pr}" ]; then
		if sline="$(gh api "repos/{owner}/{repo}/stacks?pull_request=${pr}" \
			--jq '.[] | "\(.number) \([.pull_requests[].number | tostring] | join(" "))"' 2>/dev/null)"; then
			sline="$(printf '%s\n' "${sline}" | sed -n 1p)"
			if [ -z "${sline}" ]; then
				:
			elif [ -n "${pline}" ] &&
				[ "$(printf '%s\n' "${sline#* }" | tr ' ' '\n' | sort -n | tr '\n' ' ')" = \
					"$(printf '%s\n' "${num}" "${pr}" | sort -n | tr '\n' ' ')" ]; then
				done="unstack ${sline%% *}
"
			else
				emit base native-stack "${sline%% *}"
				return
			fi
		else
			withhold="native stack of PR #${pr}: lookup failed, merges withheld"
		fi
	elif [ -n "${behind}" ] && [ -n "${prq}" ]; then
		withhold="PR of ${branch}: gh unavailable, merges withheld"
	fi
	[ -z "${withhold}" ] || emit base unchecked "${withhold}"

	tip="$(git rev-parse HEAD)"
	while read -r kind rev; do
		git merge-base --is-ancestor "${rev}" "${tip}" 2>/dev/null && continue
		if [ "${kind}" = merge-ours ]; then
			tree="$(git rev-parse "${tip}^{tree}")"
		else
			merge_tree "${tip}" "${rev}"
			if [ "${MT_RC}" -ne 0 ]; then
				report || return
				[ -n "${withhold}" ] ||
					printf '%s%s %s\n' "${done}" "${kind}" "${rev}" | while read -r k r; do emit base "${k}" "${r}"; done
				return
			fi
			tree="$(printf '%s\n' "${MT_OUT}" | sed -n 1p)"
		fi
		tip="$(GIT_AUTHOR_NAME=preflight GIT_AUTHOR_EMAIL=preflight@localhost \
			GIT_COMMITTER_NAME=preflight GIT_COMMITTER_EMAIL=preflight@localhost \
			git commit-tree "${tree}" -p "${tip}" -p "${rev}" -m preflight 2>/dev/null)" || {
			emit base unchecked "could not stage the merge of ${rev}"
			return
		}
		done="${done}${kind} ${rev}
"
	done <<EOF
${steps}
EOF
	emit base clean
	[ -n "${withhold}" ] || printf '%s' "${done}" | while read -r k r; do emit base "${k}" "${r}"; done
}

default_branch() {
	n_def="$(git ls-remote --symref "${REMOTE}" HEAD 2>/dev/null |
		sed -n 's|^ref: refs/heads/\([^	]*\)	HEAD$|\1|p')"
	if [ -z "${n_def}" ]; then
		n_def="$(git symbolic-ref -q --short "refs/remotes/${REMOTE}/HEAD")"
		n_def="${n_def#"${REMOTE}"/}"
	fi
	printf '%s' "${n_def}"
}

numbered() { # <tag>; stdin: TAB lines ending in a path -> <tag> <sequence> <number> <line>
	# ADRs are one sequence across both spine layouts; a migration's sequence
	# is its directory (each Django app numbers from 0001).
	awk -F '\t' -v t="$1" '{
		p = $NF; d = p
		if (sub(/\/[^\/]*$/, "", d) == 0) next
		b = substr(p, length(d) + 2); s = d; sub(/.*\//, "", s)
		if (d == "spec/decisions" || d == "openspec/steer/decisions") k = "adr"
		else if (s == "migrations" || s == "drizzle") k = d
		else next
		if (!match(b, /^[0-9]+[-_]/) || b ~ /_squashed_/) next
		n = substr(b, 1, RLENGTH - 1); sub(/^0+/, "", n); if (n == "") n = "0"
		printf "%s\t%s\t%s\t%s\n", t, k, n, $0
	}'
}

n_git() { git -C "${n_top}" -c core.quotePath=false "$@"; }

n_added() { # <commit> - numbered files added since it, committed or not
	{
		n_git diff --name-only --no-renames --diff-filter=A "$1"
		n_git ls-files --others --exclude-standard
	} | numbered O
}

check_numbers() {
	n_top="$(git rev-parse --show-toplevel)"
	if [ -n "${DIFF}" ]; then
		scan || {
			emit numbers unchecked "${SCAN_ERR}"
			return
		}
		n_ours="$(printf '%s\n' "${SCAN}" | sed -n 's/^ns	A	//p' | numbered O)"
		[ -n "${n_ours}" ] || return 0
	else
		[ -n "$({ n_git ls-files && n_git ls-files --others --exclude-standard; } | numbered L)" ] || return 0
	fi
	git remote get-url -- "${REMOTE}" >/dev/null 2>&1 || {
		emit numbers unchecked "no remote named ${REMOTE}"
		return
	}
	n_def="$(default_branch)"
	[ -n "${n_def}" ] || {
		emit numbers unchecked "${REMOTE} unreachable or has no default branch"
		return
	}
	n_ref="refs/remotes/${REMOTE}/${n_def}"
	# A stale local copy of the base only widens what counts as added, so
	# nothing added against it means nothing to fetch for - offline included.
	if [ -z "${DIFF}" ] && n_mb="$(git merge-base HEAD "${n_ref}" 2>/dev/null)"; then
		[ -n "$(n_added "${n_mb}")" ] || return 0
	fi
	{ fetch "${n_def}" && git rev-parse -q --verify "${n_ref}^{commit}" >/dev/null; } || {
		emit numbers unchecked "fetch of ${REMOTE}/${n_def} failed"
		return
	}
	n_branch=""
	if [ -z "${DIFF}" ]; then
		n_mb="$(git merge-base HEAD "${n_ref}" 2>/dev/null)" || {
			emit numbers unchecked "no merge base with ${REMOTE}/${n_def}"
			return
		}
		n_ours="$(n_added "${n_mb}")"
		[ -n "${n_ours}" ] || return 0
		# With --diff the checked-out branch is the reviewer's, never the PR's:
		# the PR's own files are skipped by path below.
		n_branch="$(git symbolic-ref -q --short HEAD)"
	fi

	n_prs=""
	if have_gh && n_out="$(gh pr list --state open --limit 200 \
		--json number,headRefName,isCrossRepository,changedFiles,files \
		--jq '"count\t\(length)", (.[] | . as $p | (if .changedFiles > (.files | length) then "partial\t\(.number)\t\(.headRefName)\t\(.isCrossRepository)" else empty end), ((.files // [])[] | "file\t\($p.number)\t\($p.headRefName)\t\($p.isCrossRepository)\t\(.path)"))' 2>/dev/null)"; then
		# This branch's own PR holds the very files being checked; a fork's PR
		# under the same branch name does not.
		n_out="$(printf '%s\n' "${n_out}" | awk -F '\t' -v b="${n_branch}" '!($3 == b && $4 == "false")')"
		[ "$(printf '%s\n' "${n_out}" | sed -n 's/^count	//p')" != 200 ] ||
			emit numbers unchecked "open PRs: only the first 200 read"
		printf '%s\n' "${n_out}" | sed -n 's/^partial	\([^	]*\).*/\1/p' | while read -r n_pr; do
			emit numbers unchecked "#${n_pr}: more than 100 files, the rest not read"
		done
		n_prs="$(printf '%s\n' "${n_out}" | sed -n 's/^file	//p' | cut -f1,4- | numbered P)"
	else
		emit numbers unchecked "open PRs: gh unavailable"
	fi

	n_hits="$({
		printf '%s\n' "${n_ours}"
		n_git ls-tree -r --name-only "${n_ref}" | numbered M
		[ -z "${n_prs}" ] || printf '%s\n' "${n_prs}"
	} | awk -F '\t' '
		$1 == "O" { o[++no] = $2 FS $3; op[no] = $NF; own[$NF] = 1 }
		$1 == "M" { m[++nm] = $2 FS $3; mp[nm] = $NF; onmain[$NF] = 1 }
		$1 == "P" { r[++nr] = $2 FS $3; rn[nr] = $4; rp[nr] = $NF }
		END {
			for (i = 1; i <= no; i++) {
				for (j = 1; j <= nm; j++)
					if (m[j] == o[i] && !(mp[j] in own)) printf "M\t%s\t%s\n", op[i], mp[j]
				for (j = 1; j <= nr; j++)
					if (r[j] == o[i] && !(rp[j] in own) && !(rp[j] in onmain)) printf "#%s\t%s\t%s\n", rn[j], op[i], rp[j]
			}
		}')"
	n_found=""
	n_kept=""
	while IFS='	' read -r n_where n_p n_q; do
		[ -n "${n_where}" ] || continue
		if [ "${n_where}" = M ]; then
			# Deleted or renamed by this branch itself: its number is free here.
			n_gone=""
			if [ -n "${DIFF}" ]; then
				printf '%s\n' "${SCAN}" | grep -qxF -- "ns	D	${n_q}" && n_gone=1
			else
				n_git cat-file -e "${n_mb}:${n_q}" 2>/dev/null && ! n_git cat-file -e "HEAD:${n_q}" 2>/dev/null &&
					[ ! -e "${n_top}/${n_q}" ] && n_gone=1
			fi
			if [ -n "${n_gone}" ]; then
				n_kept="${n_kept}${n_p}
"
				continue
			fi
			n_where="${REMOTE}/${n_def}"
		# A number the default branch already holds is the open PR's to give
		# up; the awk prints a path's M pairs before its PR pairs.
		elif printf '%s' "${n_kept}" | grep -qxF -- "${n_p}"; then
			continue
		fi
		emit numbers taken "${n_p}	${n_where}	${n_q}"
		n_found=1
	done <<EOF
${n_hits}
EOF
	[ -n "${n_found}" ] || emit numbers clean
}

check_map() {
	[ -z "${DIFF}" ] || return 0
	git cat-file -e HEAD:ARCHITECTURE.md 2>/dev/null || return 0
	m_sh="$(dirname -- "$0")/architecture-map.sh"
	[ -f "${m_sh}" ] || {
		emit map unchecked "helper missing: ${m_sh}"
		return
	}
	target_mb map || return 0
	m_now="$(sh "${m_sh}" HEAD "${T_MB}")" || {
		emit map unchecked "architecture-map.sh failed on HEAD"
		return
	}
	m_was="$(sh "${m_sh}" "${T_MB}")" || {
		emit map unchecked "architecture-map.sh failed on the merge base"
		return
	}
	m_new="$(printf '%s\n' "${m_now}" | M_WAS="${m_was}" awk '
		BEGIN { n = split(ENVIRON["M_WAS"], w, "\n"); for (i = 1; i <= n; i++) old[w[i]] = 1 }
		$0 != "" && !($0 in old)')"
	if [ -z "${m_new}" ]; then
		emit map clean
	else
		printf '%s\n' "${m_new}" | while IFS='	' read -r m_kind m_path; do emit map "${m_kind}" "${m_path}"; done
	fi
}

v_paths() { # stdin: `git diff --name-status` lines -> the paths a browser renders
	awk -F '\t' '{
		p = $2; b = p; sub(/.*\//, "", b)
		if (p ~ /(^|\/)(spec|openspec|docs|tests?|__tests__|e2e|fixtures)\//) next
		if (b ~ /\.(test|spec|stories)\.[^.]+$/) next
		if (b ~ /\.(tsx|jsx|vue|svelte|astro|css|scss|sass|less|html?|jinja2?|j2|erb|hbs)$/) print p
	}'
}

v_state() { # stdin: a PR body -> none | shown | recorded | na | empty
	tr -d '\r' | awk '
		/^##[ \t]+Visual changes[ \t]*$/ { ins = 1; seen = 1; next }
		ins && /^##[ \t]/ { ins = 0 }
		!ins { next }
		/!\[[^]]*\]\(https?:\/\/[^)]+\)/ || /<img[ \t][^>]*src=/ { shown = 1 }
		/^[ \t]*[-*+] \[[xX]\] N\/A/ { na = 1 }
		/Screenshots: not captured - `[^`]+`: [^ \t]/ { rec = 1 }
		/Screenshots: skipped - (Trivial change|hotfix|handed over)[ \t.`]*$/ { rec = 1 }
		END { print (!seen ? "none" : shown ? "shown" : rec ? "recorded" : na ? "na" : "empty") }'
}

check_visual() {
	[ -z "${DIFF}" ] || return 0
	if [ -z "${BODY}" ]; then
		target_mb visual >/dev/null || return 0
		v_p="$(git -c core.quotePath=false diff --name-status --no-renames "${T_MB}" HEAD | v_paths)"
		[ -z "${v_p}" ] ||
			emit visual due "$(printf '%s\n' "${v_p}" | sed -n 1p)	$(printf '%s\n' "${v_p}" | wc -l | tr -d ' ')"
		return 0
	fi
	[ -f "${BODY}" ] && [ -r "${BODY}" ] || {
		emit visual unchecked "PR body not readable: ${BODY}"
		return
	}
	v_s="$(v_state <"${BODY}")"
	[ "${v_s}" != none ] || {
		emit visual unchecked "no Visual changes section in the PR body"
		return
	}
	target_mb visual || return 0
	v_p="$(git -c core.quotePath=false diff --name-status --no-renames "${T_MB}" HEAD | v_paths)"
	if [ -z "${v_p}" ]; then
		if [ "${v_s}" = empty ]; then
			emit visual empty
		else
			emit visual clean
		fi
		return
	fi
	v_d="$(printf '%s\n' "${v_p}" | sed -n 1p)	$(printf '%s\n' "${v_p}" | wc -l | tr -d ' ')"
	case "${v_s}" in
	empty) emit visual missing "${v_d}" ;;
	na) emit visual na "${v_d}" ;;
	*) emit visual clean ;;
	esac
}

s_source() { # stdin: `git diff --numstat` lines -> `<added>\t<path>` for the source files
	while IFS='	' read -r s_add _ s_path; do
		[ "${s_add}" != - ] || continue
		case "$(steer_classify_path "${s_path}")" in
		lockfile | generated | documentation | spec | spike) continue ;;
		esac
		printf '%s\t%s\n' "${s_add}" "${s_path}"
	done | awk -F '\t' '{
		p = $2; b = p; sub(/.*\//, "", b)
		if (p ~ /(^|\/)(tests?|__tests__|e2e|fixtures)\//) next
		if (b ~ /\.(test|spec)\.[^.]+$/ || b ~ /^test_.*\.py$/ || b ~ /_test\.(py|go)$/ || b == "conftest.py") next
		if (p ~ /(^|\/)meta\/(_journal|[0-9]+_snapshot)\.json$/) next
		print
	}'
}

check_size() {
	[ -z "${DIFF}" ] || return 0
	target_mb size || return 0
	s_rows="$(git -c core.quotePath=false diff --numstat --no-renames "${T_MB}" HEAD | s_source)"
	s_gen="$(printf '%s\n' "${s_rows}" | cut -f 2 | git check-attr --stdin linguist-generated 2>/dev/null |
		sed -n -e 's/: linguist-generated: set$//p' -e 's/: linguist-generated: true$//p')"
	printf '%s\n' "${s_rows}" | S_GEN="${s_gen}" awk -F '\t' -v large="${SIZE_LARGE}" '
		BEGIN { n = split(ENVIRON["S_GEN"], g, "\n"); for (i = 1; i <= n; i++) gen[g[i]] = 1 }
		$0 != "" && !($2 in gen) { lines += $1; files++ }
		END { printf "size\t%s\t%d\t%d\n", (lines >= large ? "large" : "small"), lines, files }'
}

for c in "$@"; do
	"check_${c}"
done
