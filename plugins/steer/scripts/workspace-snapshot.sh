#!/usr/bin/env sh
# steer helper - one-shot, READ-ONLY workspace snapshot (local dimensions).
#
# WHY THIS EXISTS
#   /steer:next reconstructs the whole workspace state cold on every run. Done
#   manually that is a dozen separate tool calls (git status, git branch, a
#   Read per intent.md, a sweep for ADRs, work claims, version drift, ...), each
#   a model round-trip (PLAN.md Phase 1 item 5). This script gathers every
#   LOCAL dimension of that reconstruction in a single call and prints a
#   compact, sectioned summary the model reads once.
#
# SCOPE
#   Local state only - git, the /spec spine, features, open questions, ADRs,
#   work claims, build/adoption markers, and the declared tracker SYSTEM. It
#   never talks to the network: live PR/CI state stays with `gh` reads and
#   live issue state stays with /steer:tracker-sync (the skill fetches those
#   separately, batched). Read-only: writes nothing, mutates nothing.
#
#   Every dimension prints explicitly - "none" rather than silence - matching
#   /steer:next's rule that silence must never read as "nothing there".
#
# USAGE
#   sh "${CLAUDE_PLUGIN_ROOT}/scripts/workspace-snapshot.sh" [--brief | --items] [repo-root]
#   (defaults to resolving the work-tree root from the current directory)
#   --brief prints counts only, one `key=value` per line, for the status band
#   in hooks/register.tsx - a machine format, so keep its keys stable. It
#   carries no branch: Claude Code's status line already shows it. `language`
#   is empty when CLAUDE.md declares no main product language.
#   --items prints the items behind those counts for the mod's pane, one
#   tab-separated record per line - also a machine format, keep it stable:
#     F <feature-id> <status>                   (`rejected` for a draft its PO declined)
#     Q <feature-id | vision | productionization> <Q-id> <status> <impact> <required_before> <title>
#     A <adr-number> <title>                      (Proposed ADRs only, minus rejected ones)
#     C <issue> <branch>                          (work claims whose branch still exists)
#
# CONSTRAINTS (per repo CLAUDE.md): POSIX sh, no jq.

set -u

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)}"
. "${PLUGIN_ROOT}/hooks/lib/repo-root.sh"
. "${PLUGIN_ROOT}/hooks/lib/spine.sh"
. "${PLUGIN_ROOT}/hooks/lib/scope.sh"
. "${PLUGIN_ROOT}/hooks/lib/questions.sh"
. "${PLUGIN_ROOT}/hooks/lib/report-fault.sh"

