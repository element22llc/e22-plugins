#!/usr/bin/env sh
# scan-capabilities.sh - read-only capability-prerequisite detector for
# /steer:sync's capability-repair step (templates/reference/CAPABILITIES.md).
#
# WHAT IT READS
#   $1  repo-root        - a managed repo to inspect (default: ".")
#   $2  plugin-root      - the plugin source for byte-identical comparisons
#                          (default: $CLAUDE_PLUGIN_ROOT, else this script's
#                          parent dir). Needed only for `verbatim` capabilities.
#
# WHAT IT COMPARES
#   For each capability in CAPABILITIES.md it checks WHOLE-FILE presence and a
#   literal WIRED-WHEN marker (a `grep` token that proves the capability is
#   actually enabled, not just that the file exists). Verbatim files
#   (the version-pin scripts, scripts/ci-lib.sh) are compared byte-for-byte (`cmp`)
#   against their plugin source. Stack/tracker conditionality that the helper can resolve
#   deterministically (Node vs Python stack; GitHub-Issues tracker) is folded in
#   as `n/a`; anything needing judgment (does this product need backing
#   services?) is reported raw and left to the skill - the same over-report ->
#   skill-prunes division as template-reconcile.sh.
#
# WHETHER IT MODIFIES ANYTHING
#   No. It only reads the repo + plugin source and writes status lines to stdout.
#   Nothing is written outside stdout/stderr; the repo is never touched.
#
# OUTPUT (stdout)
#   One TAB-separated line per capability:  <id>\t<status>\t<files>
#   plus two fingerprint lines:             stack\t<node|python|polyglot|none>\t-
#                                           profile\t<profile>\tCLAUDE.md
#   status in present-wired | absent | mis-wired | disabled | n/a
#     present-wired  file(s) present AND the wired-when marker holds
#     absent         a required file is missing
#     mis-wired      file present but the capability is not actually enabled
#                    (no marker, or a verbatim copy drifted from the plugin)
#     disabled       deliberately turned off in-repo (respected, never repaired)
#     n/a            the capability's conditional predicate does not apply here
#   A gap (absent / mis-wired) is reported on STDOUT, NEVER via a nonzero exit,
#   so a skill running this through a tool's Bash wrapper does not see a normal
#   "gaps found" run reported as a failure.
#
# EXIT CODES
#   0  ran OK - read stdout for the per-capability verdicts.
#   2  usage error - too many arguments.
#   3  repo-root is missing or unreadable.
#
# SECURITY: read-only; never executes repo content; no network; no jq.
#   Diagnostics name the path + capability id, never file contents.
#
# Usage:
#   sh scan-capabilities.sh [repo-root] [plugin-root]
#
# NOTE: this helper is plugin-internal (a /steer:sync tool). It is deliberately
# NOT shipped into consumer repos, so it carries no byte-identical-copy
# obligation. Keep the capability set here in lockstep with CAPABILITIES.md.

set -u

usage() {
	echo "usage: scan-capabilities.sh [repo-root] [plugin-root]" >&2
	exit 2
}

[ "$#" -le 2 ] || usage

ROOT="${1:-.}"
HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
PLUGIN="${2:-${CLAUDE_PLUGIN_ROOT:-${HERE%/scripts}}}"

[ -d "$ROOT" ] && [ -r "$ROOT" ] || {
	echo "scan-capabilities: cannot read repo-root: $ROOT" >&2
	exit 3
}

# Tracker path resolution is shared with the hooks - an OpenSpec repo keeps the
# declaration at openspec/steer/tracker.md. Sourced rather than re-tested here so
# this script and steer_tracker_is_github can never disagree about which file
# decides "GitHub-Issues tracker". Missing lib (a partial install) degrades to
# the native path rather than aborting the scan.
if [ -r "${PLUGIN}/hooks/lib/scope.sh" ]; then
	# shellcheck source=/dev/null
	. "${PLUGIN}/hooks/lib/scope.sh"
	steer_tracker_file "$ROOT"
	steer_app_docs_dir "$ROOT"
	STEER_APP_DOCS_REL="${STEER_APP_DOCS_DIR#"$ROOT"/}"
else
	STEER_TRACKER_FILE="$ROOT/spec/tracker.md"
	STEER_APP_DOCS_REL="spec/app"
fi

emit() { printf '%s\t%s\t%s\n' "$1" "$2" "$3"; }

# Literal marker present in a file? (read-only; missing file -> false)
has() { [ -f "$ROOT/$1" ] && grep -q "$2" "$ROOT/$1" 2>/dev/null; }
exists() { [ -e "$ROOT/$1" ]; }

