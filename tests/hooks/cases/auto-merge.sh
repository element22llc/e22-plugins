#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# scripts/auto-merge.sh - arms auto-merge only while an approval still stands
# between the PR and the merge. A stub `gh` serves each read from a file in
# $GHS and logs every GraphQL call to $GHS/calls; the real --jq never runs.
AM="${PLUGIN}/scripts/auto-merge.sh"
GHS="${WORK}/amgh"
mkdir -p "${WORK}/ambin" "${GHS}"
cat >"${WORK}/ambin/gh" <<'EOF'
#!/usr/bin/env sh
case "$1 $2" in
"pr view")
	case "$*" in
	*autoMergeRequest*) cat "${GHS}/armed" ;;
	*"--json body"*) cat "${GHS}/body" ;;
	*) cat "${GHS}/view" ;;
	esac
	;;
"repo view") cat "${GHS}/default" ;;
"api graphql")
	printf '%s\n' "$*" >>"${GHS}/calls"
	[ -f "${GHS}/graphql-err" ] && { cat "${GHS}/graphql-err" >&2; exit 1; }
	echo '{}'
	;;
"api repos/{owner}/{repo}/rules/branches/"*) cat "${GHS}/rules" ;;
*) exit 1 ;;
esac
EOF
chmod +x "${WORK}/ambin/gh"
export GHS
PATH="${WORK}/ambin:${PATH}"
export PATH
command -v git >/dev/null 2>&1 || finish

R="$(git_repo amRepo issue/7-typo)"
SHA="$(git -C "${R}" rev-parse HEAD)"
T="$(printf '\t')"
mkdir -p "${R}/policy"

reset() { # restore the armable state
	printf 'PR_1%sOPEN%sfalse%smain%sissue/7-typo%s%s%sREVIEW_REQUIRED\n' "${T}" "${T}" "${T}" "${T}" "${T}" "${SHA}" "${T}" >"${GHS}/view"
	echo main >"${GHS}/default"
	echo 1 >"${GHS}/rules"
	printf 'PR_1%sfalse\n' "${T}" >"${GHS}/armed"
	cp "${PLUGIN}/templates/github/pull_request_template.md" "${GHS}/body"
	printf 'environments: [non-prod, prod]\ndeploy_on_merge: non-prod\n' >"${R}/policy/delivery.yml"
	rm -f "${GHS}/calls" "${GHS}/graphql-err"
}
am() { out="$(cd "${R}" && sh "${AM}" "$@" 2>&1)" && rc=0 || rc=$?; }
view() { # <state> <draft> <base> <head> <oid> <decision>
	printf 'PR_1%s%s%s%s%s%s%s%s%s%s%s%s\n' "${T}" "$1" "${T}" "$2" "${T}" "$3" "${T}" "$4" "${T}" "$5" "${T}" "$6" >"${GHS}/view"
}
tick() { # <label>... - in the PR body, the shipped template's boxes of those names
	for l; do
		sed "s|^- \[ \] \(\**${l}\)|- [x] \1|" "${GHS}/body" >"${GHS}/ticked" && mv "${GHS}/ticked" "${GHS}/body"
	done
}
refused() { # <label> - rc 3 and no mutation sent
	assert_rc "auto-merge: $1 refused" "${rc}" 3
	[ -f "${GHS}/calls" ] && bad "auto-merge: $1 sent a mutation" || ok
}

reset
am arm 12
assert_rc "auto-merge: armable PR armed" "${rc}" 0
assert_has "auto-merge: says armed" "${out}" "armed #12"
assert_has "auto-merge: enable mutation" "$(cat "${GHS}/calls")" enablePullRequestAutoMerge
assert_has "auto-merge: pinned to the pushed head" "$(cat "${GHS}/calls")" "oid=${SHA}"
assert_has "auto-merge: squash" "$(cat "${GHS}/calls")" SQUASH

reset && view OPEN true main issue/7-typo "${SHA}" REVIEW_REQUIRED && am arm 12 && :
refused "draft"
reset && view MERGED false main issue/7-typo "${SHA}" REVIEW_REQUIRED && am arm 12 && :
refused "closed PR"
reset && view OPEN false prod release/v1.2.0 "${SHA}" REVIEW_REQUIRED && am arm 12 && :
refused "base other than the default branch"
reset && view OPEN false main hotfix/9-down "${SHA}" REVIEW_REQUIRED && am arm 12 && :
refused "hotfix"
reset && view OPEN false main issue/7-typo 0000000 REVIEW_REQUIRED && am arm 12 && :
refused "head that is not this checkout's HEAD"
reset && view OPEN false main issue/7-typo "${SHA}" APPROVED && am arm 12 && :
refused "already approved"
reset && view OPEN false main issue/7-typo "${SHA}" "" && am arm 12 && :
refused "no required review (solo or unprotected)"
assert_has "auto-merge: names the missing review" "${out}" "review decision is none"
reset && echo 0 >"${GHS}/rules" && am arm 12 && :
refused "no ruleset dismissing stale approvals"

