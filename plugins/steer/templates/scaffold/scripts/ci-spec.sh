#!/usr/bin/env sh
# steer - the open-question contract and the app guide, checked on every push and PR.
# Rationale: the steer plugin's templates/reference/SPEC-FRAMEWORK.md -> "Open-question format"
# and TRACEABILITY.md section 4 (the app guide is published as in-app help).
# The SessionStart hook only advises, and only in Claude Code; this is the gate
# that holds for every contributor. It fails on:
#   - a bare `- [ ]` question under `## Open questions` (the retired format),
#   - an unfilled `<!-- steer:placeholder -->` seed in a feature past `draft`,
#     or beside real questions,
#   - a question missing `status:`/`impact:`, or with an unknown
#     `required_before:`/`kind:` or a malformed `created:`,
#   - a blocking question still open at a gate its feature has already passed.
# The first two are what `/steer:setup sync` converts and removes.
# In the app guide's published pages (spec/app/ minus runbooks/) it fails on an
# internal id or a link out of the published tree, and warns on template text.
# An OpenSpec repo has no open-question contract; its guide is in openspec/steer/app/.
set -eu

HERE="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
# shellcheck source-path=SCRIPTDIR
# shellcheck source=ci-lib.sh
. "${HERE}/ci-lib.sh"
# The same parser the plugin's session hook uses (a verbatim copy).
# shellcheck source-path=SCRIPTDIR
# shellcheck source=spec-questions.sh
. "${HERE}/spec-questions.sh"

# The lifecycle gates in order, and the gate each feature Status has cleared.
# Kept equal to the plugin's enums.registry `required_before` (its CI checks).
# implemented/validated are retired statuses, ranked only for un-migrated specs.
STEER_SPEC_RB_ORDER='intent-approval contract-approval implementation non-prod-validation production-release'
STEER_SPEC_CLEARED='approved=intent-approval live=production-release implemented=implementation validated=non-prod-validation'
# The optional `kind:` vocabulary - enums.registry `question_kind`, CI-checked the same way.
STEER_SPEC_KINDS='clarification decision access tooling'

docs=spec
[ ! -d openspec/steer ] || docs=openspec/steer
app="${docs}/app"
tracker="${docs}/tracker.md"

