# shellcheck shell=sh
# steer hook helper - rule-injection scope predicates.
#
# inject-standards.sh injects the always-on ruleset every session. A rule may
# carry a first-line marker `<!-- steer:inject-when=<token> -->` declaring that
# it is only relevant in a specific repo context; this helper evaluates those
# tokens against the consumer repo so the hook can skip an inapplicable rule
# (e.g. issue-first on a non-GitHub repo) and reclaim that context budget.
#
# Fail-open is the rule here: an always-on safety ruleset must never silently
# DROP a rule on an unreadable signal or an unrecognized token. Every predicate
# degrades to "inject" (return 0) when it cannot prove the rule is out of scope.

# steer_tracker_is_github <repo-root> - true when the repo's /spec/tracker.md
# declares `system: github`. Single source of truth for GitHub-tracker
# detection, shared with the issue-first hooks (check-write-nudges.sh,
# reconcile-issue-first.sh) and the inject-when scope dispatch below.
#
# A polyrepo MEMBER has no local spec/tracker.md - the tracker is product-level
# and lives in the workspace by design (templates/reference/POLYREPO.md), which
# is precisely where all the code sits. Reading the absence as "not GitHub"
# therefore switched issue-first enforcement OFF in exactly those repos: rule
# 36-issue-first stopped injecting and check-write-nudges.sh /
# check-bash-actions.sh / reconcile-issue-first.sh all exited early. So a member
# resolves the workspace's tracker when spec/PRODUCT.md names a local checkout,
# and otherwise degrades to "inject" per this file's fail-open contract - a
# needless nudge is recoverable, a silently-absent gate is not.
steer_tracker_is_github() {
	_root="${1:-.}"
	# An OpenSpec repo keeps the tracker at openspec/steer/tracker.md; everywhere
	# else it is the native spine path (steer_tracker_file, below).
	steer_tracker_file "${_root}"
	_tracker="${STEER_TRACKER_FILE}"
	if [ ! -f "${_tracker}" ]; then
		# Not a member either -> genuinely no tracker declared (single-repo case,
		# unchanged): the rule is provably out of scope.
		[ -f "${_root}/spec/PRODUCT.md" ] || return 1
		_wsr="$(steer_workspace_root "${_root}")" || return 0
		_tracker="${_wsr}/spec/tracker.md"
		[ -f "${_tracker}" ] || return 0
	fi
	# `github\b` (word boundary, as scripts/scan-capabilities.sh uses) so a value
	# that merely STARTS with github (e.g. `system: githubbish`) never matches.
	grep -iq '^[[:space:]]*system:[[:space:]]*github\b' "${_tracker}" 2>/dev/null
}

# steer_workspace_path <repo-root> - prints the OPTIONAL relative path to a local
# workspace checkout, read from spec/PRODUCT.md's `workspace.path`; nothing when
# the file, the key, or the value is absent, or the value is still the unresolved
# "[...]" placeholder. Scoped to the `workspace:` block so an unrelated `path:`
# elsewhere in the pointer can never be mistaken for it. No network and no
# subprocess beyond sed - this file is sourced by every PreToolUse hook.
steer_workspace_path() {
	_pm="${1:-.}/spec/PRODUCT.md"
	[ -f "${_pm}" ] || return 1
	_v="$(sed -n '/^workspace:/,/^[^[:space:]#]/{s/^[[:space:]][[:space:]]*path:[[:space:]]*//p;}' "${_pm}" 2>/dev/null | head -n 1)"
	# Strip a trailing inline comment and surrounding quotes/whitespace, matching
	# steer_tracker_repo's idiom.
	_v="${_v%%#*}"
	_v="$(printf '%s' "${_v}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^"//; s/"$//')"
	case "${_v}" in
	'' | '['*) return 1 ;;
	esac
	printf '%s' "${_v}"
}

