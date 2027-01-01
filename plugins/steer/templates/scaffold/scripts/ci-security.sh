#!/usr/bin/env sh
# steer - security gate: committed secrets (gitleaks), HIGH/CRITICAL dependency CVEs (Trivy) and
# code findings (Semgrep).
# Invoked by `mise run ci:security`. Rationale: /steer:reference conventions -> "Security scanning".
set -eu

HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
# SCRIPTDIR keeps this resolvable no matter the cwd shellcheck is invoked from -
# a consumer repo lints these from its root and has no .shellcheckrc to lean on.
# shellcheck source-path=SCRIPTDIR
# shellcheck source=ci-lib.sh
. "${HERE}/ci-lib.sh"

# Commits, not the working tree: the git-ignored .env never fails a local run, and a secret
# committed then deleted is still caught. HEAD only - a bare run walks every fetched branch,
# so one unmerged branch would fail everyone's PR. --redact keeps the secret out of the log.
steer_ci_group 'gitleaks (committed secrets, HEAD history)'
gitleaks git --no-banner --redact --log-opts=HEAD .
steer_ci_endgroup

# Every lock and pip requirements file, nested ones too: the stack check alone misses a
# requirements.txt with no pyproject.toml and a nested app's lock with no root package.json.
# A file named for development stays out, like the dev dependencies of a uv or pnpm lock.
dev_name='(^|[^a-z])(dev|develop|development|local|tests?|testing|ci|docs?|lint|typing)[^a-z/][^/]*$'
deps="$(git -c core.fsmonitor=false -c core.quotePath=false ls-files --cached --others --exclude-standard |
	grep -E '(^|/)(([^/]*requirements[^/]*|requirements/[^/]+)\.(txt|lock)|(uv|poetry|pdm|Pipfile|yarn|bun)\.lock|bun\.lockb|pylock[^/]*\.toml|pnpm-lock\.yaml|(package-lock|npm-shrinkwrap)\.json)$' || :)"
dev="$(printf '%s\n' "${deps}" | grep -iE "${dev_name}" | tr '\n' ' ' || :)"
[ -z "${dev}" ] || steer_ci_notice "Development-only by name, not added to the dependency scan: ${dev}"
deps="$(printf '%s\n' "${deps}" | grep -viE "${dev_name}" || :)"
if ! steer_ci_has_node && ! steer_ci_has_python && [ -z "${deps}" ]; then
	steer_ci_notice 'No Node or Python stack detected - no dependencies or code to scan beyond secrets.'
	exit 0
fi

# Trivy passes over the two locks it has no parser for, which reads as a clean scan.
unread="$(printf '%s\n' "${deps}" | awk -F/ '{
	dir = substr($0, 1, length($0) - length($NF))
	if ($NF == "pdm.lock" || $NF == "bun.lockb") lock[dir] = $0; else read[dir] = 1
} END { for (dir in lock) if (!(dir in read)) print lock[dir] }')"
if [ -n "${unread}" ]; then
	printf '%s\n' "${unread}"
	steer_ci_error "Trivy cannot read the lock files listed above, so their dependencies would go unscanned. Commit a lock it reads beside each: 'pdm export -f pylock -o pylock.toml' for PDM, 'bun install --save-text-lockfile --frozen-lockfile --lockfile-only' for Bun."
	exit 1
fi

# --ignore-unfixed: the gate blocks on what the author can act on; a CVE with no
# fix yet stays visible as a Dependabot alert.
set -- fs --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1
# Trivy loads the YAML ignore file (with expired_at) only when named.
[ -f .trivyignore.yaml ] && set -- "$@" --ignorefile .trivyignore.yaml
# Trivy reads no .gitignore: skip each dir git ignores (installed deps, vendored tools). The skip
# list is comma-split globs, so a comma name stays scanned and glob characters are escaped. A
# skip list in a Trivy config or TRIVY_SKIP_DIRS would be replaced, not extended: keep a full scan.
if [ ! -f trivy.yaml ] && [ -z "${TRIVY_CONFIG:-}" ] && [ -z "${TRIVY_SKIP_DIRS:-}" ]; then
	ignored="$(git -c core.fsmonitor=false -c core.quotePath=false ls-files --others --ignored --exclude-standard --directory |
		git -c core.fsmonitor=false -c core.quotePath=false check-ignore --stdin | sed 's/[][*?{}]/\\&/g')"
	while IFS= read -r dir; do
		case "${dir}" in *,*) ;; ?*/) set -- "$@" --skip-dirs="${dir}" ;; esac
	done <<EOF