# --- stack fingerprint (drives Node/Python conditionality) ---
_node=false
_py=false
{ [ -f "$ROOT/package.json" ] || [ -f "$ROOT/pnpm-workspace.yaml" ]; } && _node=true
# The last test is CI's own (steer_ci_has_python): an app under apps/ counts here too.
{ [ -f "$ROOT/pyproject.toml" ] || ls "$ROOT"/*/pyproject.toml >/dev/null 2>&1 ||
	git -C "$ROOT" ls-files '*/pyproject.toml' 2>/dev/null | grep -q .; } && _py=true
if $_node && $_py; then
	stack=polyglot
elif $_node; then
	stack=node
elif $_py; then
	stack=python
else
	stack=none
fi
emit "stack" "$stack" "-"

# --- profile fingerprint (informational) - the repo profile from the CLAUDE.md
# `## Profile` marker; absent -> app (back-compat). Capabilities are conditioned
# on the `stack` fingerprint above (stack=none already drops node-tooling /
# worktree-port-isolation to n/a for infra), NOT re-gated on profile - this emit
# is for reporting (sync, /steer:report) only. Reuse the canonical reader in
# hooks/lib/repo-root.sh so this never drifts from the hook-side parser (same
# anchoring + case handling - single source of truth).
profile=app
if [ -f "$PLUGIN/hooks/lib/repo-root.sh" ]; then
	# shellcheck source=/dev/null
	. "$PLUGIN/hooks/lib/repo-root.sh"
	profile="$(steer_repo_profile "$ROOT")"
fi
emit "profile" "$profile" "CLAUDE.md"

# --- plugin-enabled-local - local sessions load steer ---
# A `false` value is a deliberate opt-off and is respected, never repaired.
F=".claude/settings.json"
if ! exists "$F"; then
	emit "plugin-enabled-local" "absent" "$F"
elif grep -Eq '"steer@e22-plugins"[[:space:]]*:[[:space:]]*false' "$ROOT/$F" 2>/dev/null; then
	emit "plugin-enabled-local" "disabled" "$F"
elif grep -Eq '"steer@e22-plugins"[[:space:]]*:[[:space:]]*true' "$ROOT/$F" 2>/dev/null; then
	emit "plugin-enabled-local" "present-wired" "$F"
else
	emit "plugin-enabled-local" "mis-wired" "$F"
fi

# --- delivery-mode-declared - explicit delivery mode in CLAUDE.md ---
# The commit-autonomy + issue-first hooks read a `steer:delivery-mode=` marker on
# the product CLAUDE.md and FAIL OPEN to pr-flow when it is absent - so a repo
# bootstrapped before the marker existed runs implicit pr-flow and the solo-trunk
# choice is never surfaced. Wired only when the marker is explicitly present; an
# absent CLAUDE.md is a deeper problem and reported as such. Always applies (every
# managed repo has a CLAUDE.md and runs in some delivery mode). The repair is a
# human decision (which mode) - the skill proposes, never picks one.
F="CLAUDE.md"
if ! exists "$F"; then
	emit "delivery-mode-declared" "absent" "$F"
elif has "$F" "steer:delivery-mode="; then
	emit "delivery-mode-declared" "present-wired" "$F"
else
	emit "delivery-mode-declared" "mis-wired" "$F"
fi

# --- agents-md-imported - Claude Code still reads the team's AGENTS.md ---
# Claude Code reads AGENTS.md only when no CLAUDE.md exists, so the CLAUDE.md the
# bootstrap writes silences a team AGENTS.md unless it imports it. steer's own
# pointer block is not team content. The import must be a bare line: an `@path`
# in backticks or a code block is not evaluated.
F="AGENTS.md"
ai_files="$F,CLAUDE.md"
if ! exists "$F" || ! exists "CLAUDE.md" ||
	! awk '/^<!-- steer-agents-pointer:start/{p=1} !p && NF{t=1} /^<!-- steer-agents-pointer:end -->/{p=0} END{exit !t}' \
		"$ROOT/$F" 2>/dev/null; then
	emit "agents-md-imported" "n/a" "$ai_files"
elif grep -Eq '^@(\./)?AGENTS\.md[[:space:]]*$' "$ROOT/CLAUDE.md" 2>/dev/null; then
	emit "agents-md-imported" "present-wired" "$ai_files"
else
	emit "agents-md-imported" "mis-wired" "$ai_files"
fi

# --- codebase-map-pointer - sessions read ARCHITECTURE.md before exploring ---
# The `## Codebase map` section of the product CLAUDE.md is what sends a session
# (and the explore subagents it briefs) to ARCHITECTURE.md; additive template
# reconciliation does not walk CLAUDE.md, so this row is its backfill path.
# n/a without a root ARCHITECTURE.md or a CLAUDE.md to splice into.
F="CLAUDE.md"
if ! exists "$F" || ! exists "ARCHITECTURE.md"; then
	emit "codebase-map-pointer" "n/a" "$F"
elif grep -q '^## Codebase map' "$ROOT/$F" 2>/dev/null; then
	emit "codebase-map-pointer" "present-wired" "$F"
else
	emit "codebase-map-pointer" "mis-wired" "$F"
fi

# --- app-knowledge-docs - the app guide (how to use/operate the product) ---
# The layout reference (CONVENTIONS.md), `rules/30-spec.md` -> Living documentation,
# `50-done.md`, the PR
# template, and the scaffold `ARCHITECTURE.md` all reference `/spec/app/`
# UNCONDITIONALLY, but the guide is instantiated from a spec template
# (`templates/spec/app-docs.md`), not copied as a static scaffold file - so a
# repo bootstrapped before init reliably created it, or by an init run that
# skipped the step, is left with dangling references that additive reconciliation
# can never repair (it only splices into files that already exist). Presence of
# the index IS the capability; the sync repair creates it from the app-docs
# template. Always applies - a stub is valid, like an empty `decisions/`.
# On an OpenSpec repo the guide lives at openspec/steer/app/ - reported from the
# resolved path, because sync REPAIRS an `absent` capability by creating the
# file and would otherwise recreate a stray spec/ there.
F="${STEER_APP_DOCS_REL}/README.md"
if exists "$F"; then
	emit "app-knowledge-docs" "present-wired" "$F"
else
	emit "app-knowledge-docs" "absent" "$F"
fi

# --- in-ci-plugin-loading - @claude CI runs under steer standards ---
# Wired only via the action's plugin_marketplaces input; an enabledPlugins block
# does NOT count (trust-dialog gated, no-ops in headless CI).
F=".github/workflows/claude.yml"
if ! exists "$F"; then
	emit "in-ci-plugin-loading" "absent" "$F"
elif has "$F" "plugin_marketplaces"; then
	emit "in-ci-plugin-loading" "present-wired" "$F"
else
	emit "in-ci-plugin-loading" "mis-wired" "$F"
fi

# --- version-pin-enforcement - policy + verbatim scanner scripts ---
# the dates and the scripts are contractually byte-identical to the plugin source.
P_POLICY="policy/versions.yml"
P_EOL="policy/eol.yml"
P_SCAN="scripts/scan-version-pins.sh"
P_LIB="scripts/version-policy.sh"
vp_files="$P_POLICY,$P_EOL,$P_SCAN,$P_LIB"
if ! exists "$P_POLICY"; then
	emit "version-pin-enforcement" "absent" "$vp_files"
elif ! exists "$P_SCAN" || ! exists "$P_LIB"; then
	emit "version-pin-enforcement" "mis-wired" "$vp_files"
elif ! cmp -s "$ROOT/$P_SCAN" "$PLUGIN/scripts/scan-version-pins.sh" 2>/dev/null ||
	! cmp -s "$ROOT/$P_LIB" "$PLUGIN/hooks/lib/version-policy.sh" 2>/dev/null ||
	! cmp -s "$ROOT/$P_EOL" "$PLUGIN/policy/eol.yml" 2>/dev/null; then
	# A drifted verbatim copy: present but no longer enforces the current policy.
	emit "version-pin-enforcement" "mis-wired" "$vp_files"
else
	emit "version-pin-enforcement" "present-wired" "$vp_files"
fi

# --- agent-surface-current - non-Claude agents read the CURRENT standards ---
# Generated artifacts, contractually byte-identical to the plugin source. Three
# families: the Copilot-only files under .github/, the cross-tool .agents/skills/
# tree (Agent Skills format - Copilot, Cursor, Gemini CLI and Codex all discover
# it), and the AGENTS.md block pointing Codex & co. at the standards. Support is
# opt-in at bootstrap, so a repo that never installed it is n/a - never
# "absent", or sync would install a surface nobody asked for.
CPI=".github/copilot-instructions.md"
cp_files="$CPI,.agents/skills,.github/agents,.github/instructions,AGENTS.md"
if ! exists "$CPI"; then
	emit "agent-surface-current" "n/a" "$cp_files"
elif ! exists ".agents/skills"; then
	# Instructions installed but the skill surface never was: half-wired. Also the
	# state a repo lands in until the .github/prompts -> .agents/skills migration runs.
	emit "agent-surface-current" "mis-wired" "$cp_files"
else
	_cp_drift=false
	cmp -s "$ROOT/$CPI" "$PLUGIN/templates/github/copilot-instructions.md" 2>/dev/null ||
		_cp_drift=true
	# Every plugin-side generated file must exist downstream and match byte-for-byte.
	for _d in agents instructions; do
		for _f in "$PLUGIN/templates/github/$_d"/*; do
			[ -f "$_f" ] || continue
			_b=$(basename "$_f")
			cmp -s "$_f" "$ROOT/.github/$_d/$_b" 2>/dev/null || _cp_drift=true
		done
	done
	# The skills tree is nested (skill dir + colocated supporting files), so walk
	# it rather than globbing one level.
	_src="$PLUGIN/templates/agents/skills"
	if [ -d "$_src" ]; then
		while IFS= read -r _f; do
			[ -n "$_f" ] || continue
			_rel=${_f#"$_src"/}
			cmp -s "$_f" "$ROOT/.agents/skills/$_rel" 2>/dev/null || _cp_drift=true
		done <<-EOF
			$(find "$_src" -type f 2>/dev/null)
		EOF
	fi
	# A retired artifact left behind is drift too: .github/prompts/steer-*.prompt.md
	# was the previous skill surface and must not linger alongside .agents/skills/.
	# Key this on STEER'S OWN files, not on the directory: the migration deliberately
	# leaves a team-authored prompt file - and the directory around it - in place, so
	# testing the directory reported permanent, unrepairable drift against a repo that
	# had followed the migration exactly. Written as a loop with an existence test so
	# an unmatched glob (which stays literal in POSIX sh) doesn't count as a hit, and
	# so the absent case doesn't leave a non-zero status behind.
	for _pf in "$ROOT"/.github/prompts/steer-*.prompt.md; do
		[ -e "$_pf" ] || continue
		_cp_drift=true
		break
	done
	# AGENTS.md may be the team's own file, so only steer's marked block is compared,
	# never the whole file.
	awk '/^<!-- steer-agents-pointer:start/{p=1} p{print} /^<!-- steer-agents-pointer:end -->/{p=0}' \
		"$ROOT/AGENTS.md" 2>/dev/null |
		cmp -s - "$PLUGIN/templates/agents/agents-pointer.md" || _cp_drift=true
	if $_cp_drift; then
		emit "agent-surface-current" "mis-wired" "$cp_files"
	else
		emit "agent-surface-current" "present-wired" "$cp_files"
	fi
fi

# --- drift-gate - CI hygiene stage + the mise tasks behind it + PR-template checklists ---
# Two wired spellings, both valid. CURRENT: ci.yml delegates each step to a
# `mise run ci:*` task, so the hygiene stage (and the version-pin scanner it
# runs) lives in scripts/ci-hygiene.sh - the workflow no longer names the
# scanner at all, and the tasks + scripts must be present or every PR fails.
# LEGACY: a repo that predates that still carries the inlined scanner step; it
# is wired, not broken, and the MIGRATIONS ledger moves it forward. A workspace
# (spine host) spells every task `ws:`-prefixed, so a workspace still running the
# core ci.yml's unprefixed tasks is mis-wired.
dg_p=""
if exists "spec/workspace.yml"; then dg_p="ws:"; fi
F=".github/workflows/ci.yml"
PRT=".github/pull_request_template.md"
MT="mise.toml"
CIH="scripts/ci-hygiene.sh"
CIL="scripts/ci-lib.sh"
dg_files="$F,$PRT,$MT,$CIH,$CIL"
# The project config files mise reads whose config_root is the repo root, highest
# precedence first.
dg_cfgs=""
for _c in .mise.toml mise.toml mise/config.toml .mise/config.toml .config/mise.toml .config/mise/config.toml; do
	[ -f "$ROOT/$_c" ] && dg_cfgs="$dg_cfgs
$_c"
done
# mise reads task includes from `[task_config] includes` when the key is set (even
# to nothing loadable), else from its default dirs. Each holds file tasks and TOML
# files whose top-level tables are tasks. `@` marks that the key was found; only the
# first config file that sets it counts, since mise never merges two lists.
dg_incs="$(printf '%s\n' "$dg_cfgs" | while IFS= read -r _c; do
	[ -n "$_c" ] || continue
	_o="$(awk '
	/^[[:space:]]*\[/ { sect = $0; sub(/#.*/, "", sect); gsub(/[[:space:]]/, "", sect) }
	(sect == "[task_config]" && /^[[:space:]]*includes[[:space:]]*=/) ||
		(sect == "" && /^[[:space:]]*task_config\.includes[[:space:]]*=/) { on = 1; print "@" }
	on {
		s = $0
		sub(/#.*/, "", s)
		if (index(s, "]")) on = 0
		while (match(s, /["\047][^"\047]*["\047]/)) { print substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
	}
' "$ROOT/$_c" 2>/dev/null)"
	if [ "${_o#@}" != "$_o" ]; then
		printf '%s\n' "$_o"
		break
	fi
done | sed 's|^{{[[:space:]]*config_root[[:space:]]*}}/||; s|^\./||' | grep -Ev '^/|\.\.')"
case "$dg_incs" in
@*) dg_incs="${dg_incs#@}" ;;
*) dg_incs="$(printf '%s\n' mise-tasks .mise-tasks mise/tasks .mise/tasks .config/mise/tasks)" ;;
esac
dg_tomls=""
while IFS= read -r _i; do
	case "$_i" in
	"") ;;
	*.toml)
		# Unquoted on purpose: an include may be a glob such as tasks/*.toml.
		# shellcheck disable=SC2086
		for _t in "$ROOT"/$_i; do
			[ -f "$_t" ] && dg_tomls="$dg_tomls
