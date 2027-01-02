#!/usr/bin/env sh
# shellcheck disable=SC2016 # the backticks are Markdown in the PR body, never command substitution
# steer - plan and cut the production release: the deterministic half of /steer:work promote.
# Rationale: /steer:reference conventions -> "Deployment & environments". Also run, with no agent,
# by the opt-in .github/workflows/promote.yml.
#
# USAGE
#   sh scripts/promote.sh plan [--base <sha>] [--bump auto|major|minor|patch] [--no-version] [--allow-unprotected]
#   sh scripts/promote.sh cut --base <sha> [--bump <level>] [--no-version] [--allow-unprotected]
#   sh scripts/promote.sh body <release-ref>
#   sh scripts/promote.sh dispatch --base <sha> [--bump <level>] [--no-version]
#
# plan fetches, changes nothing else, and prints key=value lines: one `state=`, what led to it,
# `cut=yes|no` (whether cut would act with these flags) and `next=` (what a human does).
# cut re-runs the plan at the pinned --base and acts only when it says `cut=yes`. It never
# merges, deploys, forces or deletes. body prints the Release PR body for a pushed release branch.
# dispatch has promote.yml cut instead, and waits for it: the App authors the Release PR, so whoever
# dispatched it may approve it, where whoever runs cut never can.
# Exit: 0 done; 1 stopped on a state a human resolves; 2 a read or a tool failed, nothing was cut -
# except state=release-unopened, where the release branch is pushed and only its PR failed.
set -eu
# Bytes, not characters: one odd byte in a spec would stop sed or awk halfway through it.
LC_ALL=C
export LC_ALL

# The open-question parser sits beside this script in a product repo, under hooks/lib in the plugin.
here="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
for lib in "${here}/spec-questions.sh" "${here}/../hooks/lib/questions.sh"; do
	[ -f "${lib}" ] || continue
	# shellcheck source=/dev/null
	. "${lib}"
	break
done

emit() {
	printf '%s=%s\n' "$1" "$2"
	case "$1" in
	pr) pr="$2" ;;
	branch) branch="$2" ;;
	esac
}

# A read that gates the cut failed: never let it pass for "none open".
unreadable() {
	emit state unreadable
	emit cut no
	emit detail "$*"
	emit next "fix the read that failed, then run again"
	exit 2
}

next_step() { # <state> -> what a human does about it, in one line
	case "$1" in
	gate-not-pr) printf 'production is not gated by a PR into prod here (production_gate: %s); that gate is a human step' "${gate}" ;;
	no-prod-branch) printf 'a dev creates prod (git push origin origin/%s:refs/heads/prod) and runs /steer:setup protect' "${default}" ;;
	prod-unprotected) printf 'a dev runs /steer:setup protect: prod does not ask for the review its policy declares' ;;
	release-in-qa)
		who='a PO and a dev approve and merge it'
		[ "${profile}" != solo ] || who='read it and merge it'
		printf 'PR #%s is the release in QA: once it is tested, %s' "${pr}" "${who}"
		;;
	several-releases-open) printf 'close all but one Release PR into prod' ;;
	default-pr-open) printf 'close PR #%s: a release is a release/* snapshot, never %s itself' "${pr}" "${default}" ;;
	not-merged-back) printf 'a dev merges prod back into %s with a merge commit%s' "${default}" "${pr:+ (PR #${pr})}" ;;
	abandoned-release) printf 'a dev decides what becomes of the release branch that never reached prod%s; it may hold QA fixes' "${pr:+ (its PR #${pr} is closed)}" ;;
	old-cut-pr-open) printf 'a dev merges or closes PR #%s, a changelog cut from the old two-PR flow' "${pr}" ;;
	default-red) printf 'fix ci on %s, then promote again' "${default}" ;;
	question-open) printf 'the owner of each question answers it, or says it no longer blocks, through a PR into %s; then promote again' "${default}" ;;
	no-version) printf 'add the missing changelog fragments through a PR, or cut with --no-version if nothing a user sees ships' ;;
	fragment-unreadable) printf 'fix %s through a PR into %s, then promote again' "${broken}" "${default}" ;;
	bump-undetermined) printf 'choose the bump: --bump major, minor or patch' ;;
	release-unopened) printf 'cut opens the Release PR from %s; nothing is cut again' "${branch}" ;;
	version-already-cut | ready)
		# Inside Actions this is promote.yml's own plan, which goes on to cut. The workflow cannot
		# carry --allow-unprotected, so that flag keeps the cut in the session.
		if [ "${workflow}" = yes ] && [ -z "${GITHUB_ACTIONS:-}" ] && [ -z "${allow_unprotected}" ]; then
			printf 'dispatch --base %s' "${base}"
		else
			printf 'cut --base %s%s' "${base}" "${allow_unprotected:+ --allow-unprotected}"
		fi
		;;
	nothing-to-promote) printf 'nothing: prod already has everything' ;;
	esac
}

