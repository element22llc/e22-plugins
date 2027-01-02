#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# promote.sh, the deterministic half of /steer:work promote: each state `plan` reports and what
# `cut` pushes, over two release cycles against a real origin and the real changie, gh stubbed.
S="${PLUGIN}/templates/scaffold"
R="${WORK}/repo"
O="${WORK}/origin.git"
GH="${WORK}/gh"
mkdir -p "${R}/src" "${R}/policy" "${R}/.changes/unreleased" "${WORK}/bin" "${GH}"

printf '[user]\n\tname = t\n\temail = t@example.com\n[commit]\n\tgpgsign = false\n' >"${WORK}/gitconfig"
export GIT_CONFIG_GLOBAL="${WORK}/gitconfig" GIT_CONFIG_NOSYSTEM=1 GH_DIR="${GH}"

cat >"${WORK}/bin/gh" <<'EOF'
#!/bin/sh
get() { cat "${GH_DIR}/$1" 2>/dev/null || printf '%s' "$2"; }
case "$1" in
pr)
	case "$2" in
	list)
		[ ! -e "${GH_DIR}/fail-list" ] || exit 1
		case " $* " in
		*" --state closed "*)
			[ ! -e "${GH_DIR}/fail-closed" ] || exit 1
			get closed-prs ''
			;;
		*" --base prod "*) get prod-prs '' ;;
		*) get main-prs '' ;;
		esac
		;;
	create)
		printf '%s\n' "$*" >>"${GH_DIR}/created"
		while [ $# -gt 0 ]; do
			[ "$1" != --body-file ] || cp "$2" "${GH_DIR}/body"
			shift
		done
		[ ! -e "${GH_DIR}/fail-create" ] || exit 1
		printf 'https://example.test/pull/1\n'
		;;
	esac
	;;
api)
	case "$2" in
	*/rules/branches/prod)
		[ ! -e "${GH_DIR}/fail-rules" ] || exit 1
		get rules 2
		;;
	*/protection)
		[ ! -e "${GH_DIR}/classic" ] || exec cat "${GH_DIR}/classic"
		printf 'Branch not protected\n' >&2
		exit 1
		;;
	*/check-runs\?check_name=ci) get ci success ;;
	esac
	;;
issue)
	printf '%s token=%s\n' "$3 $4 $5" "${GH_TOKEN:-}" >>"${GH_DIR}/issues-read"
	cat "${GH_DIR}/issue-$3"
	;;
workflow)
	printf '%s\n' "$*" >>"${GH_DIR}/dispatched"
	[ ! -e "${GH_DIR}/fail-dispatch" ] || exit 1
	get run-out 'https://example.test/o/r/actions/runs/42'
	;;
run)
	case "$2" in
	watch) [ ! -e "${GH_DIR}/run-red" ] ;;
	view) get failed-step 'Require the GitHub App' ;;
	esac
	;;
esac
EOF
chmod +x "${WORK}/bin/gh"

g() { git -C "${R}" "$@"; }
gh_set() { printf '%s' "$2" >"${GH}/$1"; }
land() { # <subject> [<body>]
	g add -A
	g commit -qm "$1" ${2:+-m "$2"}
	g push -q origin main
}
N=1
frag() { # <Kind> <slug>
	printf 'kind: %s\ntime: 2026-01-0%sT10:00:00.000000-05:00\ncustom:\n  Slug: %s\nbody: |\n  - **%s: %s.** Wrapped\n    onto a second line.\n' \
		"$1" "${N}" "$2" "$1" "$2" >"${R}/.changes/unreleased/$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')-2026010${N}-1000-$2.yaml"
	N=$((N + 1))
}
p() { (cd "${R}" && PATH="${WORK}/bin:${PATH}" STEER_DEFAULT_BRANCH="${DEF:-main}" sh "${PLUGIN}/scripts/promote.sh" "$@" 2>/dev/null); }
plan() { OUT="$(p plan "$@")"; }
cut() {
	OUT="$(p cut "$@")"
	rc=$?
}
f() { printf '%s\n' "${OUT}" | sed -n "s/^$1=//p" | head -n 1; }
tip() { g rev-parse origin/main; }

command -v changie >/dev/null 2>&1 && ok || bad "changie is on PATH (run through mise)"