# steer_workspace_root <repo-root> - the path to a local workspace checkout this
# member can actually read the product spine from, or non-zero when there is
# none. Returning non-zero is not an error: it is the signal to fall back to the
# GitHub gateway (templates/spec/product.md -> "Resolving the spine").
#
# THE RAW `workspace.path` IS NOT ENOUGH, and both gaps were silent:
#
#   - Worktrees. The value is relative to the checkout it was written against, so
#     it resolves against steer_primary_worktree (see repo-root.sh) rather than a
#     linked worktree's own root. Without that, the recommended `path: ..` points
#     at `<member>/.claude/worktrees` from inside a worktree.
#   - Existence is not workspace-ness. The ladder used to accept any directory
#     that merely EXISTED at the resolved path - and the path above exists. So the
#     member manifest `spec/workspace.yml` must be PRESENT there: that file is
#     what makes a directory a workspace at all (steer_polyrepo_role, below), and
#     requiring it turns a silent read of an empty tree - which reports the
#     product's specs as absent - into a clean gateway fallback.
#
# An absolute `workspace.path` is honoured as given; only a relative one is
# anchored. Subprocess-free beyond the sed in steer_workspace_path.
steer_workspace_root() {
	_wr_root="${1:-.}"
	_wr_rel="$(steer_workspace_path "${_wr_root}")" || return 1
	case "${_wr_rel}" in
	/*) _wr_abs="${_wr_rel}" ;;
	*) _wr_abs="$(steer_primary_worktree "${_wr_root}")/${_wr_rel}" ;;
	esac
	[ -f "${_wr_abs}/spec/workspace.yml" ] || return 1
	printf '%s' "${_wr_abs}"
}

# steer_tracker_repo <repo-root> - prints the tracker's declared `repository:`
# value from spec/tracker.md ("owner/name" for GitHub), or nothing when absent,
# empty, or still the unresolved "[owner/repository]" placeholder.
steer_tracker_repo() {
	steer_tracker_file "${1:-.}"
	_tr="${STEER_TRACKER_FILE}"
	[ -f "${_tr}" ] || return 1
	_v="$(sed -n 's/^[[:space:]]*repository:[[:space:]]*//p' "${_tr}" 2>/dev/null | head -n 1)"
	# Strip a trailing inline comment and surrounding quotes/whitespace.
	_v="${_v%%#*}"
	_v="$(printf '%s' "${_v}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^"//; s/"$//')"
	case "${_v}" in
	'' | '['*) return 1 ;;
	esac
	printf '%s' "${_v}"
}

# NOTE - there is deliberately NO companion helper that derives this repo's own
# "owner/name" from the git remote. Deriving it by parsing `git remote get-url`
# is unreliable in exactly the setups that matter: a `url.<base>.insteadOf`
# rewrite (corporate proxies, ssh-for-https) makes git report a URL with no
# github.com host in it at all, and GitHub Enterprise, a remote not named
# `origin`, and a bare clone each break a host-based parser differently. Every
# one of those failures is a FALSE NEGATIVE - the parser cannot prove a mismatch,
# so the caller keeps `Closes #N` and the silent-non-closure bug survives in the
# environments hardest to debug.
#
# The comparison therefore lives in the skills (`/steer:work`,
# `/steer:tracker-sync`), which resolve the current repo authoritatively via
# `gh repo view --json nameWithOwner` - correct under rewrites, GHE, and any
# remote name - and which are already talking to GitHub anyway. Keeping the `gh`
# call out of this file also preserves its contract: sourced by every PreToolUse
# hook, so no subprocess and no network.

# steer_own_dir <repo-root> <dir> - true when <dir> exists and belongs to THIS
# repo. A polyrepo workspace clones its members inside itself, git-ignored
# (templates/reference/POLYREPO.md), so a bare `[ -d infra ]` there reads another
# repo's tree as this one's and changes with which members are cloned. A dir that
# spec/workspace.yml declares as a member `path:` is therefore not ours.
# Fail-open: no manifest, or no matching `path:`, leaves the plain -d answer.
steer_own_dir() {
	[ -d "$1/$2" ] || return 1
	[ -f "$1/spec/workspace.yml" ] || return 0
	! grep -Eq "^[[:space:]]*(-[[:space:]]+)?path:[[:space:]]*[\"']?(\./)?$2/?[\"']?[[:space:]]*(#.*)?\$" \
		"$1/spec/workspace.yml" 2>/dev/null
}