${_t#"$ROOT"/}"
		done
		;;
	*)
		while IFS= read -r _t; do
			[ -n "$_t" ] && dg_tomls="$dg_tomls
${_t#"$ROOT"/}"
		done <<-FIND
			$(find "$ROOT/$_i" -type f -name '*.toml' 2>/dev/null)
		FIND
		;;
	esac
done <<-EOF
	$dg_incs
EOF
dg_defs="$dg_cfgs
$dg_tomls"
# A mise task: a [tasks.<name>] table or inline entry in a config file, a top-level
# table or inline entry in an include, or a file task. Never asked of mise itself: in a
# trusted repo that evaluates its config, and this scanner never executes repo content.
dg_task() {
	_tp="$(printf '%s' "$1" | tr ':' '/')"
	while IFS= read -r _d; do
		[ -n "$_d" ] &&
			grep -Eq "^[[:space:]]*(\[[[:space:]]*tasks\.[\"']?$1[\"']?[[:space:]]*\]|[\"']?$1[\"']?[[:space:]]*=)" "$ROOT/$_d" 2>/dev/null && return 0
	done <<-EOF
		$dg_cfgs
	EOF
	# mise drops a script extension (any case) from a file task's name, keeps any
	# other, and names a dir's _default after the dir.
	while IFS= read -r _i; do
		[ -n "$_i" ] || continue
		for _f in "$_tp" "$_tp/_default"; do
			[ -f "$ROOT/$_i/$_f" ] && return 0
			for _g in "$ROOT/$_i/$_f".*; do
				[ -f "$_g" ] || continue
				case "$(printf '%s' "${_g#"$ROOT/$_i/$_f".}" | tr '[:upper:]' '[:lower:]')" in
				sh | bash | zsh | ksh | fish | nu | ps1 | cmd | bat | exe | com | vbs | py | rb | pl | php | lua | js | mjs | cjs | ts | mts) return 0 ;;
				esac
			done
		done
	done <<-EOF
		$dg_incs
	EOF
	while IFS= read -r _d; do
		[ -n "$_d" ] &&
			grep -Eq "^[[:space:]]*(\[[[:space:]]*[\"']?$1[\"']?[[:space:]]*\]|[\"']?$1[\"']?[[:space:]]*=)" "$ROOT/$_d" 2>/dev/null && return 0
	done <<-EOF
		$dg_tomls
	EOF
	return 1
}
# What CI runs: ci.yml plus each repo script it names, one hop. A script's comment
# lines are dropped: the stage scripts' headers name the `mise run` task calling them.
dg_ci_text() {
	cat "$ROOT/$F" 2>/dev/null
	grep -oE '[A-Za-z0-9_./-]+\.sh' "$ROOT/$F" 2>/dev/null | sed 's|^\./||' | sort -u |
		while IFS= read -r _s; do
			case "$_s" in /* | *..*) continue ;; esac
			[ -f "$ROOT/$_s" ] && sed '/^[[:space:]]*#/d' "$ROOT/$_s"
		done
}
dg_reach="$(dg_ci_text)"
reaches() { printf '%s\n' "$dg_reach" | grep -Eq "$1"; }
# Every stage CI runs is a task, `check` and `ci` exist, and every scripts/ci-*.sh
# CI or a task file names is on disk.
dg_wired() {
	dg_task "${dg_p}check" && dg_task "${dg_p}ci" && exists "$CIL" || return 1
	_gap="$(
		printf '%s\n' "$dg_reach" | grep -oE "mise run( --?[a-z-]+)* ${dg_p}ci:[a-z][a-z-]*" | sed 's/.* //' | sort -u |
			while read -r _st; do dg_task "${_st}" || echo "${_st}"; done
		{
			printf '%s\n' "$dg_reach"
			printf '%s\n' "$dg_defs" | while IFS= read -r _d; do cat "$ROOT/$_d" 2>/dev/null; done
		} | grep -oE 'scripts/ci-[a-z-]+\.sh' | sort -u |
			while read -r _sc; do exists "${_sc}" || echo "${_sc}"; done
	)"
	[ -z "${_gap}" ]
}
if ! exists "$F"; then
	emit "drift-gate" "absent" "$dg_files"
elif ! exists "$PRT"; then
	emit "drift-gate" "mis-wired" "$dg_files"
elif exists "$CIL" && ! cmp -s "$ROOT/$CIL" "$PLUGIN/templates/scaffold/$CIL" 2>/dev/null; then
	# Verbatim, and a legacy ci.yml sources it too: a drifted copy keeps bugs already fixed here (#1206).
	emit "drift-gate" "mis-wired" "$dg_files"
elif reaches "mise run( --?[a-z-]+)* ${dg_p}ci:hygiene([^a-z:-]|\$)"; then
	if dg_wired; then
		emit "drift-gate" "present-wired" "$dg_files"
	else
		emit "drift-gate" "mis-wired" "$dg_files"
	fi
elif [ -z "$dg_p" ] && has "$F" "scan-version-pins.sh"; then
	emit "drift-gate" "present-wired" "$dg_files"
else
	emit "drift-gate" "mis-wired" "$dg_files"
fi

# --- review-calibration - automated PR reviews rank findings by the standards ---
# Presence-only: the file is team-owned, so its content is step 5's reconcile.
F="REVIEW.md"
if exists "$F"; then
	emit "review-calibration" "present-wired" "$F"
else
	emit "review-calibration" "absent" "$F"
fi

# --- branch-protection-policy - machine-readable gate description ---
F="policy/branch-protection.yml"
if exists "$F"; then
	emit "branch-protection-policy" "present-wired" "$F"
else
	emit "branch-protection-policy" "absent" "$F"
fi

# --- dependency-automation - Dependabot + the scoped auto-merge exception ---
dbc=".github/dependabot.yml"
dbj=".github/workflows/ci.yml"
dbw=".github/workflows/dependabot-auto-merge.yml"
da_files="$dbc,$dbj"
# GitHub fails a workflow_call caller at startup, before any `if`, when it grants
# less than the called jobs declare - so a read-only caller of ci.yml never runs.
# Checked per file: a grant on another job in the same file also passes. Short
# callers are named in every status, since repairing an absent job breaks them too.
da_short_callers=""
for f in "$ROOT"/.github/workflows/*.yml "$ROOT"/.github/workflows/*.yaml; do
	[ -f "$f" ] && [ "$f" != "$ROOT/$dbj" ] || continue
	body="$(sed 's/#.*//' "$f")"
	printf '%s\n' "$body" | grep -qE "uses:[[:space:]]*[\"']?\./\.github/workflows/ci\.yml" || continue
	printf '%s\n' "$body" | grep -qE "permissions:[[:space:]]*[\"']?write-all" && continue
	printf '%s\n' "$body" | grep -qE "contents:[[:space:]]*[\"']?write" &&
		printf '%s\n' "$body" | grep -qE "pull-requests:[[:space:]]*[\"']?write" && continue
	da_short_callers="$da_short_callers,${f#"$ROOT"/}"
done
if exists "$dbw"; then
	# The retired standalone workflow approves with a repo-wide grant; its
	# migration replaces it with the ci.yml job.
	emit "dependency-automation" "mis-wired" "$da_files,$dbw$da_short_callers"
elif ! exists "$dbc" && ! has "$dbj" "dependabot\[bot\]"; then
	emit "dependency-automation" "absent" "$da_files$da_short_callers"
elif exists "$dbc" && has "$dbj" "dependabot\[bot\]" && has "$dbj" "update-type" &&
	has "$dbj" "match-head-commit" && [ -z "$da_short_callers" ]; then
	emit "dependency-automation" "present-wired" "$da_files"
else
	# Auto-merge not scoped to dependabot[bot] patch/minor on the tested head is
	# worse than no automation, so report wired-but-wrong rather than present.
	emit "dependency-automation" "mis-wired" "$da_files$da_short_callers"
fi

# --- toolchain-pin - mise toolchain + lock (lock contents NOT compared) ---
mt="mise.toml"
ml="mise.lock"
if ! exists "$mt"; then
	emit "toolchain-pin" "absent" "$mt,$ml"
elif ! exists "$ml"; then
	emit "toolchain-pin" "mis-wired" "$mt,$ml"
else
	emit "toolchain-pin" "present-wired" "$mt,$ml"
fi

# --- node-tooling - lint/format baseline (Node stack only) ---
nt_biome="biome.json"
if ! exists "biome.json" && exists "biome.jsonc"; then
	nt_biome="biome.jsonc"
fi
nt_files="$nt_biome,configs/tsconfig.base.json"
if [ "$stack" = "python" ] || [ "$stack" = "none" ]; then
	emit "node-tooling" "n/a" "$nt_files"
elif exists "$nt_biome"; then
	emit "node-tooling" "present-wired" "$nt_files"
else
	emit "node-tooling" "absent" "$nt_files"
fi

# --- github-issue-forms - PO-friendly Issue Forms (GitHub-Issues tracker) ---
F=".github/ISSUE_TEMPLATE"
if grep -Eq '^[[:space:]]*system:[[:space:]]*github\b' "$STEER_TRACKER_FILE" 2>/dev/null; then
	if exists "$F/config.yml"; then
		emit "github-issue-forms" "present-wired" "$F"
	else
		emit "github-issue-forms" "absent" "$F"
	fi
else
	emit "github-issue-forms" "n/a" "$F"
fi

# --- github-issue-permissions - tracker read/write path granted locally ---
# /steer:issues -> /steer:tracker-sync performs `gh issue create/edit/comment`
# writes, but a skill's allowed-tools grant applies only while that skill is the
# invoked one. Reached through an orchestrator (issues/work/spec), tracker-sync's
# grants never take effect and the write falls through to .claude/settings.json.
# A repo scaffolded before these allow entries (or never onboarded) silently
# denies every tracker write. GitHub-Issues tracker only; others n/a.
F=".claude/settings.json"
if ! grep -Eq '^[[:space:]]*system:[[:space:]]*github\b' "$STEER_TRACKER_FILE" 2>/dev/null; then
	emit "github-issue-permissions" "n/a" "$F"
elif ! exists "$F"; then
	emit "github-issue-permissions" "absent" "$F"
elif has "$F" "Bash(gh issue create"; then
	emit "github-issue-permissions" "present-wired" "$F"
else
	emit "github-issue-permissions" "mis-wired" "$F"
fi

# --- changelog-fragments - every shipped change is recorded ---
# Presence-only, like line-ending-normalization: `.changie.yaml` is the product's
# to tune (kinds, replacements), so a customized one is wired, not a gap. What is
# detected is the create-missing hole - a repo adopted before this shipped has no
# changelog at all. The unreleased dir must exist too: `changie new` writes into
# it, and git does not carry an empty directory.
F=".changie.yaml"
if exists "$F"; then
	if exists ".changes/unreleased"; then
		emit "changelog-fragments" "present-wired" "$F"
	else
		emit "changelog-fragments" "mis-wired" "$F"
	fi
else
	emit "changelog-fragments" "absent" "$F"
fi

# --- question-gate - the open-question contract enforced in CI ---
# n/a without a spine: there is no contract to check. In an OpenSpec repo the
# script still checks the app guide. The parser copy must be
# byte-identical to hooks/lib/questions.sh, or CI and the session hook disagree
# on what counts as a question.
QS="scripts/ci-spec.sh"
QP="scripts/spec-questions.sh"
qg_files=".github/workflows/ci.yml,mise.toml,$QS,$QP"
if ! exists "spec/.version" && ! exists "openspec/steer/app"; then
	emit "question-gate" "n/a" "$qg_files"
elif ! exists "$QS" && ! reaches "ci:spec"; then
	emit "question-gate" "absent" "$qg_files"
elif { reaches "mise run( --?[a-z-]+)* ${dg_p}ci:spec([^a-z:-]|\$)" || reaches 'scripts/ci-spec\.sh'; } &&
	dg_task "${dg_p}ci:spec" && exists "$QS" &&
	cmp -s "$ROOT/$QP" "$PLUGIN/hooks/lib/questions.sh" 2>/dev/null; then
	emit "question-gate" "present-wired" "$qg_files"
else
	emit "question-gate" "mis-wired" "$qg_files"
fi

# --- security-gate - HIGH/CRITICAL findings block the required check ---
# n/a without a Node or Python stack, so sync never proposes it to a workspace; a stack-less
# repo that carries it (the infra profile) still gets the secret scan.
SG="scripts/ci-security.sh"
sg_files=".github/workflows/ci.yml,mise.toml,$SG"
if [ "$stack" = none ]; then
	emit "security-gate" "n/a" "$sg_files"
elif ! exists "$SG" && ! reaches "ci:security"; then
	emit "security-gate" "absent" "$sg_files"
elif reaches "mise run( --?[a-z-]+)* ci:security([^a-z:-]|\$)" && dg_task "ci:security" && exists "$SG"; then
	emit "security-gate" "present-wired" "$sg_files"
else
	emit "security-gate" "mis-wired" "$sg_files"
fi

# --- release-publish - every release is a tag and a GitHub Release ---
# Its docs-pdf job runs the `docs:pdf` task. A repo may define its own; the scaffold's
# needs every file it calls. A workspace has no technical docs to render.
F=".github/workflows/release.yml"
DP="scripts/docs-pdf.sh"
rp_files="$F,mise.toml,$DP,scripts/docs-pdf/"
rp_gap() {
	has "$F" 'mise run docs:pdf' && ! exists "spec/workspace.yml" || return 1
	dg_task "docs:pdf" || return 0
	printf '%s\n' "$dg_defs" | while IFS= read -r _d; do cat "$ROOT/$_d" 2>/dev/null; done |
		grep -q 'scripts/docs-pdf\.sh' || return 1
	_sc="$PLUGIN/templates/scaffold/"
	for _a in "$_sc$DP" "$_sc"scripts/docs-pdf/*; do
		exists "${_a#"$_sc"}" || return 0
	done
	return 1
}
if ! exists "$F"; then
	emit "release-publish" "absent" "$rp_files"
elif rp_gap; then
	emit "release-publish" "mis-wired" "$rp_files"
else
	emit "release-publish" "present-wired" "$rp_files"
fi

# --- the release flow - n/a unless production is a reviewed PR into prod ---
# A workspace (spine host) deploys nothing of its own.
prod_pr=true
_gate="$(sed -n 's/^production_gate:[[:space:]]*\([^[:space:]#]*\).*/\1/p' "$ROOT/policy/delivery.yml" 2>/dev/null)"
[ "${_gate:-prod-branch-pr}" = prod-branch-pr ] || prod_pr=false
exists "spec/workspace.yml" && prod_pr=false

# --- promotion-gate - only release/* and hotfix/* reach prod, dropping nothing ---
PG="scripts/ci-promotion.sh"
pg_files=".github/workflows/ci.yml,mise.toml,$PG"
# Does a workflow's pull_request trigger run on release/** bases? It does when the
# trigger has no `branches:` filter or names release/** in it; `branches-ignore`
# never counts, and only the trigger's own keys are read, never comments or push.
pr_reaches_release() {
	[ -f "$ROOT/$1" ] && awk '
		function key(s) {
			if (!match(s, /^[[:space:]]*[A-Za-z_-]+[[:space:]]*:/)) return ""
			s = substr(s, RSTART, RLENGTH); gsub(/[[:space:]:]/, "", s); return s
		}
		{ line = $0; sub(/(^|[[:space:]])#.*$/, "", line) }
		line ~ /^[[:space:]]*$/ { next }
		{ match(line, /^[[:space:]]*/); ind = RLENGTH }
		pr && ind <= pind { pr = 0 }
		pr {
			if (cind < 0) cind = ind
			if (ind == cind && key(line) != "") cur = key(line)
			if (cur ~ /^branches/) filt = 1
			if (cur == "branches" && index(line, "release/**")) rel = 1
			next
		}
		/^[[:space:]]*["\047]?pull_request["\047]?[[:space:]]*:/ {
			found = 1; pr = 1; pind = ind; cind = -1; cur = ""
			rest = line; sub(/^[^:]*:[[:space:]]*/, "", rest)
			if (rest != "") {
				pr = 0
				if (rest ~ /branches/) filt = 1
				if (rest ~ /branches[[:space:]]*:[^:]*release\/\*\*/) rel = 1
			}
			next
		}
		/^["\047]?on["\047]?[[:space:]]*:/ && line ~ /(^|[^a-z_])pull_request([^a-z_]|$)/ { found = 1 }
		END { exit !(found && (!filt || rel)) }
	' "$ROOT/$1"
}

# Not gated on prod_pr: the core ci.yml and mise.toml call the script on every gate.
if exists "spec/workspace.yml"; then
	emit "promotion-gate" "n/a" "$pg_files"
elif ! exists "$PG" && ! reaches "ci:promotion"; then
	emit "promotion-gate" "absent" "$pg_files"
elif reaches "mise run( --?[a-z-]+)* ci:promotion([^a-z:-]|\$)" && pr_reaches_release ".github/workflows/ci.yml" &&
	dg_task "ci:promotion" && exists "$PG"; then
	emit "promotion-gate" "present-wired" "$pg_files"
else
	emit "promotion-gate" "mis-wired" "$pg_files"
fi

# --- release-merge-back - prod is merged back into main ---
MB=".github/workflows/merge-back.yml"
mb_files="$MB,scripts/merge-back.sh"
if ! $prod_pr; then
	emit "release-merge-back" "n/a" "$mb_files"
elif ! exists "$MB"; then
	emit "release-merge-back" "absent" "$mb_files"
elif has "$MB" "scripts/merge-back.sh" && exists "scripts/merge-back.sh"; then
	emit "release-merge-back" "present-wired" "$mb_files"
else
	emit "release-merge-back" "mis-wired" "$mb_files"
fi

# --- release-promote - the release is planned and cut by a script ---
# Byte-identical to the plugin's copy: the skill reads the states the script prints.
RP="scripts/promote.sh"
if ! $prod_pr; then
	emit "release-promote" "n/a" "$RP"
elif ! exists "$RP"; then
	emit "release-promote" "absent" "$RP"
elif cmp -s "$ROOT/$RP" "$PLUGIN/scripts/promote.sh" 2>/dev/null; then
	emit "release-promote" "present-wired" "$RP"
else
	emit "release-promote" "mis-wired" "$RP"
fi

# --- release-hold - the held environment runs the open release branch ---
RT="scripts/release-target.sh"
rh_files="policy/delivery.yml,$RT"
_hold="$(sed -n 's/^release_hold:[[:space:]]*\([^[:space:]#]*\).*/\1/p' "$ROOT/policy/delivery.yml" 2>/dev/null)"
if ! $prod_pr; then
	emit "release-hold" "n/a" "$rh_files"
elif [ "$_hold" = none ]; then
	emit "release-hold" "disabled" "$rh_files"
elif [ -z "$_hold" ] && ! exists "$RT"; then
	emit "release-hold" "absent" "$rh_files"
elif [ -n "$_hold" ] && exists "$RT"; then
	emit "release-hold" "present-wired" "$rh_files"
else
	emit "release-hold" "mis-wired" "$rh_files"
fi

# --- line-ending-normalization - LF pinned for every checkout ---
# Presence-only: whether the file's CONTENT carries the current pins is step 5's
# additive reconcile, not a capability gap. This entry exists solely to close the
# create-missing hole - step 5 splices only into files that already exist.
F=".gitattributes"
if exists "$F"; then
	emit "line-ending-normalization" "present-wired" "$F"
else
	emit "line-ending-normalization" "absent" "$F"
fi

# --- backing-services-compose - local services (judgment: skill asks) ---
# Whether a product NEEDS backing services is not deterministically knowable, so
# absence is reported raw and the skill proposes only after confirming.
F="compose.yaml"
if exists "$F"; then
	emit "backing-services-compose" "present-wired" "$F"
else
	emit "backing-services-compose" "absent" "$F"
fi

# --- worktree-port-isolation - collision-free parallel worktrees ---
# Applicable only where a local runtime binds host ports: a compose.yaml is
# present OR the stack is Node/Python. Wired when the deriver script exists AND
# mise.toml sources it (per-worktree COMPOSE_PROJECT_NAME + host-port offset).
WTE="scripts/worktree-env.sh"
WT_MT="mise.toml"
wt_files="$WTE,$WT_MT"
if ! exists "compose.yaml" && [ "$stack" = "none" ]; then
	emit "worktree-port-isolation" "n/a" "$wt_files"
elif ! exists "$WTE"; then
	emit "worktree-port-isolation" "absent" "$wt_files"
elif has "$WT_MT" "worktree-env.sh"; then
	emit "worktree-port-isolation" "present-wired" "$wt_files"
else
	emit "worktree-port-isolation" "mis-wired" "$wt_files"
fi

# --- commit-gate - the pre-commit hook wired to `mise run pre-commit` ---
# Per-clone LOCAL state, not a committed file: .git/hooks/ is not carried by a
# clone, so `absent` here is the normal reading on a teammate's fresh checkout
# and the repair is expected to fire repeatedly. `git rev-parse --git-path hooks`
# (not $ROOT/.git/hooks) because a linked worktree's .git is a file pointing at
# the shared common dir - and because it honours core.hooksPath.
# A repo that owns its own commit gate - a foreign pre-commit hook, or
# core.hooksPath aimed at a tracked directory - reports n/a: that is a decision,
# not a gap, and proposing a repair every sync is the failure mode to avoid.
CG_MT="mise.toml"
cg_files="$CG_MT,.git/hooks/pre-commit"
cg_hooks="$(git -C "$ROOT" rev-parse --path-format=absolute --git-path hooks 2>/dev/null || true)"
# The hook must call this repo's own commit-gate task: a workspace's is ws:pre-commit.
cg_task="${dg_p}pre-commit"
if ! dg_task "$cg_task"; then
	emit "commit-gate" "n/a" "$cg_files"
elif [ -n "$(git -C "$ROOT" config --get core.hooksPath 2>/dev/null)" ]; then
	emit "commit-gate" "n/a" "$cg_files"
elif [ -z "$cg_hooks" ] || [ ! -d "$cg_hooks" ]; then
	emit "commit-gate" "n/a" "$cg_files"
elif [ ! -f "$cg_hooks/pre-commit" ]; then
	emit "commit-gate" "absent" "$cg_files"
elif grep -Eq "mise run ${cg_task}([[:space:]]|\$)" "$cg_hooks/pre-commit" 2>/dev/null; then
	emit "commit-gate" "present-wired" "$cg_files"
elif grep -Eq 'mise run (ws:)?pre-commit' "$cg_hooks/pre-commit" 2>/dev/null; then
	emit "commit-gate" "mis-wired" "$cg_files"
else
	emit "commit-gate" "n/a" "$cg_files"
fi

exit 0
