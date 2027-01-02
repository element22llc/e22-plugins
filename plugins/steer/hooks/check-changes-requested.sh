#!/usr/bin/env sh
# steer SessionStart check - the session user's own PRs with changes requested.
#
# WHY THIS EXISTS
#   PRs in CHANGES_REQUESTED pile up because nothing shows an author their own:
#   `/steer:work drive` works through review feedback, but only when someone
#   thinks to run it. One line per session makes the pile visible.
#
# MECHANISM
#   Registered on its own with `"async": true`, not in session-checks.sh: the
#   `gh` call takes about a second, which session start must not wait for. An
#   async hook reaches the model only through JSON, on the turn after it exits,
#   so a prompt sent at once is answered without the line.
#
# CONSTRAINTS (per repo CLAUDE.md)
#   POSIX sh, no jq (gh's --jq is built into gh). Fail-open: always exit 0.

. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/json.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/repo-root.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/spine.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/scope.sh"

GH_TIMEOUT_S=5
LISTED_MAX=5

# shellcheck disable=SC2034  # consumed by steer_field (lib/json.sh) via $STEER_INPUT
STEER_INPUT="$(cat 2>/dev/null)"
steer_have_jq
CWD="$(steer_field cwd)"
[ -n "${CWD}" ] || CWD="."

ROOT="$(steer_repo_root "${CWD}")" || exit 0
steer_tracker_is_github "${ROOT}" || exit 0
# Claude Code only: a Copilot host may ignore `async` and wait for `gh`.
[ "$(steer_hook_host)" = claude ] || exit 0
case "$(steer_spine_state "${ROOT}")" in
managed | openspec) ;;
*) exit 0 ;;
esac
command -v gh >/dev/null 2>&1 || exit 0

# Claude Code does not enforce a timeout on an async hook, so this one cuts a
# hung gh off itself. A file, not a pipe: a child that outlives a killed gh
# wrapper would hold a pipe open past the cut-off.
cd "${ROOT}" || exit 0
OUT="$(mktemp 2>/dev/null)" || exit 0
trap 'rm -f "${OUT}"' EXIT
gh pr list --author @me --search review:changes_requested \
	--limit 100 --json number --jq '.[].number' >"${OUT}" 2>/dev/null </dev/null &
GH_PID=$!
(sleep "${GH_TIMEOUT_S}" && kill "${GH_PID}") >/dev/null 2>&1 </dev/null &
WATCHDOG=$!
wait "${GH_PID}"
GH_RC=$?
kill "${WATCHDOG}" 2>/dev/null
[ "${GH_RC}" -eq 0 ] || exit 0
LIST="$(cat "${OUT}")"
[ -n "${LIST}" ] || exit 0
# Only PR numbers reach the context, which also makes the JSON below safe.
printf '%s\n' "${LIST}" | grep -qv '^[0-9]\{1,7\}$' && exit 0

COUNT="$(printf '%s\n' "${LIST}" | grep -c .)"
NUMBERS="$(printf '%s\n' "${LIST}" | head -n "${LISTED_MAX}" | sed 's/^/#/' | tr '\n' ' ')"
NUMBERS="${NUMBERS% }"
[ "${COUNT}" -gt "${LISTED_MAX}" ] && NUMBERS="${NUMBERS} ..."
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"The user has %s open PR(s) of their own in this repo with changes requested in review: %s. Mention it once, at the end of your next reply, and point to `/steer:work resume #<number>` for one of them, or `/steer:work drive` for all."}}\n' \
	"${COUNT}" "${NUMBERS}"
exit 0
