# shellcheck shell=sh
# (sourced, not executed - no shebang; the directive sets ShellCheck's dialect.)
#
# steer hook helper - deterministic best-effort field extraction.
#
# NOT a general JSON parser, and it does not claim arbitrary-JSON correctness.
# It extracts a small set of *known top-level / tool_input fields* from the exact
# hook-input shapes the plugin's hooks use - `tool_input` fields on the tool
# events, and top-level fields on the lifecycle events - with two strategies:
#
#   1. `jq` when present (authoritative).
#   2. otherwise a narrow grep/sed extractor for those exact shapes.
#
# If neither can confidently extract, the caller fails open (the hooks treat an
# empty result as "nothing to act on"). POSIX sh; source this file.
#
# Functions read the hook input from the variable $STEER_INPUT (set by the caller
# once, so the raw stdin is read a single time).

# Unescape a JSON string body (the bytes between the surrounding quotes).
# Handles \\ \" \/ \n \t \r correctly, including escaped backslashes, by parking
# \\ on a sentinel control char first so \\n is NOT turned into a newline.
# An ASCII \uXXXX is decoded too, or `\u0067h pr merge` reads as no command at
# all (#1179); its result is printed apart, so \u005cn stays a backslash and an n.
# A \u above ASCII keeps its escaped spelling, and \u0000 is dropped.
#
# awk, not sed: POSIX leaves \n/\t/\r in a sed *replacement* undefined, and BSD
# sed (the macOS default - the exact jq-less environment this fallback exists for)
# emits literal n/t/r instead of the control chars, collapsing multi-line content
# to one line. awk's gsub replacements are portable across BSD and GNU.
steer_json_unescape() {
	LC_ALL=C awk '
	function hex(c) { return index("0123456789abcdef", tolower(c)) - 1 }
	function plain(s) {
		gsub(/\\"/, "\"", s)
		gsub(/\\\//, "/", s)
		gsub(/\\n/, "\n", s)
		gsub(/\\t/, "\t", s)
		gsub(/\\r/, "\r", s)
		gsub(/\001/, "\\", s)     # restore parked backslashes as a single backslash
		return s
	}
	{
		gsub(/\\\\/, "\001")   # park escaped backslashes on a sentinel first
		n = split($0, part, /\\u/)
		printf "%s%s", sep, plain(part[1])
		for (i = 2; i <= n; i++) {
			if (part[i] !~ /^00[0-7][0-9a-fA-F]/) {
				printf "\\u%s", plain(part[i])
				continue
			}
			code = hex(substr(part[i], 3, 1)) * 16 + hex(substr(part[i], 4, 1))
			if (code > 0) printf "%c", code
			printf "%s", plain(substr(part[i], 5))
		}
		sep = "\n"
	}'
}

# steer_have_jq - true if a usable jq is on PATH.
#
# Presence is not usability, and the difference is not academic: a jq that is on
# PATH but fails to execute (a broken or half-installed build, an incompatible
# binary, a shim) would take the jq branch below and yield nothing, so every
# caller would read an EMPTY payload and the hook would fall through to its
# fail-open exit - silently disabling the gate rather than degrading to the
# grep fallback written for exactly this case. Probing execution keeps that
# fallback reachable. The result is cached, but a cache set inside `$(...)` dies
# with that subshell: a hook reading fields as `X="$(steer_field ...)"` re-probes
# on every read unless it calls `steer_have_jq` once in its own shell first -
# the per-call hooks do, since a mise jq shim costs ~40 ms per spawn.
steer_have_jq() {
	if [ -z "${_STEER_JQ_OK:-}" ]; then
		if command -v jq >/dev/null 2>&1 && jq --version >/dev/null 2>&1; then
			_STEER_JQ_OK=yes
		else
			_STEER_JQ_OK=no
		fi
	fi
	[ "${_STEER_JQ_OK}" = yes ]
}

# _steer_field_grep <name> <json> - FIRST JSON string value for <name> in <json>,
# returned still-escaped (caller unescapes). The value pattern allows escaped
# chars (\\.) so an embedded \" does not end the match early.
_steer_field_grep() {
	printf '%s' "$2" |
		grep -oE "\"$1\"[[:space:]]*:[[:space:]]*\"([^\"\\\\]|\\\\.)*\"" |
		head -n 1 |
		sed -E "s/^\"$1\"[[:space:]]*:[[:space:]]*\"//; s/\"$//"
}

# steer_field <name> - value of a string field, preferring tool_input.<name> then
# top-level .<name>. Empty if absent/unextractable. The no-jq fallback mirrors the
# jq precedence by searching the slice AFTER the "tool_input" key first (so a
# top-level decoy field of the same name can't win), then the whole document.
# Within either slice the FIRST match wins, so a repeated key buried in a later
# `content` value can't shadow the real field. Tolerates escaped quotes/backslashes.
steer_field() {
	_name="$1"
	if steer_have_jq; then
		printf '%s' "${STEER_INPUT}" |
			jq -r --arg k "${_name}" '(.tool_input[$k] // .[$k]) // empty' 2>/dev/null
		return
	fi
	_val="$(_steer_field_grep "${_name}" "${STEER_INPUT#*\"tool_input\"}")"
	[ -n "${_val}" ] || _val="$(_steer_field_grep "${_name}" "${STEER_INPUT}")"
	printf '%s' "${_val}" | steer_json_unescape
}

# steer_target_path - the path a mutating tool would write: tool_input.file_path
# for Write/Edit/MultiEdit, tool_input.notebook_path for NotebookEdit. Empty if
# neither is present (e.g. a Bash call). Lets the point-of-action hooks classify
# notebook writes the same way they classify ordinary file writes.
steer_target_path() {
	_fp="$(steer_field file_path)"
	if [ -n "${_fp}" ]; then
		printf '%s' "${_fp}"
		return
	fi
	steer_field notebook_path
}

# steer_tool - the tool name (top-level .tool_name).
steer_tool() {
	if steer_have_jq; then
		printf '%s' "${STEER_INPUT}" | jq -r '.tool_name // empty' 2>/dev/null
		return
	fi
	printf '%s' "${STEER_INPUT}" |
		grep -oE "\"tool_name\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" |
		head -n 1 | sed -E 's/.*:[[:space:]]*"//; s/"$//' | steer_json_unescape
}

# steer_mutation_content - the *added/new* text a tool would write, unescaped, so a
# content check inspects only what is being introduced (F13: tool-aware):
#   Write        -> content
#   Edit         -> new_string   (NEVER old_string, so version upgrades aren't blocked)
#   MultiEdit    -> every edits[].new_string, newline-joined
#   NotebookEdit -> new_source   (the cell body being written)
#   Bash         -> nothing (command text is intentionally skipped; the CI repo-scan
#                   is the stronger backstop) - documented bypass.
# Empty for any other tool.
steer_mutation_content() {
	_tool="$(steer_tool)"
	case "${_tool}" in
	Write) steer_field content ;;
	Edit) steer_field new_string ;;
	NotebookEdit) steer_field new_source ;;
	MultiEdit)
		if steer_have_jq; then
			printf '%s' "${STEER_INPUT}" |
				jq -r '[.tool_input.edits[]?.new_string] | join("\n")' 2>/dev/null
		else
			printf '%s' "${STEER_INPUT}" |
				grep -oE "\"new_string\"[[:space:]]*:[[:space:]]*\"([^\"\\\\]|\\\\.)*\"" |
				sed -E 's/^"new_string"[[:space:]]*:[[:space:]]*"//; s/"$//' |
				steer_json_unescape
		fi
		;;
	*) : ;;
	esac
}