stop() {
	emit state "$1"
	case "$1" in
	ready | version-already-cut | release-unopened) emit cut yes ;;
	no-version) if [ -n "${no_version}" ]; then emit cut yes; else emit cut no; fi ;;
	*) emit cut no ;;
	esac
	emit next "$(next_step "$1")"
	exit 0
}

usage() {
	sed -n '7,11p' "$0" | sed 's/^# \{0,1\}//' >&2
	exit 2
}

default_branch() {
	d="${STEER_DEFAULT_BRANCH:-}"
	[ -n "${d}" ] || d="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##' || true)"
	printf '%s\n' "${d:-main}"
}

policy() { # <field> [<file>] -> its value in policy/<file, else delivery>.yml at ${base}
	git show "${base}:policy/${2:-delivery}.yml" 2>/dev/null |
		sed -n "s/^$1:[[:space:]]*\([^[:space:]#]*\).*/\1/p" | head -n 1
}

newest_version() { # <rev> -> the newest version cut there, no leading v
	git ls-tree --name-only "$1" .changes/ 2>/dev/null |
		sed -n 's#^\.changes/v\{0,1\}\([0-9][^/]*\)\.md$#\1#p' | sort -V | tail -n 1
}

version_file() { # <rev> <version> -> its path under .changes/, if cut there
	for f in ".changes/v$2.md" ".changes/$2.md"; do
		if git cat-file -e "$1:${f}" 2>/dev/null; then
			printf '%s\n' "${f}"
			return 0
		fi
	done
	return 1
}

find_changie() {
	changie="$(command -v changie 2>/dev/null || true)"
	# A mise shim resolves its version from the directory it runs in, and the cut runs elsewhere.
	case "${changie}" in
	"" | */shims/*) changie="$(mise which changie 2>/dev/null || true)" ;;
	esac
	[ -n "${changie}" ] || unreadable "changie is not on PATH (mise install)"
}

in_changes() { (cd "${tmp}/changes" && "${changie}" "$@"); }

# changie stops at the first bad fragment and does not always name it, so read each one alone.
# Prints nothing when it fails with no fragment at all: the config or changie is at fault.
unreadable_fragments() { # -> "<file>: <why>" per fragment
	alone="${tmp}/alone"
	mkdir -p "${alone}/.changes/unreleased"
	cp "${tmp}/changes/.changie.yaml" "${alone}/.changie.yaml"
	(cd "${alone}" && "${changie}" batch patch --dry-run) >/dev/null 2>&1 || return 0
	for f in "${tmp}"/changes/.changes/unreleased/*.yaml; do
		cp "${f}" "${alone}/.changes/unreleased/"
		(cd "${alone}" && "${changie}" batch patch --dry-run) >/dev/null 2>"${tmp}/alone.err" ||
			printf '%s: %s\n' ".changes/unreleased/${f##*/}" \
				"$(sed -n "1s/^Error: \(unmarshaling change file '[^']*': \)\{0,1\}//p" "${tmp}/alone.err")"
		rm -f "${alone}/.changes/unreleased/${f##*/}"
	done
}

level_between() { # <latest> <next> -> major | minor | patch
	a="${1#v}"
	b="${2#v}"
	if [ "${a%%.*}" != "${b%%.*}" ]; then
		printf major
		return 0
	fi
	a="${a#*.}"
	b="${b#*.}"
	if [ "${a%%.*}" != "${b%%.*}" ]; then
		printf minor
	else
		printf patch
	fi
}

breaking_commit() { # -> "<sha> <subject>" of the first commit since prod that marks a break
	{
		git log --no-merges --format='%h %s' "origin/prod..${base}" |
			grep -E '^[0-9a-f]+ [a-z]+(\([^)]*\))?!: ' || true
		git log --no-merges --format='%h %s' -E --grep='^BREAKING[ -]CHANGE: ' "origin/prod..${base}"
	} | head -n 1
}

