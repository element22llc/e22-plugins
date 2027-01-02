#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# ---------------------------------------------------------------------------
# check-changes-requested.sh - an async SessionStart hook that asks gh for the
# session user's CHANGES_REQUESTED PRs and names /steer:work drive. Every case
# runs under a HERMETIC PATH (symlinked core utilities plus a stub gh), so
# nothing touches the network and "gh missing" holds on runners that ship gh in
# /usr/bin. The positive cases run under the same core, which proves the silent
# cases are silent for the reason they name.
# ---------------------------------------------------------------------------
CR_CORE="${WORK}/cr-core"
CR_GH="${WORK}/cr-gh"
CR_LOG="${WORK}/cr-gh.log"
mkdir -p "${CR_CORE}" "${CR_GH}"
for _t in sh cat sed grep head tr awk find sleep dirname cut id mktemp rm; do
	_p="$(command -v "${_t}")" && ln -s "${_p}" "${CR_CORE}/${_t}"
done
# The sleep is a child, not an exec: it outlives the cut-off, as the real gh
# behind a wrapper script would.
cat >"${CR_GH}/gh" <<'STUB'
#!/bin/sh
printf '%s|%s\n' "$(pwd -P)" "$*" >>"${GH_STUB_LOG}"
[ -n "${GH_STUB_SLEEP:-}" ] && sleep "${GH_STUB_SLEEP}"
[ -n "${GH_STUB_OUT:-}" ] && printf '%b' "${GH_STUB_OUT}"
exit "${GH_STUB_RC:-0}"
STUB
chmod +x "${CR_GH}/gh"
CR_PATH="${CR_GH}:${CR_CORE}"

cr_case() { # <name> [tracker-system] -> sets CR_REPO, empties the gh log
	CR_REPO="$(new_repo "$1")"
	managed_spine "${CR_REPO}"
	printf 'system: %s\n' "${2:-github}" >"${CR_REPO}/spec/tracker.md"
	: >"${CR_LOG}"
}
cr_run() { # [stub env assignments...] - session start on CR_REPO
	out="$(ENV="PATH=${CR_PATH} GH_STUB_LOG=${CR_LOG} $*" run_hook check-changes-requested.sh \
		"$(session_json_src "${CR_REPO}" cr startup)")"
}
cr_calls() { grep -c . "${CR_LOG}" 2>/dev/null || :; }

# --- registration ------------------------------------------------------------
_cr_reg="$(grep -B4 -A1 'check-changes-requested' "${HOOKS}/hooks.json")"
assert_has "changes-requested: registered async" "${_cr_reg}" '"async": true'
assert_has "changes-requested: only on startup and resume" "${_cr_reg}" '"matcher": "startup|resume",'

# --- reports -----------------------------------------------------------------
cr_case crPrint
cr_run 'GH_STUB_OUT=12\n15\n'
assert_has "changes-requested: answers in the async JSON shape" "${out}" \
	'^{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"[^"]*"}}$'
assert_eq "changes-requested: one line of output" "$(printf '%s\n' "${out}" | grep -c .)" "1"
assert_has "changes-requested: names /steer:work drive for all of them" "${out}" '/steer:work drive` for all'
assert_has "changes-requested: names resume for one of them" "${out}" '/steer:work resume #<number>` for one'
assert_has "changes-requested: counts the PRs" "${out}" 'has 2 open PR(s)'
assert_has "changes-requested: numbers the PRs" "${out}" '#12 #15\.'
assert_has "changes-requested: gh ran in the repo root" "$(cat "${CR_LOG}")" "^${CR_REPO}|"
assert_has "changes-requested: searches the change-requested review state" "$(cat "${CR_LOG}")" 'review:changes_requested'
assert_has "changes-requested: only the user's own PRs" "$(cat "${CR_LOG}")" '--author @me'

cr_run 'GH_STUB_OUT=1\n2\n3\n4\n5\n6\n7\n'
assert_has "changes-requested: long list keeps its count" "${out}" 'has 7 open PR(s)'
assert_has "changes-requested: long list is cut" "${out}" '#1 #2 #3 #4 #5 \.\.\.\.'

# OpenSpec repos keep the tracker under openspec/steer/ and are managed too.
cr_case crOpenspec
rm -rf "${CR_REPO}/spec"
mkdir -p "${CR_REPO}/openspec/specs" "${CR_REPO}/openspec/steer"
printf 'schema: spec-driven\n' >"${CR_REPO}/openspec/config.yaml"
printf 'system: github\n' >"${CR_REPO}/openspec/steer/tracker.md"
cr_run 'GH_STUB_OUT=31\n'
assert_has "changes-requested: OpenSpec repo reports" "${out}" '#31\.'

# --- gh gives no usable answer -----------------------------------------------
cr_case crSilent
cr_run 'GH_STUB_OUT='
assert_empty "changes-requested: none -> silent" "${out}"
cr_run 'GH_STUB_OUT=12\n' 'GH_STUB_RC=1'
assert_empty "changes-requested: gh failing (no auth, no network) -> silent" "${out}"
cr_run 'GH_STUB_OUT=error:\n12\n'
assert_empty "changes-requested: unexpected gh output -> silent" "${out}"
cr_run 'GH_STUB_OUT=12345678901234567890\n'
assert_empty "changes-requested: oversized number -> silent" "${out}"
_cr_t0="$(date +%s)"
mkdir -p "${WORK}/cr-tmp"
cr_run 'GH_STUB_SLEEP=30' "TMPDIR=${WORK}/cr-tmp"
_cr_elapsed=$(($(date +%s) - _cr_t0))
assert_empty "changes-requested: hung gh -> silent" "${out}"
[ "${_cr_elapsed}" -le 8 ] && ok || bad "changes-requested: hung gh cut off by the watchdog (took ${_cr_elapsed}s)"
assert_eq "changes-requested: hung gh leaves no temp file" "$(ls "${WORK}/cr-tmp")" ""

# --- never calls gh ----------------------------------------------------------
cr_case crGated
out="$(ENV="PATH=${CR_CORE}" run_hook check-changes-requested.sh "$(session_json_src "${CR_REPO}" cr startup)")"
assert_empty "changes-requested: gh missing -> silent" "${out}"
_cr_copilot="$(printf '{"session_id":"cr","cwd":"%s","hook_event_name":"SessionStart","timestamp":"2026-11-25T09:30:00Z"}' "${CR_REPO}")"
out="$(ENV="PATH=${CR_PATH} GH_STUB_LOG=${CR_LOG} GH_STUB_OUT=12\n" run_hook check-changes-requested.sh "${_cr_copilot}")"
assert_empty "changes-requested: Copilot host silent" "${out}"
assert_eq "changes-requested: Copilot host never calls gh" "$(cr_calls)" "0"
cr_case crJira jira
cr_run 'GH_STUB_OUT=12\n'
assert_empty "changes-requested: non-GitHub tracker silent" "${out}"
assert_eq "changes-requested: non-GitHub tracker never calls gh" "$(cr_calls)" "0"
cr_case crUnmanaged
rm -f "${CR_REPO}/spec/.version"
cr_run 'GH_STUB_OUT=12\n'
assert_empty "changes-requested: spine without .version silent" "${out}"
assert_eq "changes-requested: spine without .version never calls gh" "$(cr_calls)" "0"

finish