git init -q --bare "${O}"
git init -q -b main "${R}"
g remote add origin "${O}"
cp "${S}/changie.yaml" "${R}/.changie.yaml"
cp "${S}/changes/header.tpl.md" "${R}/.changes/header.tpl.md"
: >"${R}/.changes/unreleased/.gitkeep"
printf 'production_gate: prod-branch-pr # the reviewed PR into prod\nrelease_hold: non-prod\n' >"${R}/policy/delivery.yml"
printf 'base\n' >"${R}/src/app.ts"
land base

plan
assert_eq "plan: no prod branch" "$(f state)" "no-prod-branch"
g push -q origin main:prod
plan
assert_eq "plan: prod equal to main is nothing to promote" "$(f state)" "nothing-to-promote"

printf 'feat1\n' >>"${R}/src/app.ts"
land "chore: tidy"
plan
assert_eq "plan: a diff with no fragment is a promotion with no version" "$(f state)" "no-version"
SHORT="$(g rev-parse --short=7 HEAD)"
assert_eq "plan: it names the short-sha branch" "$(f branch)" "release/${SHORT}"
assert_eq "plan: and would not cut it unasked" "$(f cut)" "no"
plan --no-version
assert_eq "plan: --no-version says cut would act" "$(f state) $(f cut)" "no-version yes"
cut --base "$(tip)"
assert_eq "cut: no version is never cut unasked" "${rc} $(f state)" "1 no-version"
cut --base "$(tip)" --no-version
assert_eq "cut: --no-version snapshots the base itself" "${rc} $(f state) $(git -C "${O}" rev-parse "release/${SHORT}")" "0 opened $(tip)"
assert_has "cut: its PR says there is no version" "$(cat "${GH}/created")" "--head release/${SHORT} --title Promote ${SHORT} (no version)"
assert_has "body: says nothing user-visible ships" "$(cat "${GH}/body")" "carries no changelog version"
g push -q origin --delete "release/${SHORT}"
rm -f "${GH}/created" "${GH}/body"

frag Fixed login-null-pointer
land "fix: handle a null pointer on login"
plan
assert_eq "plan: a Fixed fragment is ready" "$(f state)" "ready"
assert_eq "plan: Fixed cuts a patch" "$(f version) $(f bump)" "0.0.1 patch"
assert_eq "plan: no promote.yml, no workflow" "$(f workflow)" "no"
assert_eq "plan: the base is the fetched default tip" "$(f base)" "$(tip)"
assert_eq "plan: ready says cut would act, and how" "$(f cut) $(f next)" "yes cut --base $(tip)"

# A fragment changie cannot read stops every bump; a kind with no auto level is the one --bump fixes (#1161).
BAD=.changes/unreleased/fixed-20260101-0000-bad-quote.yaml
printf "kind: Fixed\nbody: '- **Fixed: the provider's message.**'\ntime: 2026-01-01T00:00:00Z\n" >"${R}/${BAD}"
land "fix: reword the entry"
for bump in auto minor; do
	plan --bump "${bump}"
	assert_eq "plan: an unreadable fragment stops --bump ${bump}" "$(f state) $(f cut)" "fragment-unreadable no"
	assert_has "plan: --bump ${bump} names the file and why" "$(f detail)" "^${BAD}: yaml: "
	assert_eq "plan: --bump ${bump} says to fix it through a PR" "$(f next)" "fix ${BAD} through a PR into main, then promote again"
done
cut --base "$(tip)" --bump minor
assert_eq "cut: an unreadable fragment is never cut" "${rc} $(f state) $(git -C "${O}" for-each-ref refs/heads/release | wc -l | tr -d ' ')" "1 fragment-unreadable 0"
printf 'kind: Bogus\nbody: x\ntime: 2026-01-01T00:00:00Z\n' >"${R}/${BAD}"
land "fix: reword it again"
plan
assert_has "plan: an unknown kind is named too" "$(f state) $(f detail)" "^fragment-unreadable ${BAD}: kind not found"
g rm -q "${BAD}"
sed '/^    auto:/d' "${S}/changie.yaml" >"${R}/.changie.yaml"
land "chore: drop the auto levels"
plan
assert_eq "plan: kinds with no auto level still ask for the bump" "$(f state)" "bump-undetermined"
plan --bump patch
assert_eq "plan: and --bump settles it" "$(f state)" "ready"
cp "${S}/changie.yaml" "${R}/.changie.yaml"
land "chore: restore the auto levels"