prod_review() { # -> required | pr-only (a PR, and no approval on it) | none | unknown
	if ! n="$(gh api 'repos/{owner}/{repo}/rules/branches/prod' \
		--jq '[.[] | select(.type == "pull_request") | .parameters.required_approving_review_count] | max // "none"' 2>/dev/null)"; then
		printf unknown
		return 0
	fi
	if [ "${n}" -ge 1 ] 2>/dev/null; then
		printf required
		return 0
	fi
	if classic="$(gh api 'repos/{owner}/{repo}/branches/prod/protection' \
		--jq '.required_pull_request_reviews | if . then .required_approving_review_count // 0 else "none" end' 2>"${tmp}/gh.err")"; then
		:
	elif grep -q 'Branch not protected' "${tmp}/gh.err"; then
		classic=none
	else
		# Only an admin can read classic protection: a refusal says nothing about the branch.
		printf unknown
		return 0
	fi
	if [ "${classic}" -ge 1 ] 2>/dev/null; then
		printf required
	elif [ "${n} ${classic}" = 'none none' ]; then
		printf none
	else
		printf pr-only
	fi
}

# The branch must still hold what that PR closed on: a branch deleted and cut again is a new release.
closed_pr() { # <release branch> -> its newest closed or squashed PR into prod, if any; fails when it cannot tell
	gh pr list --base prod --head "$1" --state closed --limit 100 --json number,headRefOid \
		--jq '.[] | "\(.number) \(.headRefOid)"' >"${tmp}/closed" 2>/dev/null || return 1
	while read -r n oid; do
		if git merge-base --is-ancestor "${oid}" "origin/$1" 2>/dev/null; then
			printf '%s' "${n}"
			return 0
		fi
	done <"${tmp}/closed"
}

ci_state() { # -> green | red | pending | unknown, for the `ci` check on ${base}
	if ! c="$(gh api "repos/{owner}/{repo}/commits/${base}/check-runs?check_name=ci" \
		--jq '[.check_runs[] | select(.name == "ci")] | sort_by(.started_at) | last | (.conclusion // .status) // "none"' 2>/dev/null)"; then
		printf unknown
		return 0
	fi
	case "${c}" in
	success | skipped | neutral) printf green ;;
	failure | timed_out | startup_failure | action_required) printf red ;;
	queued | in_progress | waiting | pending | requested) printf pending ;;
	*) printf unknown ;;
	esac
}

tracker() { # <field> -> its value in spec/tracker.md at ${at}
	git show "${at}:spec/tracker.md" 2>/dev/null | sed -n "s/^$1:[[:space:]]*//p" | head -n 1 |
		sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e 's/^"\(.*\)"$/\1/' -e '/^\[/d'
}

header() { # <spec file> <field> -> its value in the file's `> <field>: ` header, wrapped lines included
	awk -v field="$2" '
		on && (!/^>/ || /^> *[A-Z][A-Za-z ]*:/) { exit }
		!on && $0 ~ ("^> *" field ":") { on = 1; sub(/^[^:]*:[[:space:]]*/, "") }
		on { sub(/^>[[:space:]]*/, ""); print }' "$1"
}

issue_closed_at() { # <repo, empty for this one> <number> -> epoch it closed as completed, 0 if it did not, `pr` for a pull request
	# promote.yml cuts with an App token that cannot read issues; the workflow's own token can.
	GH_TOKEN="${STEER_ISSUES_TOKEN:-${GH_TOKEN:-}}" gh issue view "$2" ${1:+--repo "$1"} --json state,stateReason,closedAt,url \
		--jq 'if (.url | test("/pull/[0-9]+$")) then "pr" elif .state == "CLOSED" and .stateReason == "COMPLETED" then (.closedAt | fromdateiso8601) else 0 end' \
		2>/dev/null </dev/null
}

# A feature ships when every issue its intent names was closed as completed before ${default} moved
# past ${at}: delivery lives on the issue, never in the spec. Only a GitHub tracker can be asked.
delivered() { # <intent file> -> yes | no | none (it names no issue) | unknown
	named="$(header "$1" Tracker | sed 's/<!--[^>]*-->//g')"
	case "${named}" in
	'' | [Nn]one*)
		printf none
		return 0
		;;
	esac
	case "$(tracker system)" in
	[Gg]it[Hh]ub) ;;
	*)
		printf unknown
		return 0
		;;
	esac
	moved="$(git log --first-parent --format=%ct "${at}..origin/${default}" | tail -n 1)"
	said=unknown
	for ref in $(printf '%s\n' "${named}" |
		grep -oE '(github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/issues/|([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)?#)[0-9]+'); do
		repo="$(printf '%s' "${ref}" | sed -e 's/#[0-9]*$//' -e 's#^github\.com/##' -e 's#/issues/[0-9]*$##')"
		closed="$(issue_closed_at "${repo:-$(tracker repository)}" "${ref##*[#/]}")" || closed=unread
		case "${closed}" in
		pr) continue ;;
		0) said=no ;;
		*[!0-9]* | '') said=unknown ;;
		# Closed once ${default} had moved on: the work may not be in ${at}.
		*) if [ "${closed}" -lt "${moved:-$((closed + 1))}" ]; then said=yes; else said=unknown; fi ;;
		esac
		[ "${said}" = yes ] || break
	done
	printf '%s' "${said}"
}

