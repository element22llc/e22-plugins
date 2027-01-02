#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# ci-iac: a mise shim satisfies `command -v tofu` with no root pin, then errors
# when run - the gate must skip on a tofu that does not resolve, not fail (#657).
CI="${WORK}/ciiac"
mkdir -p "${CI}/scripts" "${CI}/bin"
cp "${PLUGIN}/templates/scaffold/scripts/ci-lib.sh" "${PLUGIN}/templates/scaffold/scripts/ci-iac.sh" "${CI}/scripts/"
(cd "${CI}" && git init -q && : >main.tf && git add main.tf)
printf '#!/bin/sh
echo "mise ERROR No version is set for shim: tofu" >&2
exit 1
' >"${CI}/bin/tofu"
chmod +x "${CI}/bin/tofu"
out="$(cd "${CI}" && PATH="${CI}/bin:${PATH}" sh scripts/ci-iac.sh 2>&1)"
assert_eq "ci-iac: unpinned tofu shim skips" "$?" "0"
case "${out}" in *"Skipping the root format check"*) ok ;; *) bad "ci-iac: unpinned shim takes the skip branch (got '${out}')" ;; esac
printf '#!/bin/sh
echo "tofu $*"
' >"${CI}/bin/tofu"
out="$(cd "${CI}" && PATH="${CI}/bin:${PATH}" sh scripts/ci-iac.sh 2>&1)"
case "${out}" in *"tofu fmt -check"*) ok ;; *) bad "ci-iac: resolvable tofu runs fmt (got '${out}')" ;; esac

# ci-iac: one yamllint config is enough to run yamllint.
AN="${WORK}/ciiac-ansible"
mkdir -p "${AN}/scripts" "${AN}/bin"
cp "${PLUGIN}/templates/scaffold/scripts/ci-lib.sh" "${PLUGIN}/templates/scaffold/scripts/ci-iac.sh" "${AN}/scripts/"
(cd "${AN}" && git init -q && : >ansible.cfg)
printf '#!/bin/sh
case "$*" in *--list-files*) echo ./.yamllint.yml ;; *) echo "uvx $*" ;; esac
' >"${AN}/bin/uvx"
chmod +x "${AN}/bin/uvx"
out="$(cd "${AN}" && PATH="${AN}/bin:${PATH}" sh scripts/ci-iac.sh 2>&1)"
case "${out}" in *"uvx yamllint"*) bad "ci-iac: no yamllint config skips yamllint (got '${out}')" ;; *"uvx ansible-lint"*) ok ;; *) bad "ci-iac: ansible-lint runs (got '${out}')" ;; esac
: >"${AN}/.yamllint.yml"
out="$(cd "${AN}" && PATH="${AN}/bin:${PATH}" sh scripts/ci-iac.sh 2>&1)"
case "${out}" in *"uvx yamllint"*) ok ;; *) bad "ci-iac: a lone .yamllint.yml runs yamllint (got '${out}')" ;; esac

# ci-changelog: colocated tests ship nothing, so a test-only PR needs no fragment (#661).
CC="${WORK}/cichangelog"
mkdir -p "${CC}/scripts" "${CC}/src"
cp "${PLUGIN}/templates/scaffold/scripts/ci-lib.sh" "${PLUGIN}/templates/scaffold/scripts/ci-changelog.sh" "${CC}/scripts/"
(cd "${CC}" && git init -q && : >.changie.yaml && git add . && git -c user.name=t -c user.email=t@t commit -qm base)
ci_changelog() { # <path>... -> rc of the gate on a commit adding those paths
	(cd "${CC}" && git checkout -q -B probe "$(git rev-list --max-parents=0 HEAD)" &&
		for p in "$@"; do mkdir -p "$(dirname "$p")" && : >"$p"; done &&
		git add -A && git -c user.name=t -c user.email=t@t commit -qm probe)
	(cd "${CC}" && STEER_CI_BASE=probe~1 sh scripts/ci-changelog.sh >/dev/null 2>&1)
	rc=$?
}
ci_changelog src/foo.test.ts src/foo.test.tsx src/bar.spec.ts src/x.int.test.mjs src/__tests__/a.ts src/test_a.py
assert_eq "ci-changelog: colocated tests need no fragment" "${rc}" "0"
ci_changelog src/foo.ts src/foo.test.ts
assert_eq "ci-changelog: source beside its test still needs one" "${rc}" "1"
ci_changelog api/openapi.spec.yaml
assert_eq "ci-changelog: a non-test *.spec.* file still needs one" "${rc}" "1"
# changie loads only *.yaml: anything else is dropped at merge, so it never counts (#707).
ci_changelog src/foo.ts .changes/unreleased/fixed-a.yaml
assert_eq "ci-changelog: a .yaml fragment satisfies it" "${rc}" "0"
# What steer installs needs no fragment: every scripts/ and policy/ row of the install map, by name.
installed="$(sed -nE 's#^\| `[^`]*` \| `((scripts|policy)/[^`]*)` \|.*#\1#p' "${PLUGIN}/templates/scaffold/MANIFEST.md")"
assert_eq "ci-changelog: the install map names files of both folders" \
	"$(printf '%s\n' "${installed}" | grep -cE '^(scripts/(promote|ws)\.sh|policy/(org|delivery)\.yml)$')" "4"