# A blocking question stops the release that ships its feature, and only that one. The issue says what
# ships: the stub answers with the epoch it closed as completed, 0, or `pr` for a pull request.
INTENT=spec/features/exports/intent.md
spec() { # <file> <header lines> <Q status> <impact> <required_before>
	mkdir -p "${R}/$(dirname "$1")"
	printf '# T\n\n%s\n\n## Open questions\n\n### Q-009 - Which retention applies?\n\n- status: %s\n- impact: %s\n- owner: security\n- required_before: %s\n' \
		"$2" "$3" "$4" "$5" >"${R}/$1"
	land "docs: spec"
}
exports() { spec "${INTENT}" "> Status: ${1}
> Tracker: ${2}
> Approved by: @po" "$3" "$4" "$5"; }
MAYBE='^ready a blocking question is open on a feature not known to be delivered'
mkdir -p "${R}/spec"
printf -- '---\nsystem: github   # the tracker\nrepository: "o/tracker"\n---\n' >"${R}/spec/tracker.md"
exports approved '#12' open blocking production-release
gh_set issue-12 0
plan
assert_has "plan: a question on a feature whose issue is open only warns" "$(f state) $(f warning)" "${MAYBE}"
assert_has "plan: and the warning names it" "$(f warning)" "${INTENT} Q-009 (open, owner security) Which retention applies?;"
gh_set issue-12 1700000000
plan
assert_eq "plan: a question on a feature it ships stops it" "$(f state) $(f cut)" "question-open no"
assert_eq "plan: it names the file, the question and its owner" "$(f detail)" "${INTENT} Q-009 (open, owner security) Which retention applies?;"
assert_has "plan: and who settles it" "$(f next)" "the owner of each question answers it"
assert_has "plan: a bare ref is read in the declared tracker repo" "$(tail -n 1 "${GH}/issues-read")" "^12 --repo o/tracker token=$"
cut --base "$(tip)"
assert_eq "cut: an unanswered question is never released" "${rc} $(f state)" "1 question-open"
OUT="$(STEER_ISSUES_TOKEN=wf GH_TOKEN=app p plan)"
assert_eq "plan: issues are read with the token that may" "$(tail -n 1 "${GH}/issues-read")" "12 --repo o/tracker token=wf"
SHIPPED="$(tip)"
printf 'later\n' >>"${R}/src/app.ts"
land "chore: work after the base"
gh_set issue-12 9999999999
plan --base "${SHIPPED}"
assert_has "plan: an issue closed after the base may not be in this release" "$(f state) $(f warning)" "${MAYBE}"
rm -f "${GH}/issue-12"
plan
assert_has "plan: an unreadable issue warns, never stops" "$(f state) $(f warning)" "${MAYBE}"
exports draft '#12' open blocking production-release
plan
assert_eq "plan: a draft not delivered is not in this release" "$(f state) $(f warning)" "ready "

# The Tracker line as people write it.
gh_set issue-12 1700000000
gh_set issue-13 0
gh_set issue-45 pr
exports approved '#12 (import),
>   #13 (export)' open blocking implementation
plan
assert_has "plan: a wrapped Tracker line is read whole" "$(f state) $(f warning)" "${MAYBE}"
for line in '#12 (PR #45)' '#12 <!-- was #13 -->' 'https://github.com/o/r/issues/12'; do
	exports approved "${line}" open blocking implementation
	plan
	assert_eq "plan: the feature's issue is found in '${line}'" "$(f state)" "question-open"
done
assert_has "plan: a URL ref names its own repo" "$(tail -n 1 "${GH}/issues-read")" "^12 --repo o/r "
: >"${GH}/issues-read"
exports approved 'none yet (see #12)' open blocking implementation
plan
assert_has "plan: 'none yet' names no issue, whatever follows" "$(f state) $(f warning)" "${MAYBE}"
assert_eq "plan: and none is read" "$(cat "${GH}/issues-read")" ""
printf 'system: jira\n' >"${R}/spec/tracker.md"
exports approved 'PROJ-12' open blocking implementation
plan
assert_has "plan: another tracker cannot be asked, so it warns" "$(f state) $(f warning)" "${MAYBE}"

for q in "deferred blocking implementation question-open" "resolved blocking production-release ready" "open non-blocking production-release ready"; do
	# shellcheck disable=SC2086 # three fields and the expected state
	set -- ${q}
	exports live 'none yet' "$1" "$2" "$3"
	plan
	assert_eq "plan: a live feature with a $1 $2 question at $3" "$(f state) $(f warning)" "$4 "
done

# The product's own files hold only what names production.
g rm -rq spec/features
spec spec/vision.md '> Owner: @po' open blocking intent-approval
plan
assert_eq "plan: a product question stops only the gate it names" "$(f state)" "ready"
spec spec/PRODUCTIONIZATION.md '> Lifecycle: active-adoption' open blocking production-release
plan
assert_eq "plan: the productionization brief counts too" "$(f state) $(f detail)" \
	"question-open spec/PRODUCTIONIZATION.md Q-009 (open, owner security) Which retention applies?;"

# A product repo runs its own copy, with the parser beside it. One it cannot use stops both verbs.
copy() {
	OUT="$(cd "${R}" && PATH="${WORK}/bin:${PATH}" STEER_DEFAULT_BRANCH=main sh "${WORK}/copy/promote.sh" "$@" 2>/dev/null)"
	rc=$?
}
mkdir -p "${WORK}/copy"
cp "${S}/scripts/promote.sh" "${S}/scripts/spec-questions.sh" "${WORK}/copy/"
copy plan
assert_eq "plan: a product repo's copy finds the parser beside it" "$(f state)" "question-open"
rm "${WORK}/copy/spec-questions.sh"
copy plan
assert_has "plan: with no parser it stops" "${rc} $(f state) $(f detail)" "^2 unreadable the open questions: scripts/spec-questions.sh is missing"
printf 'steer_questions_parse() { return 2; }\n' >"${WORK}/copy/spec-questions.sh"
copy plan
assert_eq "plan: a spec it cannot parse stops it" "${rc} $(f state) $(f detail)" "2 unreadable the open questions of spec/PRODUCTIONIZATION.md"
copy cut --base "$(tip)"
assert_eq "cut: what plan cannot read, cut never releases" "${rc} $(f state)" "2 unreadable"
assert_eq "cut: and pushes nothing" "$(git -C "${O}" branch --list 'release/*')" ""
spec spec/PRODUCTIONIZATION.md '> Lifecycle: superseded' open blocking production-release
plan
assert_eq "plan: a superseded brief is history" "$(f state)" "ready"
cp "${S}/scripts/spec-questions.sh" "${WORK}/copy/spec-questions.sh"
cat >>"${WORK}/copy/spec-questions.sh" <<'EOF'
git() { case " $* " in *" ${FAIL_READ} "*) return 3 ;; *) command git "$@" ;; esac; }
EOF
for FAIL_READ in rev-list ls-tree\ -r; do
	export FAIL_READ
	copy cut --base "$(tip)"
	assert_eq "cut: a failed git ${FAIL_READ} inside the plan stops it" "${rc} $(f state)" "3 "
