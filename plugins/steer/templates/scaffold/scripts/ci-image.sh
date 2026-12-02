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
set -- --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1
[ -f .trivyignore.yaml ] && set -- "$@" --ignorefile .trivyignore.yaml

# Build context is the repo root so workspace deps + the lockfile are in scope.
printf '%s\n' "${dockerfiles}" | while IFS= read -r df; do
	[ -n "${df}" ] || continue
	case "${df}" in
	apps/*/Dockerfile)
		# APP=<app> makes CI authoritative over the Dockerfile's ARG default.
		app="$(basename "$(dirname "${df}")")"
		image="steer-ci-image:${app}"
		steer_ci_group "docker build -f ${df} --build-arg APP=${app} ."
		docker build -t "${image}" -f "${df}" --build-arg "APP=${app}" .
		;;
	*)
		image=steer-ci-image:root
		steer_ci_group "docker build -f ${df} ."
		docker build -t "${image}" -f "${df}" .
		;;
	esac
	steer_ci_endgroup
	steer_ci_group "trivy image ${image} (HIGH/CRITICAL with a fix)"
	if ! trivy image "$@" "${image}"; then
		steer_ci_endgroup
		steer_ci_error "${df}: the image has HIGH/CRITICAL CVEs with a fix, listed above. Rebuild on a newer base, upgrade the package, or waive it in .trivyignore.yaml with a statement and an expired_at date."
		exit 1
	fi
	steer_ci_endgroup
done