# The blocking questions a release of ${at} may not carry (ENUMS.md -> required_before): on a feature
# it ships every gate has come; on the product's own files, only one held for production.
open_questions() { # stops on those; warns about one on a feature that may or may not ship
	: >"${tmp}/questions"
	: >"${tmp}/maybe"
	! git cat-file -e "${at}:spec/PRODUCT.md" 2>/dev/null ||
		emit warning "this product's specs live in its workspace repo; look there for a blocking question on what this release ships"
	git -c core.quotePath=false ls-tree -r --name-only "${at}" spec/ >"${tmp}/paths"
	grep -E '^spec/(vision|PRODUCTIONIZATION)\.md$|^spec/features/[^/]+/intent\.md$' "${tmp}/paths" >"${tmp}/specs" || return 0
	command -v steer_questions_parse >/dev/null 2>&1 ||
		unreadable "the open questions: scripts/spec-questions.sh is missing (/steer:setup sync)"
	while IFS= read -r f; do
		git show "${at}:${f}" >"${tmp}/spec.md"
		steer_questions_parse "${tmp}/spec.md" >"${tmp}/records" || unreadable "the open questions of ${f}"
		feature="$(awk -F '\t' '$1 == "S" { print $2; exit }' "${tmp}/records")"
		case "${f}" in
		spec/features/*) only='' ;;
		*)
			only=production-release
			case "$(header "${tmp}/spec.md" Lifecycle)" in superseded*) continue ;; esac
			;;
		esac
		found="$(awk -F '\t' -v f="${f}" -v only="${only}" '
			$1 == "Q" && $5 == "blocking" && $4 ~ /^(open|investigating|deferred)$/ && (only == "" || $6 == only) {
				printf "%s %s (%s, owner %s) %s\n", f, $2, $4, $7, $10 }' "${tmp}/records")"
		[ -n "${found}" ] || continue
		ships=yes
		[ -n "${only}" ] || [ "${feature}" = live ] || ships="$(delivered "${tmp}/spec.md")"
		case "${ships} ${feature}" in
		yes*) printf '%s\n' "${found}" >>"${tmp}/questions" ;;
		*draft) ;;
		*) printf '%s\n' "${found}" >>"${tmp}/maybe" ;;
		esac
	done <"${tmp}/specs"
	[ ! -s "${tmp}/maybe" ] ||
		emit warning "a blocking question is open on a feature not known to be delivered; if this release ships it, answer it first: $(tr '\n' ';' <"${tmp}/maybe")"
	if [ -s "${tmp}/questions" ]; then
		emit detail "$(tr '\n' ';' <"${tmp}/questions")"
		stop question-open
	fi
}

features_at() { # <rev> <status> -> the features whose intent header says so there, sorted
	git -c core.quotePath=false grep -liE "^> *Status:[[:space:]]*$2" "$1" -- ':(glob)spec/features/*/intent.md' 2>/dev/null |
		while IFS= read -r f; do
			git show "${f}" >"${tmp}/intent.md"
			f="${f%/intent.md}"
			case "$(header "${tmp}/intent.md" Status | tr '[:upper:]' '[:lower:]')" in "$2"*) printf '%s\n' "${f##*/}" ;; esac
		done | sort
}

# A step straight from live back to approved is a human saying the feature ships hidden, and a human
# says when it shows. One that went back through draft is being approved again.
ships_hidden() { # <intent path>
	back="$(git log -1 --full-history --format=%H -G'^> *Status:[[:space:]]*live' "${base}" -- "$1")"
	[ -n "${back}" ] && git show "${back}:$1" >"${tmp}/back.md" 2>/dev/null || return 1
	case "$(header "${tmp}/back.md" Status)" in [Aa]pproved*) ;; *) return 1 ;; esac
}

# What the release puts in users' hands, and cut marks live: a feature the PO approved whose issue
# says it is delivered.
going_live() {
	ids=''
	unsure=''
	for id in $(features_at "${base}" approved); do
		f="spec/features/${id}/intent.md"
		! ships_hidden "${f}" || continue
		git show "${base}:${f}" >"${tmp}/spec.md"
		case "$(delivered "${tmp}/spec.md")" in
		yes) ids="${ids}${ids:+ }${id}" ;;
		unknown) unsure="${unsure}${unsure:+ }${id}" ;;
		esac
	done
	[ -z "${ids}" ] || emit live "${ids}"
	[ -z "${unsure}" ] || emit warning "cannot tell whether this release ships ${unsure}; left at approved"
}