reset && tick "Refactor" "Intent drift" && am arm 12 && :
refused "ticked drift box"
assert_has "auto-merge: names the drift box, not another ticked one" "${out}" 'drift box "Intent drift" is ticked'
reset && tick "Security-sensitive" && am arm 12 && :
refused "ticked box of the drift checklist that does not say drift"
reset && printf '## Review-sensitive flags (drift gates)\n\n- [x] **Security-sensitive** - auth\n\n## Testing\n\n- [x] Self-reviewed\n' >"${GHS}/body" && am arm 12 && :
refused "ticked drift box when the author kept only the ticked ones"
assert_has "auto-merge: names the box kept" "${out}" 'drift box "Security-sensitive" is ticked'
reset && tick "Operational" && awk '{ printf "%s\r\n", $0 }' "${GHS}/body" >"${GHS}/crlf" && mv "${GHS}/crlf" "${GHS}/body" && am arm 12 && :
refused "ticked drift box in a body with CRLF line ends"
reset && tick "Refactor" "N/A" && am arm 12
assert_rc "auto-merge: boxes ticked outside the drift checklist arm" "${rc}" 0
reset && rm "${GHS}/body" && am arm 12 && :
assert_rc "auto-merge: an unreadable PR body fails" "${rc}" 1
[ -f "${GHS}/calls" ] && bad "auto-merge: an unreadable PR body sent a mutation" || ok

reset && rm "${R}/policy/delivery.yml" && am arm 12 && :
refused "missing delivery policy"
reset && printf 'environments: [prod]\ndeploy_on_merge: prod\n' >"${R}/policy/delivery.yml" && am arm 12 && :
refused "merge deploying prod"
reset && printf 'environments:\n  - staging\n  - live # customers\ndeploy_on_merge: "live"\n' >"${R}/policy/delivery.yml" && am arm 12 && :
refused "merge deploying the last of a block-list of environments"
reset && printf 'environments: [preview]\ndeploy_on_merge: preview\n' >"${R}/policy/delivery.yml" && am arm 12
assert_rc "auto-merge: a lone non-production environment arms" "${rc}" 0
reset && printf 'environments: []\ndeploy_on_merge: none\n' >"${R}/policy/delivery.yml" && am arm 12
assert_rc "auto-merge: a repo that deploys nowhere arms" "${rc}" 0

reset && echo 'GraphQL: Pull request Auto merge is not allowed for this repository (enablePullRequestAutoMerge)' >"${GHS}/graphql-err" && am arm 12 && :
assert_rc "auto-merge: repo setting off is a refusal" "${rc}" 3
assert_has "auto-merge: names protect" "${out}" "/steer:setup protect"
reset && echo 'GraphQL: Failed to add PR #12: expected head oid does not match the current head oid' >"${GHS}/graphql-err" && am arm 12 && :
assert_rc "auto-merge: a head that moved is a refusal" "${rc}" 3
reset && echo 'GraphQL: Pull request Pull request is in clean status' >"${GHS}/graphql-err" && am arm 12 && :
assert_rc "auto-merge: a clean PR is a refusal" "${rc}" 3
reset && echo 'GraphQL: Something broke' >"${GHS}/graphql-err" && am arm 12 && :
assert_rc "auto-merge: other API error fails" "${rc}" 1

reset && am disarm 12
assert_rc "auto-merge: disarm with nothing armed" "${rc}" 0
[ -f "${GHS}/calls" ] && bad "auto-merge: disarm of an unarmed PR sent a mutation" || ok
reset && printf 'PR_1%strue\n' "${T}" >"${GHS}/armed" && am disarm 12
assert_rc "auto-merge: disarm" "${rc}" 0
assert_has "auto-merge: disable mutation" "$(cat "${GHS}/calls")" disablePullRequestAutoMerge

am arm 12abc && :
assert_rc "auto-merge: bad PR number" "${rc}" 2
am merge 12 && :
assert_rc "auto-merge: unknown mode" "${rc}" 2

finish