# A marker outlives its work: /steer:work prunes it only once the tracker says
# the issue closed. A branch deleted locally, or whose pushed upstream is gone,
# is finished work too; only a conclusive git lookup counts, so a value that is
# not a well-formed branch name keeps its claim.
steer_claim_gone() { # <branch: value>
	_cb="$(printf '%s' "$1" | tr -d '\r' | sed -e 's/[[:space:]]*$//' -e 's/^`\(.*\)`$/\1/' -e 's|^refs/heads/||')"
	[ -n "${_cb}" ] || return 1
	git -C "${ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 1
	git -C "${ROOT}" check-ref-format --branch "${_cb}" >/dev/null 2>&1 || return 1
	if ! git -C "${ROOT}" show-ref --verify --quiet "refs/heads/${_cb}"; then
		[ -z "$(git -C "${ROOT}" for-each-ref --count=1 "refs/remotes/*/${_cb}")" ]
		return
	fi
	[ "$(git -C "${ROOT}" for-each-ref --format='%(upstream:track)' "refs/heads/${_cb}")" = '[gone]' ]
}

# A declined proposal keeps its status and gains a `> Rejected: <date> ...` header line.
steer_rejected() { # <file>
	sed '/^## /q' "$1" | grep -qE '^(> *|- \*\*)Rejected:(\*\*)? *[0-9]'
}

BRIEF=0
ITEMS=0
case "${1:-}" in
--brief) BRIEF=1 && shift ;;
--items) ITEMS=1 && shift ;;
esac
ROOT="${1:-}"
if [ -z "${ROOT}" ]; then
	ROOT="$(steer_repo_root ".")" || ROOT="."
fi
[ -d "${ROOT}" ] || {
	printf 'workspace-snapshot: not a directory: %s\n' "${ROOT}" >&2
	exit 1
}

if [ "${BRIEF}" -eq 1 ] || [ "${ITEMS}" -eq 1 ]; then
	_features=0
	_drafts=0
	for _intent in "${ROOT}"/spec/features/*/intent.md; do
		[ -f "${_intent}" ] || continue
		_features=$((_features + 1))
		_fstatus="$(sed -n 's/^> *Status: *//p' "${_intent}" | head -1)"
		steer_rejected "${_intent}" && _fstatus=rejected
		printf '%s' "${_fstatus}" | grep -qi '^draft' && _drafts=$((_drafts + 1))
		[ "${ITEMS}" -eq 1 ] && printf 'F\t%s\t%s\n' "$(basename "$(dirname "${_intent}")")" \
			"$(printf '%s' "${_fstatus:-unknown}" | awk '{ print tolower($1) }')"
	done
	_questions=0
	for _qf in "${ROOT}"/spec/vision.md "${ROOT}"/spec/features/*/intent.md "${ROOT}"/spec/PRODUCTIONIZATION.md; do
		[ -f "${_qf}" ] || continue
		_scope=vision
		case "${_qf}" in
		*/intent.md) _scope="$(basename "$(dirname "${_qf}")")" ;;
		*/PRODUCTIONIZATION.md) _scope=productionization ;;
		esac
		_qrecs="$(steer_questions_parse "${_qf}" |
			awk -F '\t' -v OFS='\t' -v s="${_scope}" \
				'$1 == "Q" && ($4 == "open" || $4 == "investigating") { print "Q", s, $2, $4, $5, $6, $10 }')"
		[ -n "${_qrecs}" ] || continue
		_questions=$((_questions + $(printf '%s\n' "${_qrecs}" | grep -c '')))
		[ "${ITEMS}" -eq 1 ] && printf '%s\n' "${_qrecs}"
	done
	steer_decisions_dir "${ROOT}"
	_proposed=0
	for _adr in "${STEER_DECISIONS_DIR}"/[0-9]*.md; do
		[ -f "${_adr}" ] || continue
		sed -n -e 's/^- \*\*Status:\*\* *//p' -e 's/^> *Status: *//p' "${_adr}" | head -1 |
			grep -qi '^proposed[^|]*$' || continue
		steer_rejected "${_adr}" && continue
		_proposed=$((_proposed + 1))
		[ "${ITEMS}" -eq 1 ] && printf 'A\t%s\t%s\n' \
			"$(basename "${_adr}" | sed 's/^0*\([0-9][0-9]*\).*/\1/')" \
			"$(sed -n 's/^# *//p' "${_adr}" | head -1 | tr '\t' ' ')"
	done
	_claims=0
	for _wm in "${ROOT}"/spec/.work/*; do
		[ -f "${_wm}" ] || continue
		_wlabel="$(sed -n -e 's/^\(- \)\{0,1\}branch: *//p' "${_wm}" | head -1)"
		steer_claim_gone "${_wlabel}" && continue
		_claims=$((_claims + 1))
		[ "${ITEMS}" -eq 1 ] || continue
		# Markers in the wild predate WORK-MARKER.md: `issue:` without the list
		# dash, `#715`, or no `branch:` at all. Fall back to the title, then the
		# file name, so no claim draws as an empty row.
		_wissue="$(sed -n 's/^\(- \)\{0,1\}issue: *#*\([0-9][0-9]*\).*/\2/p' "${_wm}" | head -1)"
		_wname="$(basename "${_wm}" .md)"
		[ -n "${_wissue}" ] ||
			_wissue="$(printf '%s' "${_wname}" | sed -n 's/^[a-z]*_\([0-9][0-9]*\)-.*/\1/p')"
		[ -n "${_wlabel}" ] || _wlabel="$(sed -n 's/^\(- \)\{0,1\}title: *//p' "${_wm}" | head -1)"
		printf 'C\t%s\t%s\n' "${_wissue}" "$(printf '%s' "${_wlabel:-${_wname}}" | tr '\t' ' ')"
	done
	[ "${ITEMS}" -eq 1 ] && exit 0
	_faults="$(grep -c '' "$(steer_faults_file "${ROOT}")" 2>/dev/null || :)"
	printf 'delivery=%s\n' "$(steer_delivery_mode "${ROOT}")"
	printf 'spine=%s\n' "$(steer_spine_state "${ROOT}")"
	printf 'mode=%s\n' "$(steer_declared_mode "${ROOT}")"
	printf 'language=%s\n' "$(steer_product_language "${ROOT}")"
	printf 'features=%s\n' "${_features}"
	printf 'drafts=%s\n' "${_drafts}"
	printf 'questions=%s\n' "${_questions}"
	printf 'proposed_adrs=%s\n' "${_proposed}"
	printf 'claims=%s\n' "${_claims}"
	printf 'faults=%s\n' "${_faults:-0}"
	exit 0