plan() {
	pr=''
	branch=''
	workflow=''
	default="$(default_branch)"
	emit default "${default}"
	git fetch --quiet origin "+refs/heads/${default}:refs/remotes/origin/${default}" 2>/dev/null ||
		unreadable "cannot fetch ${default} from origin"
	if [ -z "${base}" ]; then
		base="$(git rev-parse "origin/${default}")"
	else
		base="$(git rev-parse --verify --quiet "${base}^{commit}")" || unreadable "--base is not a commit in this clone"
		git merge-base --is-ancestor "${base}" "origin/${default}" ||
			unreadable "--base ${base} is not on ${default}"
	fi
	emit base "${base}"
	workflow=no
	! git cat-file -e "${base}:.github/workflows/promote.yml" 2>/dev/null || workflow=yes
	emit workflow "${workflow}"

	profile="$(policy profile branch-protection)"
	gate="$(policy production_gate)"
	if [ -z "${gate}" ]; then
		gate=prod-branch-pr
		emit gate_assumed yes
	fi
	emit gate "${gate}"
	fragments="$(git ls-tree -r --name-only "${base}" .changes/unreleased/ 2>/dev/null | grep -c '\.yaml$' || true)"
	emit fragments "${fragments}"
	[ "${gate}" = prod-branch-pr ] || stop gate-not-pr

	rc=0
	git ls-remote --exit-code --heads origin prod >/dev/null 2>&1 || rc=$?
	case "${rc}" in
	0) ;;
	2) stop no-prod-branch ;;
	*) unreadable "cannot list origin's branches" ;;
	esac
	git fetch --quiet --prune origin '+refs/heads/prod:refs/remotes/origin/prod' \
		'+refs/heads/release/*:refs/remotes/origin/release/*' 2>/dev/null ||
		unreadable "cannot fetch prod and the release branches from origin"

	review="$(prod_review)"
	emit prod_review "${review}"
	case "${review} ${profile}" in
	required*) ;;
	unknown*) emit warning "could not read whether prod requires a review; check /steer:setup protect verify" ;;
	# What /steer:setup protect applies for one dev: GitHub lets no author approve their own PR.
	'pr-only solo') emit warning "no approval is required on the Release PR (profile: solo); whoever merges it reads it first" ;;
	*) [ -n "${allow_unprotected}" ] || stop prod-unprotected ;;
	esac

	if ! prs="$(gh pr list --base prod --state open --limit 100 --json number,headRefName \
		--jq '.[] | "\(.number) \(.headRefName)"' 2>/dev/null)"; then
		unreadable "cannot list the open PRs into prod (gh pr list failed)"
	fi
	releases="$(printf '%s\n' "${prs}" | grep ' release/' || true)"
	case "$(printf '%s' "${releases}" | grep -c . || true)" in
	0) ;;
	1)
		emit pr "${releases%% *}"
		emit branch "${releases#* }"
		if git merge-base --is-ancestor origin/prod "origin/${releases#* }" 2>/dev/null; then
			emit contains_prod yes
		else
			emit contains_prod no
		fi
		stop release-in-qa
		;;
	*)
		emit detail "$(printf '%s' "${releases}" | tr '\n' ';')"
		stop several-releases-open
		;;
	esac
	from_default="$(printf '%s\n' "${prs}" | grep " ${default}\$" || true)"
	if [ -n "${from_default}" ]; then
		emit pr "${from_default%% *}"
		stop default-pr-open
	fi

	if ! prs="$(gh pr list --base "${default}" --state open --limit 100 --json number,headRefName \
		--jq '.[] | "\(.number) \(.headRefName)"' 2>/dev/null)"; then
		unreadable "cannot list the open PRs into ${default} (gh pr list failed)"
	fi
	if ! git merge-base --is-ancestor origin/prod "${base}"; then
		emit detail "$(git log --no-merges --format='%h %s' "${base}..origin/prod" | head -n 5 | tr '\n' ';')"
		back="$(printf '%s\n' "${prs}" | grep ' merge-back/' | head -n 1 || true)"
		[ -z "${back}" ] || emit pr "${back%% *}"
		stop not-merged-back
	fi

	left="$(git branch -r --no-merged origin/prod --list 'origin/release/*' --format='%(refname:short)')"
	if [ -n "${left}" ]; then
		unopened=''
		for b in ${left}; do
			b="${b#origin/}"
			closed="$(closed_pr "${b}")" || unreadable "cannot list the closed PRs from ${b} into prod (gh pr list failed)"
			# The names cut gives and ci:promotion admits: no other branch is promote's to open.
			if [ -n "${closed}" ] || ! printf '%s\n' "${b}" | grep -Eq '^release/(v[0-9]+\.[0-9]+\.[0-9]+|[0-9a-f]{7,40})$'; then
				[ -z "${closed}" ] || emit pr "${closed}"
				emit branch "${b}"
				stop abandoned-release
			fi
			unopened="${unopened}${unopened:+ }${b}"
		done
		case "${unopened}" in
		*' '*)
			emit detail "${unopened}"
			stop abandoned-release
			;;
		esac
		emit branch "${unopened}"
		[ "${bump}" = auto ] || emit warning "${unopened} is already cut, so --bump ${bump} changes nothing"
		stop release-unopened
	fi

	old_cut="$(printf '%s\n' "${prs}" | grep ' chore/release-' | head -n 1 || true)"
	if [ -n "${old_cut}" ]; then
		emit pr "${old_cut%% *}"
		stop old-cut-pr-open
	fi

	ci="$(ci_state)"
	emit ci "${ci}"
	case "${ci}" in
	red) stop default-red ;;
	pending) emit warning "ci is still running on ${base}; the Release PR runs it again" ;;
	unknown) emit warning "could not read a ci result for ${base}" ;;
	esac

	commits="$(git rev-list --count "origin/prod..${base}")"
	emit commits "${commits}"
	at="${base}"
	cut_version="$(newest_version "${base}")"
	if [ -n "${cut_version}" ] && ! version_file origin/prod "${cut_version}" >/dev/null; then
		emit version "${cut_version}"
		emit branch "release/v${cut_version}"
		at="$(git log -1 --diff-filter=A --format=%H "${base}" -- "$(version_file "${base}" "${cut_version}")")"
		emit cut_commit "${at}"
		open_questions
		stop version-already-cut
	fi

	if [ "${fragments}" = 0 ]; then
		# A merge-back leaves main one commit ahead of prod with nothing different to ship.
		! git diff --quiet origin/prod "${base}" || stop nothing-to-promote
		open_questions
		emit branch "release/$(git rev-parse --short=7 "${base}")"
		stop no-version
	fi

	open_questions
	find_changie
	mkdir -p "${tmp}/changes"
	git archive "${base}" .changie.yaml .changes 2>/dev/null | tar -x -C "${tmp}/changes" 2>/dev/null ||
		unreadable "cannot read .changie.yaml and .changes/ at ${base}"
	latest="$(in_changes latest 2>/dev/null)" || unreadable "changie latest failed at ${base}"
	emit latest "${latest#v}"
	# `changie next <level>` never reads the fragments, so an explicit --bump would fail in the cut.
	if ! in_changes batch patch --dry-run >/dev/null 2>"${tmp}/changie.err"; then
		unread="$(unreadable_fragments)"
		[ -n "${unread}" ] || unreadable "changie batch failed at ${base}: $(head -n 1 "${tmp}/changie.err")"
		emit detail "$(printf '%s' "${unread}" | tr '\n' ';')"
		broken="$(printf '%s\n' "${unread}" | sed 's/: .*//' | tr '\n' ' ')"
		broken="${broken% }"
		stop fragment-unreadable
	fi
	if [ "${bump}" != auto ]; then
		level="${bump}"
		reason="chosen at the cut"
	else
		if ! next="$(in_changes next auto 2>"${tmp}/changie.err")"; then
			emit detail "$(head -n 1 "${tmp}/changie.err")"
			stop bump-undetermined
		fi
		level="$(level_between "${latest}" "${next}")"
		reason="from the changelog kinds"
		breaking="$(breaking_commit)"
		if [ "${level}" != major ] && [ -n "${breaking}" ]; then
			level=major
			reason="from commit ${breaking%% *} (${breaking#* })"
		fi
		# Semver leaves 0.x open to breaking changes, so 1.0.0 is only ever asked for.
		latest="${latest#v}"
		if [ "${level}" = major ] && [ "${latest%%.*}" = 0 ]; then
			level=minor
			reason="a breaking change below 1.0.0, ${reason}"
		fi
	fi
	version="$(in_changes next "${level}" 2>/dev/null)" || unreadable "changie next ${level} failed at ${base}"
	emit version "${version#v}"
	emit bump "${level}"
	emit bump_reason "${reason}"
	emit branch "release/v${version#v}"
	going_live
	stop ready
}