${ignored}
EOF
fi
# Trivy picks a file by its exact name: give it a pattern for each other one, such as
# requirements-prod.txt or requirements.lock. The flag replaces a repo's own pattern list, so a
# repo that has one keeps it. Each pattern is a comma-split regex, so a special byte becomes `.`
# and a run of them (an accent) `.+`.
if [ -z "${TRIVY_FILE_PATTERNS:-}" ] && ! grep -qs '^ *file-patterns:' "${TRIVY_CONFIG:-trivy.yaml}"; then
	patterns="$(printf '%s\n' "${deps}" | grep -E 'requirements|npm-shrinkwrap\.json$' | grep -vE '(^|/)requirements\.txt$' |
		LC_ALL=C sed -e 's/[^A-Za-z0-9/_-]/./g' -e 's/\.\.\.*/.+/g' -e 's/.*/pip:^&$/' -e '/npm-shrinkwrap.json\$$/s/^pip/npm/')"
	while IFS= read -r pattern; do
		[ -z "${pattern}" ] || set -- "$@" --file-patterns "${pattern}"
	done <<EOF
${patterns}
EOF
fi
steer_ci_group 'trivy fs (dependency CVEs, HIGH/CRITICAL)'
trivy "$@" .
steer_ci_endgroup

if ! steer_ci_has_node && ! steer_ci_has_python; then
	steer_ci_notice 'No Node or Python stack detected - no code to scan.'
	exit 0
fi

# Pinned here and run through uvx, not as a mise pipx tool: a pipx tool can demand a
# mise.lock format upgrade, which re-resolves every other tool in the lock. The two move
# together: the date bounds Semgrep's transitive deps to the 7-day cooldown.
STEER_SEMGREP_VERSION=1.190.0
STEER_SEMGREP_EXCLUDE_NEWER=2026-12-23

# Every Semgrep output format and error message can quote the matched source, and
# GitHub's masking misses a wrapped secret: only rule id, path and line reach the log.
# The rule id leads so a PR-controlled path cannot start a `::` workflow command.
# RUNNER_TEMP is wiped after every job, so a self-hosted runner keeps no copy.
findings="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/semgrep.XXXXXX")"
trap 'rm -f "${findings}"' EXIT
# dash skips the EXIT trap on a signal, which would leave the matches on disk.
trap 'exit 1' HUP INT TERM
steer_ci_group 'semgrep (code findings, ERROR = high)'
rc=0
uvx --exclude-newer "${STEER_SEMGREP_EXCLUDE_NEWER}" --from "semgrep==${STEER_SEMGREP_VERSION}" semgrep scan --config p/default --severity ERROR --error --metrics off --quiet --json --output "${findings}" >/dev/null 2>&1 || rc=$?
listed="$(grep -oE '"check_id":"[^"]*","path":"([^"\\]|\\.)*","start":[{]"line":[0-9]+' "${findings}" |
	sed 's/^"check_id":"\([^"]*\)","path":"\(.*\)","start":{"line":\([0-9]*\)$/\1 \2:\3/')"
[ -z "${listed}" ] || printf '%s\n' "${listed}"
# Count only: an error's path and message can quote the source. Each error object opens with code, then level.
errors="$(grep -oE '[{]"code":[0-9]+,"level":"' "${findings}" | wc -l | tr -d ' ')"
[ "${errors}" -eq 0 ] || steer_ci_notice "semgrep: ${errors} scan error(s) (syntax errors, timeouts): those files were partly or not scanned. Run 'uvx --exclude-newer ${STEER_SEMGREP_EXCLUDE_NEWER} --from semgrep==${STEER_SEMGREP_VERSION} semgrep scan --config p/default' locally to see them."
steer_ci_endgroup
# uvx exits 1 too when it cannot fetch the pin, so exit 1 alone does not mean findings.
if [ "${rc}" -eq 1 ] && [ -n "${listed}" ]; then
	steer_ci_error "Semgrep found ERROR-severity code findings, listed above as rule id and path:line. The log withholds the matched source: run 'uvx --exclude-newer ${STEER_SEMGREP_EXCLUDE_NEWER} --from semgrep==${STEER_SEMGREP_VERSION} semgrep scan --config p/default --severity ERROR' locally to see it. Fix each, or waive it with '# nosemgrep: <rule-id>' and a why-comment."
elif [ "${rc}" -ne 0 ]; then
	steer_ci_error "Semgrep failed (exit ${rc}) before finishing the scan. Its output is withheld because it can quote scanned source: run 'uvx --exclude-newer ${STEER_SEMGREP_EXCLUDE_NEWER} --from semgrep==${STEER_SEMGREP_VERSION} semgrep scan --config p/default' locally to see why."
fi
[ "${rc}" -eq 0 ] || exit "${rc}"
