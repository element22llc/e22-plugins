#!/usr/bin/env sh
# The whole check-bash-actions case again with a jq that cannot run, so the
# gates are also proven on the fallback decoder (#1179).
BIN="$(mktemp -d "${TMPDIR:-/tmp}/steer-hooktests-nojq.XXXXXX")"
trap 'rm -rf "${BIN}"' EXIT
printf '#!/bin/sh\nexit 1\n' >"${BIN}/jq"
chmod +x "${BIN}/jq"
PATH="${BIN}:${PATH}" sh "$(dirname -- "$0")/check-bash-actions.sh"