# steer_copilot_patch - a Copilot host's write, normalized to apply_patch text: a
# `*** Update File: <path>` header, then each introduced line behind a `+`. Two
# tool vocabularies arrive here: the Copilot runtime's (CLI, app, VS Code's
# Copilot harness), under Claude tool names but with its own keys, and VS Code's
# Local harness. Empty for any other tool. Notebook cells are not covered.
steer_copilot_patch() {
	case "$(steer_tool)" in
	Write) _cp_keys="path file_text" ;;
	Edit)
		# apply_patch arrives as `Edit` with the patch itself as tool_input.
		_cp_raw="$(_steer_field_grep tool_input "${STEER_INPUT}")"
		if [ -n "${_cp_raw}" ]; then
			printf '%s' "${_cp_raw}" | steer_json_unescape
			return
		fi
		_cp_keys="path new_str"
		;;
	create_file) _cp_keys="filePath content" ;;
	replace_string_in_file) _cp_keys="filePath newString" ;;
	insert_edit_into_file) _cp_keys="filePath code" ;;
	multi_replace_string_in_file)
		printf '%s' "${STEER_INPUT}" |
			grep -oE '"(filePath|newString)"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' |
			while IFS= read -r _cp_pair; do
				_cp_val="$(printf '%s' "${_cp_pair}" |
					sed -E 's/^"[A-Za-z]+"[[:space:]]*:[[:space:]]*"//; s/"$//' | steer_json_unescape)"
				case "${_cp_pair}" in
				'"filePath"'*) printf '*** Update File: %s\n' "${_cp_val}" ;;
				*) printf '%s\n' "${_cp_val}" | sed 's/^/+/' ;;
				esac
			done
		return
		;;
	apply_patch)
		steer_field input
		return
		;;
	*) return ;;
	esac
	printf '*** Update File: %s\n' "$(steer_field "${_cp_keys% *}")"
	steer_field "${_cp_keys#* }" | sed 's/^/+/'
}