reflow() { # a changelog version file -> Markdown for a PR body, where a newline renders as <br>
	awk 'NR == 1 && /^## / { next }
		/^[[:space:]]+[^-*[:space:]]/ && buf != "" { sub(/^[[:space:]]+/, " "); buf = buf $0; next }
		{ if (seen) print buf; buf = $0; seen = 1 }
		END { if (seen) print buf }'
}

body() { # <release-ref> -> the Release PR body
	ref="$1"
	base="${ref}"
	branch="${ref#origin/}"
	default="$(default_branch)"
	version="${branch#release/v}"
	if [ "${version}" != "${branch}" ] && file="$(version_file "${ref}" "${version}")"; then
		git show "${ref}:${file}" | reflow
		cut="$(git log -1 --diff-filter=A --format=%H "${ref}" -- "${file}")"
		line="$(git log -1 --format=%b "${cut}" | sed -n 's/^Bump: //p' | head -n 1)"
		[ -z "${line}" ] || printf '\nVersion bump: %s.\n' "${line}"
		features_at "${cut}^" approved >"${tmp}/before"
		features_at "${ref}" live | comm -12 "${tmp}/before" - >"${tmp}/live"
		if [ -s "${tmp}/live" ]; then
			printf '\n### Features marked live\n\nApproved features whose spec says `live` once this merges.\n\n'
			while IFS= read -r id; do
				printf -- '- %s (`%s`)\n' "$(git show "${ref}:spec/features/${id}/intent.md" | sed -n 's/^# *//p' | head -n 1)" "${id}"
			done <"${tmp}/live"
		fi
	else
		printf 'This promotion carries no changelog version: nothing in it changes what a user sees.\n'
	fi
	total="$(git rev-list --count "origin/prod..${ref}")"
	printf '\n### Commits\n\n```text\n'
	git log --oneline "origin/prod..${ref}" | head -n 150
	printf '```\n'
	[ "${total}" -le 150 ] || printf '\n...and %s more.\n' "$((total - 150))"
	printf '\n### QA\n\n'
	hold="$(policy release_hold)"
	case "${hold}" in
	"" | none) ;;
	*) printf -- '- The `%s` environment now runs `%s`, and the PO tests it there. Merges into `%s` keep landing and deploy once this PR closes.\n' "${hold}" "${branch}" "${default}" ;;
	esac
	if [ "$(policy profile branch-protection)" = solo ]; then
		printf -- '- A QA defect is fixed by a PR into `%s`: `ci` green, no changelog fragment.\n' "${branch}"
		printf -- '- No approval is required (`profile: solo`): whoever merges this PR reads it first.\n'
	else
		printf -- '- A QA defect is fixed by a PR into `%s`: one dev approval, `ci` green, no changelog fragment. Merging it dismisses the approvals here.\n' "${branch}"
		printf -- '- Approvals are what the `prod` ruleset requires - by default one member of the PO team and one of the dev team, never the author of this PR.\n'
	fi
	printf '\n**Merging this PR deploys production.** That is a human decision.\n'
}

