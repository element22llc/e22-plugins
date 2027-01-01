#!/usr/bin/env sh
# auto-merge.sh - arms GitHub auto-merge on a Trivial PR /steer:work opened,
# so the approval the PR still needs is the last step before GitHub merges it
# (rule 45, /steer:reference gates section 5). It never merges: `gh pr merge
# --auto` merges on the spot when nothing is pending, so this calls the GraphQL
# mutation, and only while an approval is still required.
#
# USAGE
#   sh "${CLAUDE_PLUGIN_ROOT}/scripts/auto-merge.sh" arm <pr>
#   sh "${CLAUDE_PLUGIN_ROOT}/scripts/auto-merge.sh" disarm <pr>
#   Run from the PR's checkout, after pushing its head.
#
# arm refuses, naming why, unless the PR is open, not a draft, not a hotfix,
# based on the default branch, headed by this checkout's HEAD, awaiting a
# required review, with no drift box ticked in its body, on a branch whose
# ruleset requires an approval and dismisses it on a new push, in a repo whose
# policy/delivery.yml does not deploy a merge to production.
#
# EXIT 0 armed or disarmed (or nothing to disarm); 3 not armed, reason on
# stdout; 2 usage; 1 gh or git failed.

set -u

die() { # <rc> <message>
	printf 'auto-merge: %s\n' "$2" >&2
	exit "$1"
}
refuse() { # <message>
	printf 'not armed #%s: %s\n' "${PR}" "$1"
	exit 3
}

[ $# -eq 2 ] || die 2 "usage: auto-merge.sh arm|disarm <pr-number>"
MODE="$1"
PR="$2"
case "${MODE}" in arm | disarm) ;; *) die 2 "usage: auto-merge.sh arm|disarm <pr-number>" ;; esac
case "${PR}" in '' | *[!0-9]*) die 2 "not a PR number: ${PR}" ;; esac
command -v gh >/dev/null 2>&1 || die 1 "gh not found"

TAB="$(printf '\t')"

if [ "${MODE}" = disarm ]; then
	v="$(gh pr view "${PR}" --json id,autoMergeRequest \
		--jq '[.id, (.autoMergeRequest != null | tostring)] | @tsv')" || die 1 "cannot read PR #${PR}"
	id="${v%%"${TAB}"*}"
	if [ "${v#*"${TAB}"}" != true ]; then
		printf 'not armed #%s: nothing to disarm\n' "${PR}"
		exit 0
	fi
	gh api graphql -f id="${id}" \
		-f query='mutation($id: ID!) { disablePullRequestAutoMerge(input: {pullRequestId: $id}) { clientMutationId } }' \
		>/dev/null || die 1 "disarming #${PR} failed"
	printf 'disarmed #%s\n' "${PR}"
	exit 0
fi

v="$(gh pr view "${PR}" --json id,state,isDraft,baseRefName,headRefName,headRefOid,reviewDecision \
	--jq '[.id, .state, (.isDraft | tostring), .baseRefName, .headRefName, .headRefOid, .reviewDecision] | @tsv')" ||
	die 1 "cannot read PR #${PR}"
IFS="${TAB}" read -r id state draft base head oid decision <<EOF
${v}
EOF
default="$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)" || die 1 "cannot read the default branch"
local_head="$(git rev-parse HEAD 2>/dev/null)" || die 1 "not in a git checkout"