# steer_repo_does_iac <repo-root> - true when the repo does infrastructure-as-code,
# whether as the whole repo (a root-level Terraform/OpenTofu/Ansible/Pulumi repo,
# the infra profile) OR as a nested `/infra` dir inside an app monorepo. Broader
# than the `has-infra` (nested-`/infra`-only) predicate: a pure Ansible repo keeps
# its playbooks/roles at the root and has no `/infra` dir, so `has-infra` misses it.
# Ground-truth filesystem check. A workspace's `infra` member clone does not count
# (steer_own_dir).
steer_repo_does_iac() {
	_r="${1:-.}"
	steer_own_dir "${_r}" infra && return 0
	[ -f "${_r}/ansible.cfg" ] && return 0
	[ -f "${_r}/site.yml" ] || [ -f "${_r}/site.yaml" ] && return 0
	[ -f "${_r}/Pulumi.yaml" ] && return 0
	[ -d "${_r}/roles" ] && [ -d "${_r}/playbooks" ] && return 0
	# Root-level Terraform / OpenTofu / Terragrunt files. `find` (not a shell glob)
	# so detection is identical under POSIX sh and zsh - an unguarded `for _f in
	# *.tf` aborts the caller under zsh's `nomatch`, and a bare `ls *.tf` leaks a
	# "no matches found" error there.
	find "${_r}" -maxdepth 1 \( -name '*.tf' -o -name '*.hcl' \) 2>/dev/null | grep -q . && return 0
	return 1
}

# steer_polyrepo_role <repo-root> - prints the repo's role in a polyrepo product,
# or nothing when the product lives in a single repo (the overwhelmingly common
# case, and the one that must cost zero always-on bytes):
#
#   workspace  a `spec/workspace.yml` member manifest - this repo hosts THE
#              product `/spec` spine and owns no application code.
#   member     a `spec/PRODUCT.md` pointer - this repo implements part of a
#              product whose spine lives in a sibling workspace repo.
#   (empty)    neither marker -> a single-repo product.
#
# Both markers live under `spec/` on purpose. The manifest is product-level truth
# - which repos this product is made of - so it belongs with the rest of the
# spine, not loose at the root where it would be steer's only unnamespaced root
# file and would sit a rename away from moon's `.moon/workspace.yml`.
#
# Ground-truth filesystem check on two files, mirroring the has-* predicates: the
# topology is derived from disk, never from the CLAUDE.md profile marker, so the
# two can no more disagree here than they can for has-apps / has-infra. A repo
# carrying BOTH files is malformed; workspace wins (the manifest is the stronger,
# harder-to-create signal) and /steer:audit reports the contradiction.
steer_polyrepo_role() {
	_r="${1:-.}"
	[ -f "${_r}/spec/workspace.yml" ] && {
		printf 'workspace'
		return 0
	}
	[ -f "${_r}/spec/PRODUCT.md" ] && {
		printf 'member'
		return 0
	}
	return 1
}

# steer_has_openspec <repo-root> - true when this repo drives its spec spine with
# OpenSpec (Fission-AI) rather than steer's own `spec/features/**` layout.
#
# A bare `openspec/` directory is NOT proof, for the same reason spine.sh refuses
# to read a bare `spec/` as a spine: an empty folder, or an unrelated directory of
# that name, would swap the whole spec-workflow ruleset to a backend the repo does
# not actually use. Require a STRUCTURAL marker `openspec init` writes - the
# generated project brief, or one of the two working directories.
#
# The fail direction matches the has-* predicates beside it rather than this
# file's inject-everything default: no marker -> false -> the OpenSpec rule is
# skipped and steer's native rule 30 governs. That is the safe outcome on an
# unclassifiable repo, because 30 is the rule that ships today.
steer_has_openspec() {
	_r="${1:-.}"
	[ -f "${_r}/openspec/project.md" ] ||
		[ -d "${_r}/openspec/specs" ] ||
		[ -d "${_r}/openspec/changes" ]
}

# steer_tracker_file <repo-root> / steer_decisions_dir <repo-root> - where THIS
# repo keeps the two artifacts OpenSpec does not model. On an OpenSpec repo they
# live under `openspec/steer/`; everywhere else, in the native spine.
#
# The `steer/` segment is not decoration. `openspec/` is written by a third-party
# CLI - `openspec update` regenerates `openspec/AGENTS.md` wholesale and
# `openspec archive` relocates whole change directories - so steer's durable
# artifacts sit in a namespaced subtree that upstream will not claim. A flat
# `openspec/decisions/` would be one OpenSpec release away from a collision.
#
# Resolved from disk via steer_has_openspec, never from a marker file: this file
# already refuses to let a declared value and the filesystem disagree (see
# steer_polyrepo_role), and a repo cannot be half-migrated in the reader's view.
#
# These ASSIGN (STEER_TRACKER_FILE / STEER_DECISIONS_DIR) rather than print. Both
# are reached from the PreToolUse hot path via steer_tracker_is_github, where a
# command substitution would fork a subshell on every single tool call - the cost
# this file's header warns about. Assignment keeps them the one definition of
# each path without paying for it.
steer_tracker_file() {
	_r="${1:-.}"
	if steer_has_openspec "${_r}"; then
		STEER_TRACKER_FILE="${_r}/openspec/steer/tracker.md"
	else
		STEER_TRACKER_FILE="${_r}/spec/tracker.md"
	fi
}

