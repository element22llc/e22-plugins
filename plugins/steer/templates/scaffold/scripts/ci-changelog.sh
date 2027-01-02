#!/usr/bin/env sh
# steer - a change that ships must bring a changelog fragment.
# Rationale: /steer:reference conventions -> "Changelog".
# Deliberately delivery-mode-blind: in solo-trunk there is no PR, so this is the
# only thing between a trunk push and an unrecorded shipped change.
set -eu

HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
# SCRIPTDIR keeps this resolvable no matter the cwd shellcheck is invoked from -
# a consumer repo lints these from its root and has no .shellcheckrc to lean on.
# shellcheck source-path=SCRIPTDIR
# shellcheck source=ci-lib.sh
. "${HERE}/ci-lib.sh"

# Paths that ship nothing. Matched against each changed path with `case`.
is_exempt() {
	case "$1" in
	spec/* | openspec/* | docs/* | .github/* | .claude/* | .vscode/* | .changes/*) return 0 ;;
	tests/* | test/* | */tests/* | */test/*) return 0 ;;
	__tests__/* | */__tests__/* | __snapshots__/* | */__snapshots__/*) return 0 ;;
	# Colocated tests. Extensions are listed, not `*.spec.*`, so a shipping
	# `openapi.spec.yaml` still needs its entry.
	*.test.[cm][jt]s | *.test.[jt]s | *.test.[jt]sx) return 0 ;;
	*.spec.[cm][jt]s | *.spec.[jt]s | *.spec.[jt]sx) return 0 ;;
	test_*.py | */test_*.py | *_test.py | conftest.py | */conftest.py) return 0 ;;
	# The tooling steer installs and syncs, by name: a product's own scripts/ and policy/ may ship.
	mise.toml | mise.lock | .changie.yaml | .gitignore | .gitattributes | .worktreeinclude | .agents/*) return 0 ;;
	policy/versions.yml | policy/eol.yml | policy/branch-protection.yml | policy/delivery.yml) return 0 ;;
	policy/org.yml | policy/automation.yml) return 0 ;;
	scripts/ci-*.sh | scripts/changelog-new.mjs | scripts/docs-build.sh | scripts/docs-pdf.sh | scripts/docs-pdf/*) return 0 ;;
	scripts/promote.sh | scripts/release-target.sh | scripts/merge-back.sh) return 0 ;;
	scripts/scan-version-pins.sh | scripts/version-policy.sh | scripts/spec-questions.sh) return 0 ;;
	scripts/worktree-env.sh | scripts/compose-port-check.sh | scripts/ws.sh) return 0 ;;
	# Prose ships no behaviour, wherever it lives. A docs change that IS worth an
	# entry can still have one - this only says it is never *required*.
	*.md) return 0 ;;
	esac
	return 1
}

changie_reads() { # <dir> -> changie's complaint on stdout, and its exit status
	(cd "$1" && "${changie}" batch patch --dry-run >/dev/null) 2>&1
}

# changie stops at the first bad fragment and does not always name it, so read each one alone.
# Prints nothing when it fails with no fragment at all: the config or changie is at fault.
unreadable_fragments() {
	alone="$(mktemp -d)"
	mkdir -p "${alone}/.changes/unreleased"
	cp .changie.yaml "${alone}/.changie.yaml"
	if changie_reads "${alone}" >/dev/null; then
		for fragment in .changes/unreleased/*.yaml; do
			cp "${fragment}" "${alone}/.changes/unreleased/"
			why="$(changie_reads "${alone}")" ||
				printf '%s (%s)\n' "${fragment}" "$(printf '%s\n' "${why}" | sed -n "1s/^Error: \(unmarshaling change file '[^']*': \)\{0,1\}//p")"
			rm -f "${alone}/${fragment}"
		done
	fi
	rm -rf "${alone}"
}

# A property of the tree, not the diff, so it runs before the base fail-open:
# changie loads only *.yaml, and drops anything else at merge without a word (#707).
strays="$(find .changes/unreleased -type f ! -name '*.yaml' ! -name '.gitkeep' 2>/dev/null | sort | tr '\n' ' ')"
if [ -n "${strays}" ]; then
	steer_ci_error "Changelog fragment changie cannot read - it loads only *.yaml from .changes/unreleased/, so these would be dropped silently at merge. Recreate each with \`mise run changelog:new\`: ${strays}"
	exit 1
fi

# Also the tree: a PR that only edits a fragment is exempt below, and a fragment changie cannot
# parse blocks the next release (#1161).
if [ -f .changie.yaml ] && [ -n "$(find .changes/unreleased -name '*.yaml' 2>/dev/null | head -n 1)" ]; then
	changie="$(command -v changie 2>/dev/null || true)"
	# A mise shim resolves its version from the directory it runs in, and the probe runs elsewhere.
	case "${changie}" in
	"" | */shims/*) changie="$(mise which changie 2>/dev/null || printf changie)" ;;
	esac
	if ! error="$(changie_reads .)"; then
		unreadable="$(unreadable_fragments)"
		if [ -n "${unreadable}" ]; then
			steer_ci_error "changie cannot read these changelog fragments, so the next release would fail on them. Fix each file - inside a single-quoted body an apostrophe is doubled (''), and a \`body: |\` block needs no escaping: $(printf '%s' "${unreadable}" | tr '\n' ' ')"
			exit 1
		fi
		steer_ci_notice "Pending changelog fragments were not checked - changie failed without one at fault: $(printf '%s' "${error}" | head -n 1)"
	fi
fi

# Promotion carries changes already gated on their way into main, and the cut on its branch
# consumed their fragments. A hotfix never went through main, so it must bring its own cut.
# An installed ci.yml passes this step no head ref, but the runner sets GITHUB_HEAD_REF.
hotfix=''
if [ "${STEER_CI_EVENT:-}" = pull_request ] && [ "${STEER_CI_BASE_REF:-}" = prod ]; then
	case "${STEER_CI_HEAD_REF:-${GITHUB_HEAD_REF:-}}" in
	hotfix/?*) hotfix=yes ;;
	*)
		printf 'ci:changelog - promotion to prod; fragments were checked on main.\n'
		exit 0
		;;
	esac
fi

# A QA fix into a release branch repairs work this release's entries already describe.
case "${STEER_CI_BASE_REF:-}" in
release/*)
	[ "${STEER_CI_EVENT:-}" = pull_request ] && {
		printf 'ci:changelog - QA fix into %s; the release entries cover it.\n' "${STEER_CI_BASE_REF}"
		exit 0
	}
	;;
batch/*)
	[ "${STEER_CI_EVENT:-}" = pull_request ] && {
		printf 'ci:changelog - PR into %s; that branch brings the fragment in its own PR.\n' "${STEER_CI_BASE_REF}"
		exit 0
	}
	;;
esac

# A Dependabot bump adds no fragment and cannot take one: dependabot-auto-merge
# refuses a commit that is not Dependabot's, so requiring one would block every bump.
# Same guard as that job: author and pusher both Dependabot.
if [ "${STEER_CI_PR_AUTHOR:-}" = 'dependabot[bot]' ] && [ "${STEER_CI_ACTOR:-}" = 'dependabot[bot]' ]; then
	printf 'ci:changelog - Dependabot dependency bump; no fragment required.\n'
	exit 0
fi

if ! base="$(steer_ci_base)"; then
	steer_ci_notice 'No base ref to diff against - skipping the changelog gate (fail-open).'
	exit 0
fi

if [ ! -f .changie.yaml ]; then
	steer_ci_notice 'No .changie.yaml - repo has no changelog yet. Run /steer:setup sync to install it.'
	exit 0
fi

# Merged by a person, that bump comes back as a push with no PR author, so its commits' author decides.
if [ "${STEER_CI_EVENT:-}" = push ] &&
	[ "$(git log --no-merges --format=%an "${base}..HEAD" | sort -u)" = 'dependabot[bot]' ]; then
	printf 'ci:changelog - merged Dependabot dependency bump; no fragment required.\n'
	exit 0
fi

# A diff that adds a released version file carries a cut that consumed its
# fragments: the merge-back of a release or a hotfix, each cut on its own branch.
cut="$(git -c core.quotePath=false diff --diff-filter=A --name-only "${base}...HEAD" -- ':(glob).changes/*.md' 2>/dev/null ||
	git -c core.quotePath=false diff --diff-filter=A --name-only "${base}" HEAD -- ':(glob).changes/*.md')"
if [ -n "${cut}" ]; then
	printf 'ci:changelog - carries a release cut (%s); its fragments were consumed.\n' "$(printf '%s' "${cut}" | tr '\n' ' ')"
	exit 0
fi

# A merge-back: every commit it brings is already on prod, whose release covers it. A conflict
# resolved by merging the target in adds only merge commits; a commit of its own still counts.
if git rev-parse --verify --quiet origin/prod >/dev/null 2>&1 &&
	[ -n "$(git rev-list --no-merges "${base}..HEAD" 2>/dev/null | head -n 1)" ] &&
	[ -z "$(git rev-list --no-merges "${base}..HEAD" --not origin/prod 2>/dev/null | head -n 1)" ]; then
	printf 'ci:changelog - merge-back of what prod ships; its release covers it.\n'
	exit 0
fi

changed="$(git -c core.quotePath=false diff --name-only "${base}...HEAD" 2>/dev/null || git -c core.quotePath=false diff --name-only "${base}" HEAD)"

shipping=''
while IFS= read -r path; do
	[ -n "${path}" ] || continue
	is_exempt "${path}" || shipping="${shipping}${path}
"
done <<EOF
${changed}
EOF

if [ -z "${shipping}" ]; then
	printf 'ci:changelog - no shipping paths changed; no fragment required.\n'
	exit 0
fi

if [ -n "${hotfix}" ]; then
	steer_ci_error "A hotfix into prod ships on merge, so it carries its own release. Add the fragment (\`mise run changelog:new\`), then run \`changie batch patch && changie merge\` on this branch and commit the result. Changed:$(printf '%s' "${shipping}" | cut -c1-300)"
	exit 1
fi

added="$(git -c core.quotePath=false diff --diff-filter=A --name-only "${base}...HEAD" -- '.changes/unreleased/*.yaml' 2>/dev/null ||
	git -c core.quotePath=false diff --diff-filter=A --name-only "${base}" HEAD -- '.changes/unreleased/*.yaml')"

if [ -n "${added}" ]; then
	printf 'ci:changelog - fragment present.\n'
	exit 0
fi

steer_ci_error "Shipping code changed but no changelog fragment was added under .changes/unreleased/. Run \`mise run changelog:new\`. Changed:$(printf '%s' "${shipping}" | cut -c1-300)"
exit 1