fi

printf '## Workspace snapshot (local state only - live PR/CI and tracker state fetched separately)\n\n'
printf -- '- root: %s\n' "${ROOT}"

# --- git -----------------------------------------------------------------
printf '\n### Git\n'
if git -C "${ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
	_branch="$(git -C "${ROOT}" rev-parse --abbrev-ref HEAD 2>/dev/null || printf 'unknown')"
	_head="$(git -C "${ROOT}" rev-parse --short HEAD 2>/dev/null || printf 'none')"
	printf -- '- branch: %s (HEAD %s)\n' "${_branch}" "${_head}"
	_ab="$(git -C "${ROOT}" rev-list --left-right --count '@{upstream}...HEAD' 2>/dev/null)" &&
		printf -- '- upstream: behind %s / ahead %s\n' "${_ab%%	*}" "${_ab##*	}" ||
		printf -- '- upstream: none\n'
	_staged="$(git -C "${ROOT}" diff --cached --name-only 2>/dev/null | grep -c '' || :)"
	_unstaged="$(git -C "${ROOT}" diff --name-only 2>/dev/null | grep -c '' || :)"
	_untracked="$(git -C "${ROOT}" ls-files --others --exclude-standard 2>/dev/null | grep -c '' || :)"
	printf -- '- working tree: %s staged, %s unstaged, %s untracked\n' \
		"${_staged}" "${_unstaged}" "${_untracked}"
else
	printf -- '- not a git repository\n'
fi

# --- spine + version drift ------------------------------------------------
printf '\n### Spine\n'
printf -- '- state: %s\n' "$(steer_spine_state "${ROOT}")"
# The role changes what the state MEANS - a member's spine is partial by design,
# so `managed` there is not the same claim as `managed` in a single-repo product.
printf -- '- polyrepo role: %s\n' "$(steer_polyrepo_role "${ROOT}" || printf 'none (single-repo product)')"
# The stamp is TWO lines - a managed-by comment, then the version (init, adopt,
# build and sync all write it that way), so `head -1` returns the comment. Extract the
# version itself, exactly as /steer:sync reads this same file.
_spec_ver="$(grep -m1 -oE '[0-9]+\.[0-9]+\.[0-9]+' "${ROOT}/spec/.version" \
	2>/dev/null || printf 'none')"
_plug_ver="$(sed -n 's/.*"version"[^"]*"\([^"]*\)".*/\1/p' \
	"${PLUGIN_ROOT}/.claude-plugin/plugin.json" 2>/dev/null | head -1)"
printf -- '- spec/.version: %s (plugin: %s)\n' "${_spec_ver}" "${_plug_ver:-unknown}"

# --- features ---------------------------------------------------------------
printf '\n### Features (spec/features/*/intent.md)\n'
_found=0
for _intent in "${ROOT}"/spec/features/*/intent.md; do
	[ -f "${_intent}" ] || continue
	_found=1
	_id="$(basename "$(dirname "${_intent}")")"
	_status="$(sed -n 's/^> *Status: *//p' "${_intent}" | head -1)"
	steer_rejected "${_intent}" && _status="${_status:-unknown} (rejected)"
	_contract="no"
	[ -f "$(dirname "${_intent}")/contract.md" ] && _contract="yes"
	_qn="$(grep -c '^### Q-' "${_intent}" 2>/dev/null || :)"
	printf -- '- %s: status=%s contract=%s question-headings=%s\n' \
		"${_id}" "${_status:-unknown}" "${_contract}" "${_qn}"
done
[ "${_found}" -eq 1 ] || printf -- '- none\n'