open_pr() { # <branch> <title>
	body "origin/$1" >"${tmp}/body.md"
	if ! url="$(gh pr create --base prod --head "$1" --title "$2" --body-file "${tmp}/body.md")"; then
		emit detail "the branch is pushed but the PR could not be opened; run cut again to open it"
		emit state release-unopened
		exit 2
	fi
	emit pr_url "${url}"
	emit state opened
}

push_release() { # <commit> <branch>
	if ! git push --quiet origin "$1:refs/heads/$2" 2>"${tmp}/push.err"; then
		emit detail "$(grep -m 1 . "${tmp}/push.err" || true)"
		if grep -q 'Required status check "ci" is expected' "${tmp}/push.err"; then
			emit state push-refused-ci
		else
			emit state push-refused
		fi
		exit 1
	fi
	git fetch --quiet origin "+refs/heads/$2:refs/remotes/origin/$2"
}

cut() {
	[ -n "${base}" ] || usage
	# Not `(plan) || rc=$?`: there the shell ignores set -e, and a read that failed would pass.
	set +e
	(
		set -e
		plan
	) >"${tmp}/plan"
	rc=$?
	set -e
	val() { sed -n "s/^$1=//p" "${tmp}/plan" | head -n 1; }
	state="$(val state)"
	if [ "$(val cut)" != yes ]; then
		cat "${tmp}/plan"
		[ "${rc}" != 0 ] || [ "${state}" = nothing-to-promote ] || rc=1
		exit "${rc}"
	fi
	grep -v -e '^state=' -e '^cut=' -e '^next=' "${tmp}/plan"
	base="$(val base)"
	branch="$(val branch)"
	version="$(val version)"

	case "${state}" in
	release-unopened)
		case "${branch}" in
		release/v*) open_pr "${branch}" "Release ${branch#release/}" ;;
		*) open_pr "${branch}" "Promote ${branch#release/} (no version)" ;;
		esac
		;;
	no-version)
		push_release "${base}" "${branch}"
		open_pr "${branch}" "Promote ${branch#release/} (no version)"
		;;
	version-already-cut)
		push_release "$(val cut_commit)" "${branch}"
		open_pr "${branch}" "Release v${version}"
		;;
	ready)
		find_changie
		wt="${tmp}/tree"
		# The cut is generated output in a throwaway checkout mise does not trust, so the repo's
		# commit hooks cannot run there; `ci` on the Release PR is what checks it.
		git -c core.hooksPath=/dev/null worktree add --quiet --detach "${wt}" "${base}"
		(cd "${wt}" && "${changie}" batch "$(val bump)" && "${changie}" merge) >/dev/null
		version_file_path="${wt}/.changes/v${version}.md"
		[ -f "${version_file_path}" ] || [ -f "${wt}/.changes/${version}.md" ] ||
			unreadable "changie cut a version other than ${version}"
		for id in $(val live); do
			intent="${wt}/spec/features/${id}/intent.md"
			awk '!done && /^> *Status:/ { sub(/:[[:space:]]*[A-Za-z]+/, ": live"); done = 1 } { print }' "${intent}" >"${tmp}/intent"
			cat "${tmp}/intent" >"${intent}"
		done
		git -C "${wt}" add -A
		git -C "${wt}" -c core.hooksPath=/dev/null commit --quiet \
			-m "chore(release): v${version}" -m "Bump: $(val bump), $(val bump_reason)"
		push_release "$(git -C "${wt}" rev-parse HEAD)" "${branch}"
		open_pr "${branch}" "Release v${version}"
		;;
	esac
}

