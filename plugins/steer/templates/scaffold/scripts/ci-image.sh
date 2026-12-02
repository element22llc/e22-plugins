#!/usr/bin/env sh
# steer - container image check: build each image and scan it for HIGH/CRITICAL CVEs that have a
# fix (no push, no credentials). Invoked by `mise run ci:image`.
# Rationale: /steer:reference conventions -> "Security scanning".
set -eu

HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
# SCRIPTDIR keeps this resolvable no matter the cwd shellcheck is invoked from -
# a consumer repo lints these from its root and has no .shellcheckrc to lean on.
# shellcheck source-path=SCRIPTDIR
# shellcheck source=ci-lib.sh
. "${HERE}/ci-lib.sh"

dockerfiles="$(git ls-files 'apps/*/Dockerfile' 'Dockerfile')"
if [ -z "${dockerfiles}" ]; then
	steer_ci_notice 'No Dockerfile found (apps/*/Dockerfile or ./Dockerfile) - skipping image build. Add one when a deployable app exists (see /steer:build).'
	exit 0
fi

# The base image's OS packages and bundled tools are what ci:security's lockfile scan never sees.
# Trivy exits 1 on its own errors too, so findings get a code of their own.
FINDINGS=4
set -- --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code "${FINDINGS}"
[ -f .trivyignore.yaml ] && set -- "$@" --ignorefile .trivyignore.yaml

# Scanned by image ID, not a tag: a tag is machine-global, so a parallel worktree could swap it.
iid="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/image-id.XXXXXX")"
trap 'rm -f "${iid}"' EXIT
trap 'exit 1' HUP INT TERM

# Build context is the repo root so workspace deps + the lockfile are in scope.
printf '%s\n' "${dockerfiles}" | while IFS= read -r df; do
	[ -n "${df}" ] || continue
	case "${df}" in
	apps/*/Dockerfile)
		# APP=<app> makes CI authoritative over the Dockerfile's ARG default.
		app="$(basename "$(dirname "${df}")")"
		steer_ci_group "docker build -f ${df} --build-arg APP=${app} ."
		docker build --iidfile "${iid}" -f "${df}" --build-arg "APP=${app}" .
		;;
	*)
		steer_ci_group "docker build -f ${df} ."
		docker build --iidfile "${iid}" -f "${df}" .
		;;
	esac
	steer_ci_endgroup
	steer_ci_group "trivy image ${df} (HIGH/CRITICAL with a fix)"
	rc=0
	trivy image "$@" "$(cat "${iid}")" || rc=$?
	steer_ci_endgroup
	if [ "${rc}" -eq "${FINDINGS}" ]; then
		steer_ci_error "${df}: the image has HIGH/CRITICAL CVEs with a fix, listed above. Rebuild on a newer base, upgrade the package, or waive it in .trivyignore.yaml with a statement and an expired_at date."
		exit 1
	elif [ "${rc}" -ne 0 ]; then
		steer_ci_error "${df}: trivy failed (exit ${rc}) before finishing the scan - not a finding; see its output above."
		exit 1
	fi
done