# steer_json_safe <value> - sanitize a value for embedding in a hand-built JSON
# string: strip double quotes and backslashes, flatten newlines/tabs/CRs to
# spaces, drop the other control bytes JSON forbids raw. The shared idiom behind
# every hook's SAFE_* interpolation - one home so a fix to the sanitization
# lands everywhere at once.
steer_json_safe() {
	printf '%s' "$1" | tr -d '"\\' | tr '\n\t\r' '   ' | LC_ALL=C tr -d '\001-\037'
}

# steer_json_string - stdin -> one JSON string literal (quotes included), lossless.
# The counterpart of steer_json_safe for payloads that must survive intact: the
# whole ruleset the Copilot surfaces receive as `additionalContext`. Backslash
# and double quote are escaped, tab / CR / newline become their escapes, and the
# remaining C0 control bytes (which cannot appear in JSON text and have no
# business in Markdown) are dropped. Runs under LC_ALL=C so multibyte UTF-8
# passes through as bytes - JSON allows raw UTF-8 in strings. One awk pass;
# ~7 ms for 60 K characters. The input's final newline, if any, is not emitted.
steer_json_string() {
	LC_ALL=C awk '
	BEGIN { ORS = ""; printf "\"" }
	{
		s = $0
		gsub(/\\/, "\\\\", s)
		gsub(/"/, "\\\"", s)
		gsub(/\t/, "\\t", s)
		gsub(/\r/, "\\r", s)
		gsub(/[\001-\010\013\014\016-\037]/, "", s)
		if (NR > 1) printf "\\n"
		printf "%s", s
	}
	END { printf "\"" }'
}

# steer_hook_host - which harness is running this hook: `claude` or `copilot`.
# The two want different SessionStart stdout (Claude Code: raw text; Copilot: a
# JSON envelope), and both Copilot surfaces run the plugin's Claude hooks.json
# as-is - VS Code Copilot Chat, and the Copilot CLI, which loads hooks/hooks.json
# by default convention whatever its manifest declares - so the script, not a
# manifest, has to tell them apart. The detection is payload-shape only:
#   1. the payload carries "permission_mode" - a documented Claude Code common
#      input field neither Copilot surface sends                     -> claude
#   2. the payload has "hook_event_name" and "timestamp" but no
#      "permission_mode" - the snake_case shape both Copilot surfaces send to a
#      PascalCase registration (observed on VS Code 1.135, with "model", and on
#      Copilot CLI 1.0.92, without it); Claude Code sends no "timestamp" -> copilot
#   3. anything else                                                 -> claude
# The default is deliberately Claude: mis-reading Claude Code as Copilot would
# swap its parted raw delivery for one oversized JSON command and lose the
# ruleset, whereas mis-reading a Copilot surface as Claude only loses the
# injection there (raw stdout, discarded). Reads $STEER_INPUT like steer_field.
steer_hook_host() {
	case "${STEER_INPUT}" in
	*'"permission_mode"'*)
		printf 'claude'
		return
		;;
	esac
	case "${STEER_INPUT}" in
	*'"hook_event_name"'*)
		case "${STEER_INPUT}" in
		*'"timestamp"'*)
			printf 'copilot'
			return
			;;
		esac
		;;
	esac
	printf 'claude'
}

# steer_emit_context - stdin is a SessionStart hook's whole context text. On
# Claude it passes through as is; on Copilot it is wrapped in one envelope
# carrying the CLI's top-level key and VS Code's nested one (each ignores the key
# it does not read). Call it once per hook command: a host reads one JSON object
# from stdout. Empty context emits nothing rather than an envelope around "".
steer_emit_context() {
	if [ "$(steer_hook_host)" = "copilot" ]; then
		_ctx="$(steer_json_string)"
		[ "${_ctx}" != '""' ] || return 0
		printf '{"additionalContext":%s,"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' \
			"${_ctx}" "${_ctx}"
	else
		cat
	fi
}