done
assert_eq "cut: and still pushes nothing" "$(git -C "${O}" branch --list 'release/*')" ""
g rm -rq spec

ODD="$(printf 'caf\351')"
spec "spec/features/$(printf '\303\251t\303\251')/intent.md" "> Status: live
> Owner: ${ODD}" open blocking implementation
OUT="$(LC_ALL=en_US.UTF-8 p plan)"
assert_eq "plan: an accented folder and an odd byte hide no question" "$(f state)" "question-open"
g rm -rq spec
mkdir -p "${R}/spec"
printf '# member\n' >"${R}/spec/PRODUCT.md"
land "docs: a polyrepo member"
plan
assert_has "plan: a member says where its questions are" "$(f state) $(f warning)" "^ready this product's specs live in its workspace repo"
g rm -rq spec
land "chore: drop the spec"

# A read that gates the cut fails closed; protection and ci only degrade to a warning.
: >"${GH}/fail-list"
OUT="$(p plan)"
assert_eq "plan: a failed PR list exits 2" "$?" "2"
assert_eq "plan: a failed PR list is unreadable, never 'none open'" "$(f state) $(f cut)" "unreadable no"
rm -f "${GH}/fail-list"
gh_set rules none
plan
assert_eq "plan: prod with no PR rule stops" "$(f state) $(f prod_review)" "prod-unprotected none"
plan --allow-unprotected
assert_eq "plan: --allow-unprotected plans past it" "$(f state) $(f prod_review)" "ready none"
gh_set rules 0
plan
assert_eq "plan: so does a PR rule that asks for no approval" "$(f state) $(f prod_review)" "prod-unprotected pr-only"
gh_set classic 1
plan
assert_eq "plan: unless classic protection asks for one" "$(f state) $(f prod_review)" "ready required"
rm -f "${GH}/classic"