[ "${state}" = OPEN ] || refuse "the PR is ${state}"
[ "${draft}" = false ] || refuse "a draft PR waits for its author"
case "${head}" in hotfix/*) refuse "a hotfix's merge stays a human step" ;; esac
[ "${base}" = "${default}" ] || refuse "it targets ${base}, not the default branch ${default}"
[ "${oid}" = "${local_head}" ] || refuse "the PR head ${oid} is not this checkout's HEAD"
[ "${decision}" = REVIEW_REQUIRED ] ||
	refuse "review decision is ${decision:-none}; only a PR still awaiting a required approval is armed"

# The heading counts too: an author often keeps only the ticked boxes, and "Security-sensitive" says no drift.
body="$(gh pr view "${PR}" --json body --jq .body)" || die 1 "cannot read the body of PR #${PR}"
flag="$(printf '%s\n' "${body}" | tr -d '\r' | awk '
	/^##?[ \t]/ { if (drift && flag != "") exit; drift = (tolower($0) ~ /drift|review-sensitive/); flag = "" }
	match($0, /^[ \t>]*([-*+]|[0-9]+[.)])[ \t]+\[[ xX]\][ \t]+/) {
		label = substr($0, RLENGTH + 1)
		if (tolower(label) ~ /drift/) drift = 1
		if (flag == "" && substr($0, 1, RLENGTH) !~ /\[ \]/ && tolower(label) !~ /^(n\/a|none)([^a-z]|$)/) flag = label
	}
	END { if (drift && flag != "") { gsub(/[*]/, "", flag); sub(/ - .*/, "", flag); print flag } }')"
[ -z "${flag}" ] || refuse "its drift box \"${flag}\" is ticked, which a reviewer resolves before the merge"

guard="$(gh api "repos/{owner}/{repo}/rules/branches/${base}" \
	--jq '[.[] | select(.type == "pull_request") | .parameters
		| select(.required_approving_review_count >= 1 and .dismiss_stale_reviews_on_push == true)] | length')" ||
	die 1 "cannot read the rules on ${base}"
[ "${guard:-0}" -gt 0 ] ||
	refuse "no ruleset on ${base} both requires an approval and dismisses it on a new push"

root="$(git rev-parse --show-toplevel)" || die 1 "not in a git checkout"
policy="${root}/policy/delivery.yml"
[ -f "${policy}" ] || refuse "no policy/delivery.yml says what a merge deploys"
on_merge="$(sed -n 's/^deploy_on_merge:[[:space:]]*\([^[:space:]#]*\).*/\1/p' "${policy}" | tr -d "\"'")"
last_env="$(awk '
	/^environments:[[:space:]]*\[/ { s = $0; sub(/^[^[]*\[/, "", s); sub(/\].*/, "", s); n = split(s, a, ","); last = a[n]; next }
	/^environments:[[:space:]]*(#.*)?$/ { inl = 1; next }
	inl && /^[[:space:]]*-[[:space:]]/ { s = $0; sub(/^[[:space:]]*-[[:space:]]*/, "", s); sub(/[[:space:]]*#.*/, "", s); last = s; n++; next }
	inl && /^[^[:space:]#]/ { inl = 0 }
	END { gsub(/[[:space:]"\047]/, "", last); if (n >= 2) print last }
' "${policy}")"
case "${on_merge}" in
'') refuse "policy/delivery.yml declares no deploy_on_merge" ;;
prod | production | "${last_env:-//}") refuse "merging ${base} deploys ${on_merge}, production" ;;
esac

if ! out="$(gh api graphql -f id="${id}" -f oid="${oid}" \
	-f query='mutation($id: ID!, $oid: GitObjectID!) { enablePullRequestAutoMerge(input: {pullRequestId: $id, expectedHeadOid: $oid, mergeMethod: SQUASH}) { clientMutationId } }' 2>&1)"; then
	case "$(printf '%s' "${out}" | tr '[:upper:]' '[:lower:]')" in
	*auto*merge*not*allowed* | *not*allowed*auto*merge*)
		refuse "\"Allow auto-merge\" is off for this repository; /steer:setup protect turns it on"
		;;
	*"clean status"*) refuse "nothing is left to wait for; the merge is the reviewer's" ;;
	*"expected head oid"*) refuse "the PR head moved since it was read" ;;
	esac
	die 1 "arming #${PR} failed: ${out}"
fi
printf 'armed #%s: GitHub squash-merges it once it is approved and its checks pass\n' "${PR}"