# shellcheck disable=SC2034  # STEER_DECISIONS_DIR is read by callers that source
# this file (scripts/workspace-snapshot.sh), not within it.
steer_decisions_dir() {
	_r="${1:-.}"
	if steer_has_openspec "${_r}"; then
		STEER_DECISIONS_DIR="${_r}/openspec/steer/decisions"
	else
		STEER_DECISIONS_DIR="${_r}/spec/decisions"
	fi
}

# steer_app_docs_dir <repo-root> - the app guide (how to use/operate the
# product). Living documentation, not a spec artifact, and OpenSpec models it no
# more than it models the ADR log - so it follows the same rule.
#
# This one is not cosmetic: scripts/scan-capabilities.sh reports the
# `app-knowledge-docs` capability from this path, and /steer:sync REPAIRS an
# `absent` capability by creating the file. Left pointing at `spec/app/`, sync
# would recreate a stray `spec/` on the very repo that just moved out of it.
# shellcheck disable=SC2034  # read by sourcing callers (scan-capabilities.sh).
steer_app_docs_dir() {
	_r="${1:-.}"
	if steer_has_openspec "${_r}"; then
		STEER_APP_DOCS_DIR="${_r}/openspec/steer/app"
	else
		STEER_APP_DOCS_DIR="${_r}/spec/app"
	fi
}

# steer_tracker_rel <repo-root> - the tracker's path RELATIVE to the repo root,
# for user-facing text. The nudges name the file they are enforcing; naming a
# path the repo does not have teaches the reader the wrong location, so the
# strings interpolate this rather than hard-coding `spec/tracker.md`.
# shellcheck disable=SC2034  # read by sourcing callers (the nudge hooks).
steer_tracker_rel() {
	_r="${1:-.}"
	steer_tracker_file "${_r}"
	STEER_TRACKER_REL="${STEER_TRACKER_FILE#"${_r}"/}"
}

# steer_automation_optin <repo-root> - true when this repo has DECLARED that it
# runs steer's autonomous-loop machinery, by shipping `policy/automation.yml`
# with `loops: true`. Absent or false -> false, and rule 53 stays out of the
# always-on payload.
#
# Opt-in, and therefore the one predicate in this file that fails CLOSED. The
# fail-open contract above protects safety rules that every repo needs; rule 53
# is the opposite shape - it governs machinery a repo only has once it has asked
# for it, so injecting it by default would charge every consumer for a feature
# almost none of them run. A repo that wants the rule declares the file.
steer_automation_optin() {
	_af="${1:-.}/policy/automation.yml"
	[ -f "${_af}" ] || return 1
	grep -Eq '^[[:space:]]*loops:[[:space:]]*(true|yes|on)[[:space:]]*(#.*)?$' "${_af}" 2>/dev/null
}

# steer_org_pack <repo-root> - prints the org pack this repo follows, read from
# `policy/org.yml`'s `pack:` key. Prints `e22` when the file, the key or the
# value is absent.
#
# ABSENT MEANS e22 BY DESIGN. The org pack exists so a consumer outside Element
# 22 can drop the house stack, commands and secret-store defaults without
# arguing with a rule - but every repo that exists today was bootstrapped
# against those defaults, and an upgrade that silently stopped delivering them
# would be a regression dressed as a feature. So the default is the status quo
# and opting OUT is the deliberate edit.
steer_org_pack() {
	_op="${1:-.}/policy/org.yml"
	if [ -f "${_op}" ]; then
		_v="$(sed -n 's/^[[:space:]]*pack:[[:space:]]*//p' "${_op}" 2>/dev/null | head -n 1)"
		_v="${_v%%#*}"
		_v="$(printf '%s' "${_v}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/^"//; s/"$//')"
		case "${_v}" in
		'' | '['*) ;;
		*)
			printf '%s' "${_v}"
			return 0
			;;
		esac
	fi
	printf 'e22'
}