# One dev: /steer:setup protect applies the PR rule with no approval, since nobody else could give it.
printf 'schema: 8\nprofile: solo # one dev\n' >"${R}/policy/branch-protection.yml"
land "chore: the solo profile"
plan
assert_eq "plan: solo ships with no approval" "$(f state) $(f cut)" "ready yes"
assert_has "plan: and says so" "$(f warning)" "no approval is required on the Release PR (profile: solo)"
assert_has "body: solo asks nobody to approve" "$(p body origin/main)" 'No approval is required (`profile: solo`)'
gh_set prod-prs "8 release/v0.0.1"
plan
assert_eq "plan: a solo release in QA waits for no approver" "$(f next)" "PR #8 is the release in QA: once it is tested, read it and merge it"
rm -f "${GH}/prod-prs"
gh_set rules none
plan
assert_eq "plan: solo still needs the PR rule" "$(f state)" "prod-unprotected"
rm -f "${GH}/rules"
g rm -q policy/branch-protection.yml
land "chore: back to the team profile"
: >"${GH}/fail-rules"
plan
assert_eq "plan: unreadable protection still plans" "$(f state) $(f prod_review)" "ready unknown"
assert_has "plan: and warns" "$(f warning)" "protect verify"
rm -f "${GH}/fail-rules"
gh_set ci failure
plan
assert_eq "plan: a red default branch stops" "$(f state)" "default-red"
gh_set ci in_progress
plan
assert_eq "plan: a running ci only warns" "$(f state)" "ready"
rm -f "${GH}/ci"

gh_set prod-prs "7 main"
plan
assert_eq "plan: a main -> prod PR stops" "$(f state) $(f pr)" "default-pr-open 7"
gh_set prod-prs "8 release/v0.0.1
9 release/v0.0.2"
plan
assert_eq "plan: two open releases stop" "$(f state)" "several-releases-open"
gh_set prod-prs "8 hotfix/3-crash"
plan
assert_eq "plan: an open hotfix PR is not a release" "$(f state)" "ready"
rm -f "${GH}/prod-prs"
gh_set main-prs "4 chore/release-0.0.1"
plan
assert_eq "plan: an old-flow cut PR stops" "$(f state) $(f pr)" "old-cut-pr-open 4"
rm -f "${GH}/main-prs"

g push -q origin main:manual-gate
g switch -q -c manual-gate
printf 'production_gate: manual\n' >"${R}/policy/delivery.yml"
g commit -qam "chore: manual gate"
g push -q origin manual-gate
g switch -q main
DEF=manual-gate
plan
DEF=main
assert_eq "plan: another production gate is not promote's" "$(f state) $(f gate)" "gate-not-pr manual"

# Below 1.0.0 a breaking change is a minor; 1.0.0 is asked for.
printf 'feat2\n' >>"${R}/src/app.ts"
frag Added dark-mode-toggle
land "feat!: drop the legacy flag"
plan
assert_eq "plan: a breaking commit below 1.0.0 is capped at minor" "$(f version) $(f bump)" "0.1.0 minor"
assert_has "plan: the reason names the cap" "$(f bump_reason)" "below 1.0.0"
plan --bump major
assert_eq "plan: --bump major asks for 1.0.0" "$(f version) $(f bump_reason)" "1.0.0 chosen at the cut"

# Features: approved and delivered goes live with the release; still building, or never approved, stays.
# `hidden` is set back during QA, `adopted` was live before any release.
feature() { # <id> <status> <issue>
	mkdir -p "${R}/spec/features/$1"
	printf '# %s feature\n\n> Status: %s\n> Tracker: #%s\n\n## Notes\n\n> Status: approved\n' "$1" "$2" "$3" >"${R}/spec/features/$1/intent.md"
}
mkdir -p "${R}/spec"
printf 'system: github\n' >"${R}/spec/tracker.md"
feature exports approved 12
feature building approved 13
feature unapproved draft 14
feature unread approved 15
feature adopted live 16
mkdir -p "${R}/spec/features/hidden"
printf '# hidden feature\n\n> Status: Approved\n> Tracker: #12\n' >"${R}/spec/features/hidden/intent.md"
land "docs: specs"
gh_set issue-12 1700000000
gh_set issue-13 0
gh_set issue-14 1700000000
plan
assert_eq "plan: names what goes live" "$(f state) $(f live)" "ready exports hidden"
assert_eq "plan: a feature whose issue it cannot read stays approved, aloud" "$(f warning)" "cannot tell whether this release ships unread; left at approved"
printf 'system: jira\n' >"${R}/spec/tracker.md"
land "docs: another tracker"
plan
assert_eq "plan: on another tracker it names every feature it cannot judge" "$(f live)/$(f warning)" \
	"/cannot tell whether this release ships building exports hidden unread; left at approved"