dispatch() {
	[ -n "${base}" ] || usage
	set -- -f "base=${base}" -f "bump=${bump}"
	[ -z "${no_version}" ] || set -- "$@" -f no_version=true
	if ! gh workflow run promote.yml --ref "$(default_branch)" "$@" >"${tmp}/run.out" 2>&1; then
		emit detail "$(grep -m 1 . "${tmp}/run.out" || true)"
		emit state dispatch-failed
		exit 2
	fi
	url="$(grep -o 'https://[^[:space:]]*/actions/runs/[0-9]*' "${tmp}/run.out" | head -n 1 || true)"
	if [ -z "${url}" ]; then
		emit state dispatched
		emit next "follow the run in the Actions tab, then plan again"
		exit 0
	fi
	emit run_url "${url}"
	if ! gh run watch "${url##*/}" --exit-status >/dev/null 2>&1; then
		emit failed_step "$(gh run view "${url##*/}" --json jobs \
			--jq '[.jobs[].steps[] | select(.conclusion == "failure") | .name] | first // ""' 2>/dev/null || true)"
		emit state workflow-failed
		exit 1
	fi
	if ! url="$(gh pr list --base prod --state open --limit 100 --json url,headRefName \
		--jq '.[] | select(.headRefName | startswith("release/")) | .url' 2>/dev/null)"; then
		unreadable "the run passed and the open PRs into prod cannot be listed"
	fi
	if [ -z "${url}" ]; then
		emit state nothing-to-promote
	else
		emit pr_url "$(printf '%s\n' "${url}" | head -n 1)"
		emit state opened
	fi
}

cmd="${1:-}"
[ $# -eq 0 ] || shift
base=''
bump=auto
no_version=''
allow_unprotected=''
ref=''
while [ $# -gt 0 ]; do
	case "$1" in
	--base)
		base="${2:-}"
		shift
		;;
	--bump)
		bump="${2:-}"
		shift
		;;
	--no-version) no_version=yes ;;
	--allow-unprotected) allow_unprotected=yes ;;
	-*) usage ;;
	*) ref="$1" ;;
	esac
	shift
done
case "${bump}" in
auto | major | minor | patch) ;;
*) usage ;;
esac

tmp="$(mktemp -d "${TMPDIR:-/tmp}/steer-promote.XXXXXX")"
cleanup() {
	[ ! -d "${tmp}/tree" ] || git worktree remove --force "${tmp}/tree" 2>/dev/null || true
	rm -rf "${tmp}"
}
trap cleanup EXIT

case "${cmd}" in
plan) (plan) ;;
cut) cut ;;
dispatch) dispatch ;;
body)
	[ -n "${ref}" ] || usage
	body "${ref}"
	;;
*) usage ;;
esac
