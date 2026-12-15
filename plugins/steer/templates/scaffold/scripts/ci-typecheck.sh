#!/usr/bin/env sh
# steer - static type check for every detected stack. Invoked by `mise run ci:typecheck`.
# A Python stack with no configured type checker FAILS: green must mean types were checked.
set -eu

HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
# SCRIPTDIR keeps this resolvable no matter the cwd shellcheck is invoked from -
# a consumer repo lints these from its root and has no .shellcheckrc to lean on.
# shellcheck source-path=SCRIPTDIR
# shellcheck source=ci-lib.sh
. "${HERE}/ci-lib.sh"

# A checker counts when the repo names it: its own config file, a [tool.<name>]
# table, or a dependency in any non-ignored pyproject.toml / uv.lock.
python_declares() {
	name="$1"
	shift
	for f in "$@"; do
		if [ -f "${f}" ]; then
			return 0
		fi
	done
	git ls-files -co --exclude-standard -z '*pyproject.toml' '*uv.lock' |
		xargs -0 grep -qE "[\"'.]${name}([]\"'<>=!~ ;.[]|\$)" 2>/dev/null
}

# A path on mypy's command line overrides the targets its config names, and with
# neither it exits 2. mypy reads only the first of these files that configures it.
mypy_config_names_targets() {
	for f in mypy.ini .mypy.ini pyproject.toml setup.cfg; do
		[ -f "${f}" ] || continue
		if [ "${f}" = pyproject.toml ] && ! grep -qE '^\[+tool\.mypy[].]' "${f}"; then
			continue
		fi
		awk '
			/^\[/ { in_mypy = /^\[(tool\.)?mypy\]/; next }
			in_mypy && /^(files|packages|modules)[[:space:]]*[=:]/ { found = 1 }
			END { exit !found }
		' "${f}"
		return
	done
	return 1
}

ran=0

if steer_ci_has_node; then
	ran=1
	steer_ci_group 'pnpm run typecheck'
	pnpm run typecheck
	steer_ci_endgroup
fi

if steer_ci_has_python; then
	ran=1
	checked=0
	if python_declares mypy mypy.ini .mypy.ini; then
		checked=1
		steer_ci_group 'mypy'
		if mypy_config_names_targets; then
			uv run mypy
		else
			uv run mypy .
		fi
		steer_ci_endgroup
	fi
	if python_declares pyright pyrightconfig.json; then
		checked=1
		steer_ci_group 'pyright'
		uv run pyright
		steer_ci_endgroup
	fi
	if python_declares ty ty.toml; then
		checked=1
		steer_ci_group 'ty'
		uv run ty check
		steer_ci_endgroup
	fi
	if [ "${checked}" -eq 0 ]; then
		steer_ci_error 'Python project detected but no type checker is configured - a green CI would not mean types were checked. Add mypy, pyright or ty as a dev dependency (uv add --dev mypy) or commit its config file.'
		exit 1
	fi
fi

if [ "${ran}" -eq 0 ]; then
	steer_ci_notice 'No Node or Python stack detected - no type checker to run.'
fi