printf 'system: github\n' >"${R}/spec/tracker.md"
land "docs: back to github"

# cut: the refused push leaves nothing behind.
BASE="$(tip)"
printf '#!/bin/sh\nwhile read -r _ _ ref; do case "${ref}" in refs/heads/release/*) echo "Required status check \\"ci\\" is expected." >&2; exit 1 ;; esac; done\n' >"${O}/hooks/pre-receive"
chmod +x "${O}/hooks/pre-receive"
cut --base "${BASE}" --bump major
assert_eq "cut: a push refused for ci exits 1" "${rc} $(f state)" "1 push-refused-ci"
assert_eq "cut: and pushes no branch" "$(git -C "${O}" for-each-ref refs/heads/release | wc -l | tr -d ' ')" "0"
rm -f "${O}/hooks/pre-receive"

gh_set rules 0
cut --base "${BASE}" --bump major
assert_eq "cut: an unprotected prod stops the cut" "${rc} $(f state)" "1 prod-unprotected"
rm -f "${GH}/rules"

HEAD_BEFORE="$(g rev-parse HEAD) $(g status --porcelain | wc -l | tr -d ' ')"
cut --base "${BASE}" --bump major
assert_eq "cut: opens the Release PR" "${rc} $(f state) $(f branch)" "0 opened release/v1.0.0"
assert_eq "cut: the release branch is one commit on the pinned base" "$(git -C "${O}" rev-parse 'release/v1.0.0^')" "${BASE}"
assert_eq "cut: that commit is the changelog cut" \
	"$(git -C "${O}" ls-tree -r --name-only release/v1.0.0 .changes CHANGELOG.md | tr '\n' ' ')" \
	".changes/header.tpl.md .changes/unreleased/.gitkeep .changes/v1.0.0.md CHANGELOG.md "
spec_status() { git -C "${O}" show "$1:spec/features/$2/intent.md" | sed -n 's/^> Status: //p' | tr '\n' ' '; }
assert_eq "cut: marks the features it ships live, header only" "$(spec_status release/v1.0.0 exports)$(spec_status release/v1.0.0 hidden)" "live approved live "
assert_eq "cut: leaves the others" "$(spec_status release/v1.0.0 building)$(spec_status release/v1.0.0 unapproved)$(spec_status release/v1.0.0 unread)" \
	"approved approved draft approved approved approved "
assert_eq "cut: the default branch learns it at the merge-back" "$(spec_status main exports)" "approved approved "
assert_eq "cut: its message records the bump" "$(git -C "${O}" log -1 --format=%b release/v1.0.0)" "Bump: major, chosen at the cut"
assert_has "cut: the PR goes into prod from the release branch" "$(cat "${GH}/created")" "create --base prod --head release/v1.0.0 --title Release v1.0.0"
BODY="$(cat "${GH}/body")"
assert_has "body: carries the entries, wraps joined" "${BODY}" "Fixed: login-null-pointer.\*\* Wrapped onto a second line."
assert_has "body: says why the version" "${BODY}" "Version bump: major, chosen at the cut."
live_section() { printf '%s' "$1" | sed -n '/^### Features marked live/,/^### Commits/s/^- //p' | tr '\n' ';'; }
assert_eq "body: names what this cut marked live, and nothing that was" "$(live_section "${BODY}")" 'exports feature (`exports`);hidden feature (`hidden`);'
assert_has "body: lists the commits" "${BODY}" "feat!: drop the legacy flag"
assert_has "body: names the held environment" "${BODY}" 'The `non-prod` environment now runs `release/v1.0.0`'
assert_has "body: says the merge deploys production" "${BODY}" "Merging this PR deploys production"
assert_eq "cut: the caller's checkout is untouched" "$(g rev-parse HEAD) $(g status --porcelain | wc -l | tr -d ' ')" "${HEAD_BEFORE}"
assert_eq "cut: no worktree is left behind" "$(g worktree list | wc -l | tr -d ' ')" "1"