(cd "${CC}" && git checkout -q -B probe "$(git rev-list --max-parents=0 HEAD)" &&
	for p in ${installed} policy/automation.yml mise.toml mise.lock .gitignore .gitattributes .worktreeinclude \
		.agents/skills/steer-work/SKILL.md \
		scripts/import-tenants.sh policy/pricing.yml apps/web/mise.toml compose.yaml; do
		mkdir -p "$(dirname "$p")" && printf '# x\n' >>"$p"
	done && git add -A && git -c user.name=t -c user.email=t@t commit -qm probe)
out="$(cd "${CC}" && STEER_CI_BASE=probe~1 sh scripts/ci-changelog.sh 2>&1)"
assert_eq "ci-changelog: beside all of them, only the product's own files need a fragment" \
	"$(printf '%s\n' "${out}" | sed 's/^::error::.*Changed://' | tr '\n' ' ')" \
	"apps/web/mise.toml compose.yaml policy/pricing.yml scripts/import-tenants.sh "
# A hotfix merge-back carries the patch cut made on prod, which consumed its fragment.
ci_changelog src/foo.ts .changes/v1.2.1.md
assert_eq "ci-changelog: a merged-back release cut needs no new fragment" "${rc}" "0"
ci_changelog src/foo.ts .changes/unreleased/fixed-a.md
assert_eq "ci-changelog: a .md 'fragment' fails" "${rc}" "1"
ci_changelog src/foo.ts .changes/unreleased/fixed-a.yaml .changes/unreleased/fixed-b.yml
assert_eq "ci-changelog: a stray .yml beside a real fragment fails" "${rc}" "1"
(cd "${CC}" && STEER_CI_BASE=nope sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: a stray fails even with no base" "$?" "1"
# PR base resolves locally, with no reachable origin: merge-ref parent, then base SHA (#707).
(cd "${CC}" && git checkout -q -B pr "$(git rev-list --max-parents=0 HEAD)" && mkdir -p src && : >src/pr.ts &&
	git add -A && git -c user.name=t -c user.email=t@t commit -qm pr &&
	git checkout -q -B merge "$(git rev-list --max-parents=0 HEAD)" &&
	git -c user.name=t -c user.email=t@t merge -q --no-ff --no-edit pr)
head_sha="$(cd "${CC}" && git rev-parse pr)"
base_sha="$(cd "${CC}" && git rev-list --max-parents=0 HEAD)"
(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=main STEER_CI_HEAD_SHA="${head_sha}" sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: PR base from the merge ref's first parent" "$?" "1"
(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=main STEER_CI_HEAD_SHA=deadbeef STEER_CI_BASE_SHA="${base_sha}" sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: wrong head SHA falls through to the base SHA" "$?" "1"
(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=main sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: nothing resolvable still fails open" "$?" "0"
out="$(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=main sh scripts/ci-changelog.sh 2>&1)"
assert_has "ci-changelog: and warns with the checkout fix" "${out}" "::warning::Cannot resolve the PR base main.*fetch-depth: 0"
# A ci.yml passing neither SHA uses the checkout's own origin/<base>; origin is unreachable here (#1206).
(cd "${CC}" && git update-ref refs/remotes/origin/main "${base_sha}" &&
	STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=main sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: PR base from the checked-out origin branch, no fetch" "$?" "1"
(cd "${CC}" && git update-ref -d refs/remotes/origin/main)
# CI runs on every base: a batch's unit PRs leave the fragment to the batch PR, a stacked PR brings its own.
pr_into() { # <base-ref> -> rc of the gate on a PR shipping src/pr.ts into it
	(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF="$1" STEER_CI_BASE_SHA="${base_sha}" sh scripts/ci-changelog.sh >/dev/null 2>&1)
	rc=$?
}
pr_into batch/fixes
assert_eq "ci-changelog: a unit PR into a batch branch needs no fragment" "${rc}" "0"
pr_into issue/12-parent
assert_eq "ci-changelog: a stacked PR needs its own fragment" "${rc}" "1"
# Promotion: the cut already consumed the fragments, so main -> prod adds none.
(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=prod STEER_CI_BASE_SHA="${base_sha}" sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: a promotion PR to prod needs no new fragment" "$?" "0"
# A hotfix never went through main, so into prod it brings its own cut.
hotfix_pr() { # -> out, rc of the gate on the probe commit as a hotfix PR into prod
	out="$(cd "${CC}" && STEER_CI_EVENT=pull_request STEER_CI_BASE_REF=prod STEER_CI_BASE_SHA="${base_sha}" GITHUB_HEAD_REF=hotfix/7-crash sh scripts/ci-changelog.sh 2>&1)"
	rc=$?
}
ci_changelog src/hot.ts
hotfix_pr
assert_eq "ci-changelog: a hotfix into prod with no release cut fails" "${rc}" "1"
assert_has "ci-changelog: and says how to cut it" "${out}" "changie batch patch && changie merge"
ci_changelog src/hot.ts .changes/unreleased/fixed-hot.yaml
hotfix_pr
assert_eq "ci-changelog: a hotfix whose fragment is not cut fails" "${rc}" "1"
ci_changelog src/hot.ts .changes/v1.0.1.md
hotfix_pr
assert_eq "ci-changelog: a hotfix carrying its cut passes" "${rc}" "0"
ci_changelog docs/runbook.md
hotfix_pr
assert_eq "ci-changelog: a hotfix that ships nothing needs no cut" "${rc}" "0"
# A force-push leaves `before` unreachable: fail open, never exit 128.
(cd "${CC}" && STEER_CI_EVENT=push STEER_CI_BEFORE=1111111111111111111111111111111111111111 sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: an unreachable push base fails open" "$?" "0"

# ci-changelog: git quotes non-ASCII paths unless told not to, which broke the
# exempt-path match; a Dependabot PR is exempt (auto-merge refuses a human commit).
ci_changelog "spec/sources/$(printf 'r\303\251sum\303\251').pdf" "docs/$(printf '\303\251t\303\251').md"
assert_eq "ci-changelog: exempt paths with accented names need no fragment" "${rc}" "0"
ci_changelog openspec/changes/add-export/.openspec.yaml openspec/changes/add-export/proposal.md
assert_eq "ci-changelog: an OpenSpec change proposal needs no fragment" "${rc}" "0"
ci_changelog package.json
assert_eq "ci-changelog: a dependency bump by a human still needs one" "${rc}" "1"
(cd "${CC}" && STEER_CI_BASE=probe~1 STEER_CI_PR_AUTHOR='dependabot[bot]' STEER_CI_ACTOR='dependabot[bot]' sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: a Dependabot PR needs no fragment" "$?" "0"
(cd "${CC}" && STEER_CI_BASE=probe~1 STEER_CI_PR_AUTHOR='dependabot[bot]' STEER_CI_ACTOR=someone sh scripts/ci-changelog.sh >/dev/null 2>&1)
assert_eq "ci-changelog: a human push onto a Dependabot PR still needs one" "$?" "1"

# Merged by a person, the bump is a push with no PR author: a merge commit, or a squash that keeps its author.
pushed() { # -> rc of the gate on a push that moved the branch from base_sha to HEAD
	(cd "${CC}" && STEER_CI_EVENT=push STEER_CI_BEFORE="${base_sha}" STEER_CI_ACTOR=someone sh scripts/ci-changelog.sh >/dev/null 2>&1)
	rc=$?
}
(cd "${CC}" && git checkout -q -B bump "${base_sha}" && : >package.json && git add -A &&
	git -c user.name='dependabot[bot]' -c user.email=d@d commit -qm bump)
pushed
assert_eq "ci-changelog: a squash-merged Dependabot bump passes on main" "${rc}" "0"
(cd "${CC}" && git checkout -q -B trunk "${base_sha}" && git -c user.name=t -c user.email=t@t merge -q --no-ff --no-edit bump)
pushed
assert_eq "ci-changelog: a Dependabot bump merged by merge commit passes on main" "${rc}" "0"
(cd "${CC}" && mkdir -p src && : >src/own.ts && git add -A && git -c user.name=t -c user.email=t@t commit -qm own)
pushed
assert_eq "ci-changelog: a person's commit pushed with the bump still needs one" "${rc}" "1"

# A pending fragment changie cannot read fails the gate and is named (#1161).
CF="${WORK}/cifragment"
mkdir -p "${CF}/scripts" "${CF}/.changes/unreleased"
cp "${CC}/scripts/"*.sh "${CF}/scripts/"
cp "${PLUGIN}/templates/scaffold/changie.yaml" "${CF}/.changie.yaml"
cf_frag() { # <slug> <kind> <body, as YAML>
	printf 'kind: %s\nbody: %s\ntime: 2026-01-01T00:00:00Z\ncustom:\n    Slug: %s\n' "$2" "$3" "$1" >"${CF}/.changes/unreleased/$1.yaml"
}
cf_commit() { (cd "${CF}" && git add -A && git -c user.name=t -c user.email=t@t commit -qm x); }
cf_gate() { # [<base>] -> out, rc
	out="$(cd "${CF}" && STEER_CI_BASE="${1:-HEAD~1}" sh scripts/ci-changelog.sh 2>&1)"
	rc=$?
}
(cd "${CF}" && git init -q)
cf_frag good Fixed "'- **Fixed: the provider''s message.**'"
cf_commit
: >"${CF}/app.ts"
cf_frag second Added "'- **Added: a thing.**'"
cf_commit
cf_gate
assert_eq "ci-changelog: readable fragments pass" "${rc} ${out}" "0 ci:changelog - fragment present."
cf_frag good Fixed "'- **Fixed: the provider's message.**'"
cf_commit
cf_gate
assert_eq "ci-changelog: an edit that breaks a fragment fails" "${rc}" "1"
assert_has "ci-changelog: and names it with changie's reason" "${out}" "unreleased/good.yaml (yaml: "
assert_eq "ci-changelog: never a readable neighbour" "$(printf '%s' "${out}" | grep -c second.yaml)" "0"
cf_gate nope
assert_eq "ci-changelog: an unreadable fragment fails even with no base" "${rc}" "1"
cf_frag third Bogus x
cf_gate
assert_has "ci-changelog: every unreadable fragment is named at once" "${out}" "good.yaml .*third.yaml (kind not found"
rm -f "${CF}/.changes/unreleased/good.yaml" "${CF}/.changes/unreleased/third.yaml"
printf 'projects:\n  - label: Web\n    key: web\n    changelog: web.md\n' >>"${CF}/.changie.yaml"
cf_gate
assert_eq "ci-changelog: a config changie refuses blames no fragment" "${rc}" "0"
assert_has "ci-changelog: and says the fragments went unchecked" "${out}" "::notice::Pending changelog fragments were not checked"

# ci-coverage: per-package lcov paths reach diff-cover rebased onto the package.
CV="${WORK}/cicoverage"
mkdir -p "${CV}/scripts" "${CV}/bin" "${CV}/apps/web/coverage" "${CV}/coverage"
cp "${PLUGIN}/templates/scaffold/scripts/ci-lib.sh" "${PLUGIN}/templates/scaffold/scripts/ci-coverage.sh" "${CV}/scripts/"
(cd "${CV}" && git init -q && : >a && git add a && git -c user.name=t -c user.email=t@t commit -qm base)
printf 'SF:src/a.ts\nDA:1,0\nend_of_record\nSF:./src/b.ts\nend_of_record\nSF:apps/web/src/c.ts\nend_of_record\nSF:/abs/d.ts\nend_of_record\n' >"${CV}/apps/web/coverage/lcov.info"
printf 'SF:lib/root.ts\nend_of_record\n' >"${CV}/coverage/lcov.info"
printf '#!/bin/sh\nfor a in "$@"; do case "$a" in *.info) grep "^SF:" "$a" ;; esac; done\n' >"${CV}/bin/uvx"
chmod +x "${CV}/bin/uvx"
out="$(cd "${CV}" && PATH="${CV}/bin:${PATH}" STEER_CI_BASE=HEAD sh scripts/ci-coverage.sh 2>&1)"
assert_eq "ci-coverage: package lcov paths rebased, root and absolute ones kept" \
	"$(printf '%s' "${out}" | grep '^SF:' | sort | tr '\n' ' ')" \
	"SF:/abs/d.ts SF:apps/web/src/a.ts SF:apps/web/src/b.ts SF:apps/web/src/c.ts SF:lib/root.ts "

# changelog:new: argv reaches changie verbatim, no shell in between (#671).
if command -v node >/dev/null 2>&1; then
	CN="${WORK}/changelognew"
	mkdir -p "${CN}/bin"
	printf '#!/bin/sh\nfor a in "$@"; do printf "[%%s]" "$a"; done\n' >"${CN}/bin/changie"
	chmod +x "${CN}/bin/changie"
	out="$(PATH="${CN}/bin:${PATH}" KIND=Fixed SLUG=a-b BODY="it's \"q\" & <x> | y" node "${PLUGIN}/templates/scaffold/scripts/changelog-new.mjs" 2>&1)"
	assert_eq "changelog:new: argv passed verbatim" "${out}" "[new][-k][Fixed][-m][Slug=a-b][-b][it's \"q\" & <x> | y]"
	out="$(env -u KIND -u SLUG BODY=x node "${PLUGIN}/templates/scaffold/scripts/changelog-new.mjs" 2>&1)"
	assert_eq "changelog:new: missing vars exit 1" "$?" "1"
	case "${out}" in *"pass --kind"*"pass --slug"*) ok ;; *) bad "changelog:new: one hint per missing var (got '${out}')" ;; esac
	# --kind/--slug/--body reach the script as mise's usage_* vars and win over the env fallback.
	out="$(PATH="${CN}/bin:${PATH}" KIND=Added usage_kind=Fixed usage_slug=c-d usage_body=z node "${PLUGIN}/templates/scaffold/scripts/changelog-new.mjs" 2>&1)"
	assert_eq "changelog:new: usage flags passed through" "${out}" "[new][-k][Fixed][-m][Slug=c-d][-b][z]"
fi

finish

# steer_ci_actions_lock: CI verifies provenance online, a laptop checks coverage offline
# when the extension is installed, and a repo without workflows never calls gh.
AL="${WORK}/cilock"
mkdir -p "${AL}/scripts" "${AL}/bin"
cp "${PLUGIN}/templates/scaffold/scripts/ci-lib.sh" "${AL}/scripts/"
printf '#!/bin/sh
echo "$*" >>"${AL_LOG}"
case "$*" in
"actions-lock --help") [ -n "${AL_HAS_EXT:-}" ] ;;
"extension install"*) exit 0 ;;
"actions-lock --verify"*) exit "${AL_RC:-0}" ;;
*) exit 9 ;;
esac
' >"${AL}/bin/gh"
chmod +x "${AL}/bin/gh"
AL_LOG="${AL}/gh.log"
AL_VER="$(sed -n 's/^STEER_ACTIONS_LOCK_VERSION=//p' "${AL}/scripts/ci-lib.sh")"
export AL_LOG
actions_lock() { # [VAR=value...] -> rc, out, calls
	: >"${AL_LOG}"
	out="$(cd "${AL}" && env PATH="${AL}/bin:${PATH}" "$@" sh -c '. scripts/ci-lib.sh; steer_ci_actions_lock' 2>&1)"
	rc=$?
	calls="$(tr '\n' '|' <"${AL_LOG}")"
}
actions_lock STEER_CI_ACTIONS_LOCK=verify
assert_eq "actions-lock: no workflows passes" "${rc}" "0"
assert_eq "actions-lock: no workflows never calls gh" "${calls}" ""
mkdir -p "${AL}/.github/workflows" && : >"${AL}/.github/workflows/ci.yml"
actions_lock STEER_CI_ACTIONS_LOCK=verify
assert_eq "actions-lock: CI passes on a current lock" "${rc}" "0"
assert_eq "actions-lock: CI installs the pinned extension, then verifies online" "${calls}" "actions-lock --help|extension install github/gh-actions-lock --pin ${AL_VER}|actions-lock --verify|"
actions_lock STEER_CI_ACTIONS_LOCK=verify AL_HAS_EXT=1 AL_RC=1
assert_eq "actions-lock: a stale lock fails CI" "${rc}" "1"
case "${out}" in *"Run 'gh actions-lock'"*) ok ;; *) bad "actions-lock: failure says how to fix it (got '${out}')" ;; esac
actions_lock AL_HAS_EXT=1
assert_eq "actions-lock: locally an installed extension checks offline" "${calls}" "actions-lock --help|actions-lock --verify-local|"
actions_lock
assert_eq "actions-lock: locally without the extension passes" "${rc}" "0"
case "${out}" in *"CI alone checks the actions lockfile"*) ok ;; *) bad "actions-lock: missing extension is a notice (got '${out}')" ;; esac