# steer_inject_when_one <token> <repo-root> - true / false for a SINGLE
# inject-when predicate. An unknown token -> fail-open (true), so a typo'd marker
# never silently removes a rule from the always-on context.
steer_inject_when_one() {
	case "$1" in
	tracker-github) steer_tracker_is_github "$2" ;;
	has-infra) steer_own_dir "$2" infra ;;
	has-iac) steer_repo_does_iac "$2" ;;
	has-apps) steer_own_dir "$2" apps || [ -f "$2/package.json" ] || [ -f "$2/pnpm-workspace.yaml" ] ;;
	has-compose) [ -f "$2/compose.yaml" ] || [ -f "$2/compose.yml" ] ||
		[ -f "$2/docker-compose.yaml" ] || [ -f "$2/docker-compose.yml" ] ;;
	has-openspec) steer_has_openspec "$2" ;;
	automation-optin) steer_automation_optin "$2" ;;
	org-e22) [ "$(steer_org_pack "$2")" = "e22" ] ;;
	# polyrepo - true in EITHER role (workspace host or member); a single-repo
	# product matches neither and pays nothing. NOTE: no rule currently carries
	# `inject-when=polyrepo`, so this arm is not reachable from the inject loop.
	# That is deliberate, not an oversight: the ruleset is capped on its on-disk
	# total, which every consumer pays even for a rule scoped to a minority of
	# repos, so the topology is delivered by orient-session.sh (a SessionStart
	# note) and /steer:reference polyrepo instead. The predicate is kept because
	# the has-* tokens beside it are evaluated the same way and a future scoped
	# rule must not have to reintroduce it. Do NOT document a `21-polyrepo` rule
	# on the strength of this token - there isn't one.
	polyrepo) steer_polyrepo_role "$2" >/dev/null ;;
	has-workspace-manifest) [ -f "$2/spec/workspace.yml" ] ;;
	has-product-pointer) [ -f "$2/spec/PRODUCT.md" ] ;;
	# code-project - true in 'code' work mode. The knowledge-vs-code decision is
	# made ONCE in inject-standards.sh (steer_work_mode) and a knowledge folder
	# skips EVERY marked rule in the inject loop before this predicate is reached,
	# so by the time this arm runs we are in code mode -> always inject. (The `*)`
	# default below would also inject; the explicit arm documents the token.)
	code-project) return 0 ;;
	# advisory - false here: only the inject loop's advisory branch admits it, so
	# in code mode `code-project|advisory` rests on its code-project arm.
	advisory) return 1 ;;
	*) return 0 ;;
	esac
}

# steer_declared_mode <cwd> - prints the STEER_MODE the project declared in
# `.claude/settings.local.json` (`env.STEER_MODE`), or nothing. The file is read
# directly, never the STEER_MODE env var: Claude Code fixes a hook's env at
# launch, so leaving advisory mode would not take effect until a restart.
steer_declared_mode() {
	_dm_root="$(steer_repo_root "${1:-.}" 2>/dev/null)" || _dm_root="${1:-.}"
	sed -n 's/.*"STEER_MODE"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
		"${_dm_root}/.claude/settings.local.json" 2>/dev/null | head -1
}