# --- open questions (detail, placeholder seeds excluded) ---------------------
printf '\n### Open questions (### Q-NNN entries; template placeholders excluded)\n'
_qfound=0
for _qf in "${ROOT}"/spec/vision.md "${ROOT}"/spec/features/*/intent.md "${ROOT}"/spec/PRODUCTIONIZATION.md; do
	[ -f "${_qf}" ] || continue
	_qout="$(awk '
		/^### Q-/ {
			if ($0 ~ /steer:placeholder/) { inq = 0; next }
			inq = 1; print "  " $0; next
		}
		/^#/ { inq = 0 }
		inq && /^[-*] *(status|impact|required_before|owner):/ { print "    " $0 }
	' "${_qf}" 2>/dev/null)"
	if [ -n "${_qout}" ]; then
		_qfound=1
		printf -- '- %s\n%s\n' "${_qf#"${ROOT}"/}" "${_qout}"
	fi
done
[ "${_qfound}" -eq 1 ] || printf -- '- none\n'
# The SessionStart hook's own ranking, so /steer:next names the same single
# question the session notice leads with (and counts legacy checkboxes, which
# the detail above does not list) instead of re-deriving an order of its own.
_oq_notice="$(printf '{"cwd":"%s"}' "${ROOT}" |
	CLAUDE_PLUGIN_ROOT="${PLUGIN_ROOT}" sh "${PLUGIN_ROOT}/hooks/check-open-questions.sh" 2>/dev/null)"
_oq_sum="$(printf '%s\n' "${_oq_notice}" | grep '^\*\*[0-9][0-9]* open question' | head -n 1)"
_oq_top="$(printf '%s\n' "${_oq_notice}" | grep '^- `Q-' | head -n 1 | sed 's/^- //')"
[ -n "${_oq_sum}" ] && printf -- '- summary: %s\n' "${_oq_sum}"
[ -n "${_oq_top}" ] && printf -- '- most urgent: %s\n' "${_oq_top}"

# --- decisions ----------------------------------------------------------------
steer_decisions_dir "${ROOT}"
printf '\n### Decisions (%s/)\n' "${STEER_DECISIONS_DIR#"${ROOT}"/}"
_dfound=0
for _adr in "${STEER_DECISIONS_DIR}"/[0-9]*.md; do
	[ -f "${_adr}" ] || continue
	_dfound=1
	# Accept BOTH header forms: the bundled adr.md template writes a blockquote
	# (`> Status: ...`) while hand-written ADRs often use a bold list item
	# (`- **Status:** ...`). Matching only one silently reported every
	# template-created ADR as 'unknown', so a Proposed ADR never surfaced as
	# awaiting ratification.
	_dstatus="$(sed -n -e 's/^- \*\*Status:\*\* *//p' -e 's/^> *Status: *//p' "${_adr}" | head -1)"
	# An unfilled template still carries the whole enum - say so rather than
	# reporting the first alternative as if it were a real decision state.
	case "${_dstatus}" in
	*"|"*) _dstatus='unresolved-template' ;;
	esac
	steer_rejected "${_adr}" && _dstatus="${_dstatus:-unknown} (rejected)"
	printf -- '- %s: %s\n' "$(basename "${_adr}")" "${_dstatus:-unknown}"
done
[ "${_dfound}" -eq 1 ] || printf -- '- none\n'

# --- work claims ------------------------------------------------------------
printf '\n### Work claims (spec/.work/)\n'
_wfound=0
for _wm in "${ROOT}"/spec/.work/*; do
	[ -f "${_wm}" ] || continue
	_wfound=1
	_wdetail="$(grep '^- \(issue\|branch\):' "${_wm}" 2>/dev/null | tr '\n' ' ')"
	steer_claim_gone "$(sed -n 's/^\(- \)\{0,1\}branch: *//p' "${_wm}" | head -1)" &&
		_wdetail="${_wdetail}(stale: branch gone)"
	printf -- '- %s %s\n' "$(basename "${_wm}")" "${_wdetail}"
done
[ "${_wfound}" -eq 1 ] || printf -- '- none\n'

# --- PO build / adoption ------------------------------------------------------
printf '\n### Build & adoption markers\n'
if [ -f "${ROOT}/spec/BUILD-STATUS.md" ]; then
	_open="$(grep -c '^- \[ \]' "${ROOT}/spec/BUILD-STATUS.md" 2>/dev/null || :)"
	printf -- '- BUILD-STATUS.md: present (%s open handoff box(es))\n' "${_open}"
else
	printf -- '- BUILD-STATUS.md: none\n'
fi
if [ -f "${ROOT}/spec/PRODUCTIONIZATION.md" ]; then
	_life="$(sed -n 's/^> *Lifecycle: *//p' "${ROOT}/spec/PRODUCTIONIZATION.md" | head -1)"
	printf -- '- PRODUCTIONIZATION.md: %s\n' "${_life:-present (no Lifecycle line)}"
else
	printf -- '- PRODUCTIONIZATION.md: none\n'
fi

# --- tracker (declared system only - never live state) -------------------------
printf '\n### Tracker\n'
steer_tracker_file "${ROOT}"
_tsys="$(sed -n 's/^system: *//p' "${STEER_TRACKER_FILE}" 2>/dev/null | head -1)"
printf -- '- system: %s (live issue state via /steer:tracker-sync, not this script)\n' \
	"${_tsys:-none declared}"

exit 0
