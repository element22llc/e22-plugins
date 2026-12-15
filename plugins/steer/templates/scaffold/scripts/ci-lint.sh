#!/usr/bin/env sh
# steer - lint + format check for every detected stack. Invoked by `mise run ci:lint`.
set -eu

HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
# SCRIPTDIR keeps this resolvable no matter the cwd shellcheck is invoked from -
# a consumer repo lints these from its root and has no .shellcheckrc to lean on.
# shellcheck source-path=SCRIPTDIR
# shellcheck source=ci-lib.sh
. "${HERE}/ci-lib.sh"

ran=0

if steer_ci_has_node; then
	ran=1
	steer_ci_group 'biome ci .'
	biome ci .
	steer_ci_endgroup
elif git ls-files '*.js' '*.jsx' '*.cjs' '*.mjs' '*.ts' '*.tsx' '*.cts' '*.mts' | grep -q .; then
	ran=1
	if [ ! -f biome.json ] && [ ! -f biome.jsonc ]; then
		steer_ci_notice 'JavaScript or TypeScript is tracked outside a Node workspace and this stage does not lint it. Commit a root biome.json to lint it with Biome, or list a repo-owned lint task in the depends of ci:lint in mise.toml.'
	elif ! command -v biome >/dev/null 2>&1; then
		steer_ci_error 'A root biome.json is committed but biome is not installed. Add biome to [tools] in mise.toml.'
		exit 1
	else
		steer_ci_group 'biome ci .'
		biome ci .
		steer_ci_endgroup
	fi
fi

if steer_ci_has_python; then
	ran=1
	steer_ci_group 'ruff'
	ruff check .
	ruff format --check .
	steer_ci_endgroup
fi

if [ "${ran}" -eq 0 ]; then
	steer_ci_notice 'No Node or Python stack detected - no linter to run.'
fi