# A pushed branch whose PR never opened is resumed, not cut again.
plan
assert_eq "plan: a pushed release with no PR is unopened" "$(f state) $(f branch)" "release-unopened release/v1.0.0"
plan --bump minor
assert_eq "plan: a bump comes too late for it, and plan says so" "$(f state) $(f warning)" \
	"release-unopened release/v1.0.0 is already cut, so --bump minor changes nothing"
CUT1="$(git -C "${O}" rev-parse release/v1.0.0)"
# A Release PR someone closed is a decision, and the default branch has not moved here.
gh_set closed-prs "20 ${CUT1}
"
plan --bump minor
assert_eq "plan: a release whose PR was closed is abandoned" "$(f state) $(f branch) $(f pr)" "abandoned-release release/v1.0.0 20"
cut --base "${BASE}" --bump minor
assert_eq "cut: never reopens it at the old version" "${rc} $(f state)" "1 abandoned-release"
gh_set closed-prs "20 $(g commit-tree -p "${BASE}" -m "an earlier cut" "${BASE}^{tree}")
"
plan
assert_eq "plan: a PR closed on an earlier cut of that name is not this one's" "$(f state)" "release-unopened"
: >"${GH}/fail-closed"
plan
assert_eq "plan: closed PRs it cannot list stop it" "$(f state) $(f cut)" "unreadable no"
rm -f "${GH}/fail-closed" "${GH}/closed-prs"
: >"${GH}/fail-create"
cut --base "${BASE}"
assert_eq "cut: a PR that cannot open exits 2 and stays resumable" "${rc} $(f state)" "2 release-unopened"
rm -f "${GH}/fail-create"
cut --base "${BASE}"
assert_eq "cut: the next run opens it from the same commit" "${rc} $(f state) $(git -C "${O}" rev-parse release/v1.0.0)" "0 opened ${CUT1}"

gh_set prod-prs "21 release/v1.0.0"
plan
assert_eq "plan: an open Release PR is in QA" "$(f state) $(f pr) $(f contains_prod)" "release-in-qa 21 yes"
rm -f "${GH}/prod-prs"
g switch -q --detach origin/release/v1.0.0
g checkout -q origin/main -- spec/features/hidden/intent.md
g commit -qam "docs: exports ships, hidden stays behind its flag"
g push -q origin HEAD:release/v1.0.0
g switch -q main
g fetch -q origin
assert_eq "body: drops a feature set back on the release branch" "$(live_section "$(p body origin/release/v1.0.0)")" 'exports feature (`exports`);'

# After the merge: prod must come back to main before the next release.
g fetch -q origin
g switch -q -c prod origin/prod
g merge -q --no-ff --no-edit origin/release/v1.0.0
g push -q origin prod
g push -q origin --delete release/v1.0.0
g switch -q main
gh_set main-prs "22 merge-back/21-to-main"
plan
assert_eq "plan: prod not merged back stops, naming the merge-back PR" "$(f state) $(f pr)" "not-merged-back 22"
assert_has "plan: every stop says what a human does" "$(f next)" "merges prod back into main with a merge commit (PR #22)"
rm -f "${GH}/main-prs"
g merge -q --no-ff --no-edit prod
g push -q origin main
plan
assert_eq "plan: a merged-back release leaves nothing to promote" "$(f state) $(f fragments)" "nothing-to-promote 0"
assert_eq "merge-back: brings live to the default branch" "$(spec_status main exports)" "live approved "
cut --base "$(tip)"
assert_eq "cut: nothing to promote is not a failure" "${rc} $(f state)" "0 nothing-to-promote"

# From 1.0.0 on, a breaking fragment or commit is a major.
frag Fixed search-timeout
printf 'fix3\n' >>"${R}/src/app.ts"
land "fix: stop the search timing out"
plan
assert_eq "plan: a patch after 1.0.0" "$(f version) $(f bump)" "1.0.1 patch"
assert_eq "plan: a feature goes live once, and one set back by hand stays back" "$(f live)" ""
feature exports draft 12
land "docs: exports grows, so its scope is approved again"
feature exports approved 12
land "docs: approved"
plan
assert_eq "plan: a feature sent back through draft goes live again" "$(f live)" "exports"
printf 'api\n' >>"${R}/src/app.ts"
land "refactor: rename the vendor field" "BREAKING CHANGE: vendorId is now vendor_id."
plan
assert_eq "plan: a BREAKING CHANGE footer is a major" "$(f version) $(f bump)" "2.0.0 major"
assert_has "plan: the reason names the commit" "$(f bump_reason)" "refactor: rename the vendor field"
frag Breaking vendor-field-renamed
land "docs: record the rename"
plan
assert_eq "plan: a Breaking fragment is a major from the kinds" "$(f version) $(f bump_reason)" "2.0.0 from the changelog kinds"

