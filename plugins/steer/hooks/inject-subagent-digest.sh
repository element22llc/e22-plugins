#!/usr/bin/env sh
# steer SubagentStart hook - hand a spawned subagent the short digest of the
# standards that bind it.
#
# WHY THIS EXISTS
#   The always-on ruleset is delivered as SessionStart additionalContext, and a
#   subagent does not inherit it: the Agent tool starts a fresh conversation with
#   its own context. So a general-purpose subagent that edits code during
#   /steer:work ran with none of the testing, secrets, scope or gate rules, and
#   steer-reviewer audited a slice against standards nobody handed it. The
#   context-hygiene standard actively steers heavy work TO subagents, so that
#   is not a marginal share of steer-governed work (#515).
#
#   A DIGEST, not the ruleset. The full payload runs to tens of thousands of
#   characters (`check_context_budget.py --report`) and would be paid per spawn - defeating the point of delegating for a fresh window, and
#   requiring the parted delivery inject-standards.sh needs for the 10k
#   per-command cap. The digest is one part, well under the cap, and carries only
#   what governs an agent doing a bounded piece of work: stay in scope, report what
#   you find, read ARCHITECTURE.md first, follow local patterns, test what you
#   change, keep shell commands on the auto-mode allowlist, no secrets, never
#   merge or deploy. Anything more
#   specific it can read from rules/ - which the digest says.
#
#   THIS SCRIPT IS THE SAFETY BOUNDARY, not a hooks.json matcher: only
#   `general-purpose` (the one that edits) and `steer:steer-reviewer` get the
#   digest. Explore and Plan are deliberately excluded: they read and propose,
#   they pay nothing today, and they must stay that way. steer:steer-pr-reviewer
#   is excluded too: its own body carries the read-only discipline and the
#   command shape, so the digest would cost every reviewer spawn and add nothing.
#
#   IN-PROCESS AGENT-TEAM TEAMMATES are the one other case. Such a teammate lives
#   in the lead's process, so it gets no SessionStart ruleset either, and
#   SubagentStart reports its NAME as agent_type, never its type - no matcher on
#   a type can reach it, which is why the registration has none. Its agent_id is
#   `a<name>-<hex>`, where a subagent's is `a<hex>`; that shape is undocumented
#   (observed on Claude Code 2.1.347), so if it changes a teammate falls back to
#   no digest - the old state - and never widens the set. A split-pane teammate
#   is a separate session: it gets the full ruleset and never reaches this hook.
#
# CONSTRAINTS (per repo CLAUDE.md): POSIX sh, no jq, fail-open - a subagent that
# starts without the digest is worse off, but a subagent that fails to start is
# worse still.

STEER_INPUT="$(cat)"
[ -z "${STEER_INPUT}" ] && exit 0
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/json.sh"

AGENT="$(steer_field agent_type)"
case "${AGENT}" in
general-purpose | steer:steer-reviewer) ;;
'') exit 0 ;;
*)
	AGENT_ID="$(steer_field agent_id)"
	case "${AGENT_ID}" in
	"a${AGENT}-"*) ;;
	*) exit 0 ;;
	esac
	case "${AGENT_ID#"a${AGENT}-"}" in
	'' | *[!0-9a-f]*) exit 0 ;;
	esac
	;;
esac

DIGEST="${CLAUDE_PLUGIN_ROOT}/hooks/subagent-digest.md"
[ -f "${DIGEST}" ] || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":%s}}\n' \
	"$(steer_json_string <"${DIGEST}")"
exit 0
