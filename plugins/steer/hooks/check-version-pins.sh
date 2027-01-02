#!/usr/bin/env sh
# steer PreToolUse hook - version-pin policy (deterministic EOL floor).
#
# Inspects the *new* content a Write/Edit/MultiEdit/NotebookEdit introduces for
# pinned major versions of common backing-service / runtime images and applies
# the org policy in policy/versions.yml:
#
#   below minimum_supported / denied  -> DENY  (deterministic, from policy)
#   at/above the floor / unknown      -> ALLOW (silent)
#
# This is a FLOOR, not a version chooser - it blocks dead majors. WHAT to pin
# (current stable) is decided live, in-session, per the versioning rule
# (/steer:reference conventions); there is deliberately no advisory "behind the target" tier.
#
# WHY DETERMINISTIC (this is a redesign):
#   The previous version queried endoflife.date on the write path. That made the
#   "hard deny" fail OPEN without jq, and put a network call on the hot path. The
#   gate now reads a static, version-controlled policy file - no network, no jq -
#   so it is reproducible and never fails open for lack of a tool. Upstream EOL is
#   tracked by the scheduled refresh workflow that PROPOSES policy bumps (opens a
#   PR raising the floors); it is never consulted here. The CI scanner
#   (scripts/scan-version-pins.sh) is the committed-state backstop and enforces
#   the SAME policy file.
#
# F13 - tool-aware: only introduced content is inspected (Write->content,
# Edit->new_string, MultiEdit->new_strings). old_string is NEVER inspected, so an
# upgrade edit is not falsely blocked. Bash command text is skipped (documented
# bypass); the CI scanner covers committed Bash-mediated writes. Copilot hosts name
# these fields differently: see steer_copilot_patch in lib/json.sh.
#
# Bypass a deliberate old/denied pin: append `# steer:allow-pin <reason>` (legacy:
# `# pin-ok: <reason>`) on the same line, or put it alone on the line above where a trailing
# comment is a syntax error (a Dockerfile FROM); the reason is the record (versioning policy).
#
# POSIX sh; no jq, no network. Fail-open on any ambiguity - never break a session.

STEER_INPUT="$(cat)"
[ -z "${STEER_INPUT}" ] && exit 0
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/json.sh"
steer_have_jq || : # cache the probe in this shell, not per $(...) read
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/classify.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/repo-root.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/version-policy.sh"

DENY=""

check_write() { # <path> <introduced content>
	# A justification marker exempts its own line, or the next one when it is a comment
	# line, as in the CI scanner (scan-version-pins.sh): it must not excuse the others.
	PINS="$(printf '%s\n' "$2" | awk '
		/steer:allow-pin|pin-ok/ { above = /^[ \t]*#/; next }
		!above
		{ above = 0 }' |
		grep -Eo '(postgres|node|python|redis|valkey|nginx|mysql|mariadb|mongo):[0-9]+(\.[0-9]+)?' | sort -u)"
	[ -n "${PINS}" ] || return 0

	CWD="$(steer_field cwd)"
	[ -n "${CWD}" ] || CWD="."
	# Resolve the work-tree root so a repo-local policy/versions.yml is honored even
	# when editing from a subdir (e.g. apps/web); fall back to CWD when not inside a
	# work tree. steer_policy_resolve then prefers that repo-local file, else the
	# plugin-bundled default - so enforcement works regardless.
	ROOT="$(steer_action_root "${CWD}" "${1:-$(steer_target_path)}")" || ROOT="${CWD}"
	# Docs legitimately mention old versions -> exempt. Classified repo-relative, so a
	# clone that happens to sit under a `docs/` dir is still enforced.
	[ -n "$1" ] && [ "$(steer_classify_path "${1#"${ROOT}/"}")" = "documentation" ] && return 0
	POLICY="$(steer_policy_resolve "${ROOT}")"
	[ -n "${POLICY}" ] || return 0 # no policy available -> cannot enforce, stay silent

	for PIN in ${PINS}; do
		VERDICT="$(steer_policy_verdict "${POLICY}" "${PIN%%:*}" "${PIN#*:}")"
		case "${VERDICT}" in
		deny\ *) DENY="${DENY}${VERDICT#deny }; " ;;
		*) : ;; # ok / unknown -> silent
		esac
	done
}

# F13: inspect only the introduced content (empty for Bash / unknown tools).
# Claude's shape is read first, so its gate never rests on detecting the host.
CONTENT="$(steer_mutation_content)"
if [ -n "${CONTENT}" ]; then
	check_write "$(steer_field file_path)" "${CONTENT}"
else
	# One Copilot call can write several files: judge each on its own path, so a
	# docs mention never blocks the code file beside it.
	PATCH="$(steer_copilot_patch)"
	[ -n "${PATCH}" ] || exit 0
	while IFS= read -r FILE; do
		check_write "${FILE}" "$(printf '%s\n' "${PATCH}" | F="${FILE}" awk '
			/^\*\*\* (Add|Update|Delete) File: / { on = (substr($0, index($0, ": ") + 2) == ENVIRON["F"]); next }
			on && /^\+/ { print substr($0, 2) }')"
	done <<EOF
$(printf '%s\n' "${PATCH}" | sed -n -e 's/^\*\*\* Add File: //p' -e 's/^\*\*\* Update File: //p' | sort -u)
EOF
fi

# Deny dominates: any below-floor / denied pin is a hard deny.
if [ -n "${DENY}" ]; then
	# Sanitize the only interpolated part before embedding it in the JSON reason,
	# mirroring the sibling point-of-action hooks (check-write-nudges.sh,
	# reconcile-issue-first.sh). The
	# verdict text is policy-derived + a numeric pin today, so this is hardening
	# against malformed JSON if that prose ever gains a quote, not a live bug.
	SAFE_DENY="$(steer_json_safe "${DENY}")"
	REASON="Version-pin policy violation - ${SAFE_DENY}source: policy/versions.yml (version policy). Bump to a supported version. Org standard (/steer:reference conventions): default to current stable, do not trust training-data memory. If the older pin is deliberate (deploy-target parity, vendor LTS), append ' # steer:allow-pin <reason>' on the same line - for a Dockerfile FROM, which takes no trailing comment, put it alone on the line above, in the same edit - the reason saying what the pin waits for, then retry."
	printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "${REASON}"
	exit 0
fi

exit 0