# A version cut the old way on main is snapshotted, never cut twice.
g rm -q '.changes/unreleased/*.yaml'
printf '## 2.0.0\n\n- **Breaking: vendor-field-renamed.**\n' >"${R}/.changes/v2.0.0.md"
land "chore(release): v2.0.0"
OLD_CUT="$(tip)"
printf 'later\n' >>"${R}/src/app.ts"
land "chore: later work"
plan
assert_eq "plan: a version already on main wins" "$(f state) $(f version) $(f cut_commit)" "version-already-cut 2.0.0 ${OLD_CUT}"
spec "${INTENT}" '> Status: live' open blocking implementation
plan
assert_eq "plan: a question newer than that cut does not stop it" "$(f state)" "version-already-cut"
g rm -rq spec
land "chore: drop the spec"
cut --base "$(tip)"
assert_eq "cut: snapshots the commit that added it" "${rc} $(git -C "${O}" rev-parse release/v2.0.0)" "0 ${OLD_CUT}"

# The default branch moving on abandons nothing: only a closed PR does, or a branch promote never cut.
plan
assert_eq "plan: a release main has moved past still waits for its PR" "$(f state) $(f branch)" "release-unopened release/v2.0.0"
g push -q origin main:refs/heads/release/2.x
plan
assert_eq "plan: a release branch promote did not name is a dev's call" "$(f state) $(f branch)" "abandoned-release release/2.x"
cut --base "$(tip)"
assert_eq "cut: never cuts beside an abandoned release" "${rc} $(f state)" "1 abandoned-release"
g push -q origin --delete release/2.x

# dispatch: promote.yml cuts, so the App authors the Release PR and the dispatcher may approve it.
mkdir -p "${R}/.github/workflows"
cp "${PLUGIN}/templates/github/workflows/promote.yml" "${R}/.github/workflows/promote.yml"
land "ci: install the promote workflow"
plan
assert_eq "plan: an installed promote.yml is reported" "$(f workflow)" "yes"
g push -q origin --delete release/v2.0.0
OUT="$(GITHUB_ACTIONS='' p plan)"
assert_eq "plan: with the workflow, the next step is dispatch" "$(f state) $(f next)" "version-already-cut dispatch --base $(tip)"
OUT="$(GITHUB_ACTIONS=true p plan)"
assert_eq "plan: inside the workflow, it stays cut" "$(f next)" "cut --base $(tip)"
OUT="$(GITHUB_ACTIONS='' p plan --allow-unprotected)"
assert_eq "plan: --allow-unprotected keeps the cut in the session" "$(f next)" "cut --base $(tip) --allow-unprotected"
dispatch() {
	OUT="$(p dispatch "$@")"
	rc=$?
}
gh_set prod-prs "https://example.test/pull/30"
dispatch --base "$(tip)" --bump minor --no-version
assert_eq "dispatch: a green run reports its Release PR" "${rc} $(f state) $(f pr_url) $(f run_url)" \
	"0 opened https://example.test/pull/30 https://example.test/o/r/actions/runs/42"
assert_eq "dispatch: pins the base on the default branch's workflow" "$(cat "${GH}/dispatched")" \
	"workflow run promote.yml --ref main -f base=$(tip) -f bump=minor -f no_version=true"
: >"${GH}/run-red"
dispatch --base "$(tip)"
assert_eq "dispatch: a red run names its failed step" "${rc} $(f state) $(f failed_step)" \
	"1 workflow-failed Require the GitHub App"
rm -f "${GH}/run-red"
gh_set run-out "Created workflow_dispatch event for promote.yml at main"
dispatch --base "$(tip)"
assert_eq "dispatch: no run link leaves the run to the Actions tab" "${rc} $(f state)" "0 dispatched"
rm -f "${GH}/run-out"
: >"${GH}/fail-dispatch"
dispatch --base "$(tip)"
assert_eq "dispatch: a refused dispatch exits 2" "${rc} $(f state)" "2 dispatch-failed"
rm -f "${GH}/fail-dispatch" "${GH}/prod-prs"

finish
