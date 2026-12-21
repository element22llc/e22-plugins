#!/usr/bin/env sh
# steer - builds the app guide into build/help as static in-app help, or `serve`s a preview.
# Rationale: the steer plugin's templates/reference/TRACEABILITY.md section 4.
# The Dockerfile's docs stage runs this script too, so the pin below is the only one.
set -eu

STEER_ZENSICAL_VERSION=0.1.6

case "${1:-build}" in
build) set -- build --strict ;;
serve) set -- serve ;;
*)
	printf 'usage: sh scripts/docs-build.sh [build|serve]\n' >&2
	exit 2
	;;
esac
exec uvx --from "zensical==${STEER_ZENSICAL_VERSION}" zensical "$@" --config-file zensical.toml