# steer_work_mode <cwd> - prints 'advisory', 'code' or 'knowledge'.
#
# 'advisory' is never inferred: it is emitted only when the project declares
# STEER_MODE=advisory (steer_declared_mode) - the guest case, a repo steer does
# not manage (an external review, planning against someone else's code). It
# injects the unmarked core plus the rules marked `advisory`, under a guest
# banner, and the bootstrap and issue-first nudges stay silent. Declaring it is
# `/steer:setup advisory`.
#
# 'knowledge' is emitted ONLY when we are confident this is a non-code
# knowledge-work folder - the typical Claude Cowork case where a product owner
# opens a connected folder of specs/docs that is NOT a git repo. In that mode
# inject-standards.sh injects only the lean, PO-relevant ruleset (it skips every
# rule that carries an inject-when marker) and orient-session.sh confirms, in
# plain language, that standards are active.
#
# 'code' is the fail-safe default: a git work tree (here or any ancestor) OR any
# code/config marker - a manifest/build/IaC file OR a loose SOURCE file (*.py,
# *.js, ...) - within cwd (maxdepth 2) OR any error/doubt -> 'code', i.e. the full
# ruleset. Per this file's contract we never silently DROP a rule on an
# unreadable signal, so every uncertain path resolves to 'code'. The source-file
# extensions matter because a non-git code folder may carry no manifest at all
# (loose scripts) - manifest-only detection would mis-classify it as knowledge.
# Residual limitation: a non-git code project whose ONLY markers sit deeper than
# maxdepth 2 still reads as knowledge - open it as a git repo (or add a manifest)
# to get the full ruleset.
#
# POSIX sh, no jq. Computed once per session (SessionStart), not on a hot path.
# `find` (never a shell glob - a bare `*.tf` aborts the caller under zsh nomatch);
# no `-L`, so symlinks are not followed. Note: `spec/` is deliberately NOT a code
# marker - a knowledge folder is exactly where a /spec spine may live.
steer_work_mode() {
	_cwd="${1:-.}"
	[ "$(steer_declared_mode "${_cwd}")" = "advisory" ] && {
		printf 'advisory'
		return 0
	}
	# A git work tree at cwd or above -> treat as a code project.
	steer_repo_root "${_cwd}" >/dev/null 2>&1 && {
		printf 'code'
		return 0
	}
	# No git. Scan shallowly for code/config markers - manifests, build/IaC files,
	# AND loose source files. Capture find's own exit status (command substitution
	# propagates it) so a find ERROR fails safe to 'code' rather than being
	# mistaken for "no markers found".
	_markers="$(find "${_cwd}" -maxdepth 2 \( \
		-type f \( \
		-name 'package.json' -o -name 'pnpm-workspace.yaml' -o -name 'mise.toml' \
		-o -name 'pyproject.toml' -o -name 'go.mod' -o -name 'Cargo.toml' \
		-o -name 'pom.xml' -o -name 'build.gradle' -o -name 'build.gradle.kts' \
		-o -name 'Gemfile' -o -name 'requirements.txt' -o -name '*.csproj' \
		-o -name '*.tf' -o -name '*.hcl' -o -name 'ansible.cfg' -o -name 'Pulumi.yaml' \
		-o -name 'compose.yaml' -o -name 'compose.yml' -o -name 'Dockerfile' \
		-o -name 'Makefile' \
		-o -name '*.py' -o -name '*.js' -o -name '*.ts' -o -name '*.tsx' \
		-o -name '*.jsx' -o -name '*.go' -o -name '*.rs' -o -name '*.java' \
		-o -name '*.rb' -o -name '*.php' -o -name '*.c' -o -name '*.h' \
		-o -name '*.cpp' -o -name '*.cs' -o -name '*.swift' -o -name '*.kt' \
		-o -name '*.sh' -o -name '*.sql' -o -name '*.vue' -o -name '*.svelte' \) \
		-o -type d \( -name 'src' -o -name 'infra' -o -name '.claude-plugin' \) \
		\) 2>/dev/null)" || {
		printf 'code'
		return 0
	}
	[ -n "${_markers}" ] && {
		printf 'code'
		return 0
	}
	printf 'knowledge'
}

# steer_inject_when_ok <token-expr> <repo-root> - true (inject the rule) / false
# (skip it) for a rule's inject-when marker. <token-expr> is one predicate, or
# several composed two ways:
#
#   `a|b`  OR  - inject when ANY arm holds (has-iac|has-apps: the deployment
#                rule applies to infra and app/service repos alike).
#   `a&b`  AND - inject when EVERY arm holds (has-iac&org-e22: the org pack's
#                IaC stack, delivered only to an IaC repo that follows the pack).
#
# AND binds loosest, so `a&b|c` reads as `a AND (b OR c)` - the shape the rules
# actually need, since a scoped org-pack rule is "this repo trait, and this pack".
# Empty root -> fail-open (inject), so a missing cwd never silently removes a rule.
steer_inject_when_ok() {
	_token="$1"
	_root="${2:-}"
	[ -n "${_root}" ] || return 0
	_save_ifs="${IFS}"
	IFS='&'
	for _and in ${_token}; do
		IFS="${_save_ifs}"
		steer_inject_when_any "${_and}" "${_root}" || {
			IFS="${_save_ifs}"
			return 1
		}
		IFS='&'
	done
	IFS="${_save_ifs}"
	return 0
}

# steer_inject_when_any <or-expr> <repo-root> - one AND arm: true when any
# `|`-joined predicate in it holds.
steer_inject_when_any() {
	_any_token="$1"
	_any_root="$2"
	_any_ifs="${IFS}"
	IFS='|'
	for _t in ${_any_token}; do
		IFS="${_any_ifs}"
		steer_inject_when_one "${_t}" "${_any_root}" && return 0
		IFS='|'
	done
	IFS="${_any_ifs}"
	return 1
}
