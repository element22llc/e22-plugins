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
# bypass); the CI scanner covers committed Bash-mediated writes.
#
# Bypass a deliberate old/denied pin: append `# steer:allow-pin <reason>` (legacy:
# `# pin-ok: <reason>`) on the same line; the reason is the record (versioning policy).
#
# POSIX sh; no jq, no network. Fail-open on any ambiguity - never break a session.

STEER_INPUT="$(cat)"
[ -z "${STEER_INPUT}" ] && exit 0
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/json.sh"
steer_have_jq || : # cache the probe in this shell, not per $(...) read
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/classify.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/repo-root.sh"
. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/version-policy.sh"

FILE="$(steer_field file_path)"

# F13: inspect only the introduced content (empty for Bash / unknown tools).
CONTENT="$(steer_mutation_content)"
[ -z "${CONTENT}" ] && exit 0

# A justification marker exempts its own line only, as in the CI scanner
# (scan-version-pins.sh): one annotated occurrence must not excuse the others.
PINS="$(printf '%s' "${CONTENT}" | grep -vE '(steer:allow-pin|pin-ok)' |
	grep -Eo '(postgres|node|python|redis|valkey|nginx|mysql|mariadb|mongo):[0-9]+(\.[0-9]+)?' | sort -u)"
[ -z "${PINS}" ] && exit 0

CWD="$(steer_field cwd)"
[ -n "${CWD}" ] || CWD="."
# Resolve the work-tree root so a repo-local policy/versions.yml is honored even
# when editing from a subdir (e.g. apps/web); fall back to CWD when not inside a
# work tree. steer_policy_resolve then prefers that repo-local file, else the
# plugin-bundled default - so enforcement works regardless.
ROOT="$(steer_action_root "${CWD}" "$(steer_target_path)")" || ROOT="${CWD}"
# Docs legitimately mention old versions -> exempt. Classified repo-relative, so a
# clone that happens to sit under a `docs/` dir is still enforced.
[ -n "${FILE}" ] && [ "$(steer_classify_path "${FILE#"${ROOT}/"}")" = "documentation" ] && exit 0
POLICY="$(steer_policy_resolve "${ROOT}")"
[ -n "${POLICY}" ] || exit 0 # no policy available -> cannot enforce, stay silent

DENY=""
for PIN in ${PINS}; do
	PRODUCT="${PIN%%:*}"
	VERSION="${PIN#*:}"
	VERDICT="$(steer_policy_verdict "${POLICY}" "${PRODUCT}" "${VERSION}")"
	case "${VERDICT}" in
	deny\ *) DENY="${DENY}${VERDICT#deny }; " ;;
	*) : ;; # ok / unknown -> silent
	esac
done

# Deny dominates: any below-floor / denied pin is a hard deny.
if [ -n "${DENY}" ]; then
	# Sanitize the only interpolated part before embedding it in the JSON reason,
	# mirroring the sibling point-of-action hooks (check-write-nudges.sh,
	# reconcile-issue-first.sh). The
	# verdict text is policy-derived + a numeric pin today, so this is hardening
	# against malformed JSON if that prose ever gains a quote, not a live bug.
	SAFE_DENY="$(steer_json_safe "${DENY}")"
	REASON="Version-pin policy violation - ${SAFE_DENY}source: policy/versions.yml (version policy). Bump to a supported version. Org standard (/steer:reference conventions): default to current stable, do not trust training-data memory. If the older pin is deliberate (deploy-target parity, vendor LTS), append ' # steer:allow-pin <reason>' on the same line, the reason saying what the pin waits for, then retry."
	printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "${REASON}"
	exit 0
fi

exit 0