set --
if [ -f spec/.version ]; then
	set -- spec/vision.md spec/features/*/intent.md spec/PRODUCTIONIZATION.md
elif [ "${docs}" = spec ]; then
	steer_ci_notice 'No spec/.version - this repo has no steer spec spine, so there is no open-question contract to check.'
	exit 0
fi

failed=0
checked=0
for f in "$@"; do
	[ -f "${f}" ] || continue
	checked=$((checked + 1))
	problems="$(steer_questions_parse "${f}" | awk -F '\t' -v f="${f}" \
		-v rborder="${STEER_SPEC_RB_ORDER}" -v clearmap="${STEER_SPEC_CLEARED}" -v kinds="${STEER_SPEC_KINDS}" '
    BEGIN {
      n = split(rborder, a, " "); for (i = 1; i <= n; i++) rank[a[i]] = i
      n = split(clearmap, a, " "); for (i = 1; i <= n; i++) { split(a[i], kv, "="); crank[kv[1]] = rank[kv[2]] }
      n = split(kinds, a, " "); for (i = 1; i <= n; i++) kind[a[i]] = 1
    }
    function err(line, msg) { printf "%s:%s: %s\n", f, line, msg }
    $1 == "S" { st = $2; cleared = (st in crank) ? crank[st] : 0; next }
    $1 == "L" { err($2, "bare `- [ ]` question \"" $3 "\" - the retired format; run /steer:setup sync to convert it to a ### Q-NNN block"); next }
    $1 == "P" { pn++; pline[pn] = $2; pid[pn] = $3; next }
    $1 != "Q" { next }
    {
      real++
      if ($4 == "-") { err($3, $2 " has no status:"); next }
      if (($4 == "open" || $4 == "investigating") && $5 == "-") err($3, $2 " has no impact:")
      if ($6 != "-" && !($6 in rank)) err($3, $2 " has unknown required_before: " $6)
      if ($11 != "" && $11 != "-" && !($11 in kind)) err($3, $2 " has unknown kind: " $11)
      if ($8 != "-" && $8 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) err($3, $2 " created: is not YYYY-MM-DD")
      if (($4 == "open" || $4 == "investigating") && $5 == "blocking" && ($6 in rank) && rank[$6] <= cleared)
        err($3, $2 " is a blocking question still " $4 " at required_before: " $6 ", a gate this " st " feature has already passed - resolve it, or reclassify its impact with the owner")
    }
    END {
      for (i = 1; i <= pn; i++) {
        why = (cleared > 0) ? "in a feature past draft" : (real > 0) ? "beside real questions" : ""
        if (why != "") err(pline[i], pid[i] " carries the steer:placeholder marker " why " - delete an unfilled seed (/steer:setup sync removes it), or drop the marker from a real question so it is counted")
      }
    }')"
	if [ -n "${problems}" ]; then
		failed=1
		printf '%s\n' "${problems}" | while IFS= read -r p; do steer_ci_error "${p}"; done
	fi
done

if [ "${failed}" -ne 0 ]; then
	steer_ci_error 'The open-question contract failed (see above). The format is in the steer spec framework (SPEC-FRAMEWORK.md, "Open-question format"); /steer:spec questions resolves questions.'
fi

app_failed=0
app_pages=0
if [ -d "${app}" ]; then
	ref_fmt=''
	if [ -f "${tracker}" ]; then
		ref_fmt="$(awk '/^reference_format:/ {
      sub(/^reference_format:[ \t]*/, ""); q = substr($0, 1, 1)
      if (q == "\"" || q == "\047") { v = substr($0, 2); sub(q ".*", "", v) } else if (q != "#") v = $1
      print v; exit }' "${tracker}")"
	fi
	# Kebab-case page names (TRACEABILITY.md section 4), so word splitting is safe.
	# shellcheck disable=SC2046
	set -- $(find "${app}" -path "${app}/runbooks" -prune -o -type f -name '*.md' -print | LC_ALL=C sort)
	app_pages=$#
	if [ "$#" -gt 0 ]; then
		app_out="$(awk -v reffmt="${ref_fmt}" -v app="${app}" '
      function err(msg) { printf "E\t%s:%d: %s\n", FILENAME, FNR, msg }
      function link(t,    n, p, i, dep, r) {
        sub(/^</, "", t); sub(/>$/, "", t); sub(/#.*/, "", t); sub(/\?.*/, "", t)
        if (t == "" || t ~ /^[A-Za-z][A-Za-z0-9+.-]*:/ || t ~ /^\//) return
        dep = nd; for (i = 1; i <= nd; i++) r[i] = d[i]
        n = split(t, p, "/")
        for (i = 1; i <= n; i++) {
          if (p[i] == "" || p[i] == ".") continue
          if (p[i] == "..") {
            if (dep == 0) { err("links to " t ", outside the published help - link inside " app "/, or drop the link"); return }
            dep--; continue
          }
          r[++dep] = p[i]
        }
        if (dep > 0 && r[1] == "runbooks") err("links to " t " - runbooks/ is dev-facing and never published")
      }
      BEGIN {
        if (reffmt ~ /^[A-Za-z#-]+[0-9]+$/) {
          pre = reffmt; sub(/[0-9]+$/, "", pre)
          refre = "(^|[^A-Za-z0-9_&#/])" pre "[0-9]+"
          if (pre == "#") ghre = "[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+#[0-9]+"
        }
      }
      FNR == 1 { incom = 0; infence = 0; rel = substr(FILENAME, length(app) + 2); nd = split(rel, d, "/") - 1 }
      index($0, "steer:placeholder") && !(FILENAME in ph) { ph[FILENAME] = FNR; order[++nph] = FILENAME }
      {
        line = $0; vis = ""
        while (line != "") {
          if (incom) { i = index(line, "-->"); if (!i) break; line = substr(line, i + 3); incom = 0 }
          else { i = index(line, "<!--"); if (!i) { vis = vis line; break }; vis = vis substr(line, 1, i - 1); line = substr(line, i + 4); incom = 1 }
        }
        if (vis ~ /(^|[^A-Za-z0-9_-])Q-[0-9][0-9][0-9]/) err("names a question id (Q-NNN) - user-facing help states what it means for the user")
        if (vis ~ /(^|[^A-Za-z0-9_])ADR[- ]*[0-9]/) err("names an ADR - user-facing help states what it means for the user")
        if (vis ~ /(^|[^A-Za-z0-9_.\/-])(open)?spec\//) err("names a spec/ path - user-facing help never points at the repo")
        if ((refre != "" && vis ~ refre) || (ghre != "" && vis ~ ghre)) err("names a tracker ref - user-facing help states what changed, not the record behind it")
        if (vis ~ /^[ \t]*(```|~~~)/) { infence = !infence; next }
        if (infence) next
        s = vis
        while ((i = index(s, "](")) > 0) { s = substr(s, i + 2); t = s; sub(/[ \t)].*/, "", t); link(t) }
        if (vis ~ /^[ \t]*\[[^]]+\]:[ \t]+[^ \t]/) { t = vis; sub(/^[ \t]*\[[^]]+\]:[ \t]+/, "", t); sub(/[ \t].*/, "", t); link(t) }
      }
      END { for (i = 1; i <= nph; i++) printf "P\t%s:%d\n", order[i], ph[order[i]] }' "$@")"
		while IFS="$(printf '\t')" read -r kind msg; do
			case "${kind}" in
			E)
				app_failed=1
				steer_ci_error "${msg}"
				;;
			P) steer_ci_notice "${msg}: template placeholder text is still there - fill the page in, or delete it and the links to it" ;;
			esac
		done <<EOF
${app_out}
EOF
	fi
fi

if [ "${app_failed}" -ne 0 ]; then
	steer_ci_error 'The app guide failed (see above): its pages outside runbooks/ are published as in-app help. Rules: TRACEABILITY.md section 4 in the steer plugin.'
fi
[ "${failed}" -eq 0 ] && [ "${app_failed}" -eq 0 ] || exit 1
printf 'Open-question contract holds across %s spec file(s); the app guide passes across %s page(s).\n' "${checked}" "${app_pages}"
