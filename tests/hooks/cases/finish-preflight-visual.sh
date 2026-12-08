#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# scripts/finish-preflight.sh `visual` - the rendered files the branch changes
# vs what the PR body's Visual changes section holds. Bodies are built from the
# shipped PR template so a renamed heading or N/A box fails here.
FP="${PLUGIN}/scripts/finish-preflight.sh"
TPL="${PLUGIN}/templates/github/pull_request_template.md"
T="$(printf '\t')"
BT='`'
mkdir -p "${WORK}/bin"
printf '#!/usr/bin/env sh\nexit 1\n' >"${WORK}/bin/gh"
chmod +x "${WORK}/bin/gh"
PATH="${WORK}/bin:${PATH}"
export PATH
command -v git >/dev/null 2>&1 || finish

grep -q '^## Visual changes$' "${TPL}" && ok || bad "finish-preflight-visual: the template has no Visual changes heading"
grep -Fq -- '- [ ] N/A - no visible UI change' "${TPL}" && ok || bad "finish-preflight-visual: the template has no N/A box"

git init -q --bare "${WORK}/fv-origin.git"
git -C "${WORK}/fv-origin.git" symbolic-ref HEAD refs/heads/main
R="$(git_repo fvRepo main)"
git -C "${R}" remote add origin "${WORK}/fv-origin.git"
put() { # <repo> <path> <content> - write and commit
	mkdir -p "$(dirname -- "$1/$2")"
	printf '%s\n' "$3" >"$1/$2"
	git -C "$1" add "$2" && git -C "$1" commit -q -m "$2"
}
put "${R}" apps/web/app/page.tsx v1
git -C "${R}" push -q origin main

B="${WORK}/body.md"
na() { sed 's|^- \[ \] N/A - no visible UI change|- [x] N/A - no visible UI change|'; }
line() { # <text> - stdin body -> stdout with the text under the Visual changes table
	awk -v l="$1" '{ print } /^\|---\|---\|---\|---\|$/ { print ""; print l }'
}
fp() { out="$(cd "${R}" && sh "${FP}" "$@" 2>/dev/null)" && rc=0 || rc=$?; }
state() { printf '%s|%s|%s' "$(git -C "${R}" rev-parse HEAD)" "$(git -C "${R}" symbolic-ref -q HEAD)" \
	"$(git -C "${R}" status --porcelain)"; }

git -C "${R}" switch -q -c issue/1-ui main
put "${R}" apps/web/app/page.tsx v2
put "${R}" apps/web/app/globals.css c
put "${R}" lib/total.ts t
cp "${TPL}" "${B}"
before="$(state)"
fp --body "${B}" visual
assert_rc "finish-preflight-visual: a finding exits 0" "${rc}" 0
assert_eq "finish-preflight-visual: rendered files changed, section untouched -> missing" "${out}" \
	"visual${T}missing${T}apps/web/app/globals.css${T}2"
assert_eq "finish-preflight-visual: HEAD, index and tree untouched" "$(state)" "${before}"

na <"${TPL}" >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: rendered files changed, N/A ticked -> na" "${out}" \
	"visual${T}na${T}apps/web/app/globals.css${T}2"
sed 's|^- \[ \] N/A - no visible UI change|- [X] N/A - no visible UI change|; s/$/\r/' "${TPL}" >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: CRLF body and [X] read the same" "${out}" \
	"visual${T}na${T}apps/web/app/globals.css${T}2"

line '| Cart | desktop | ![before](https://github.com/o/r/blob/abc/a.png?raw=true) | ![after](https://github.com/o/r/blob/abc/b.png?raw=true) |' \
	<"${TPL}" >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: an image in the section -> clean" "${out}" "visual${T}clean${T}"
line "Screenshots: not captured - ${BT}docker info${BT}: Cannot connect to the Docker daemon" <"${TPL}" >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: a failure quoting its command -> clean" "${out}" "visual${T}clean${T}"
for why in "Trivial change" hotfix "handed over"; do
	line "Screenshots: skipped - ${why}" <"${TPL}" >"${B}"
	fp --body "${B}" visual
	assert_eq "finish-preflight-visual: skipped - ${why} -> clean" "${out}" "visual${T}clean${T}"
done
line "${BT}Screenshots: skipped - hotfix${BT}." <"${TPL}" >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: a skip line in code marks with a full stop -> clean" "${out}" "visual${T}clean${T}"

for free in "Screenshots: not captured - this session cannot attach images." \
	"Screenshots: not captured, not attempted in this session." \
	"Screenshots: skipped - no browser is available in this session" \
	"Screenshots: skipped - hotfix follow-up will add them" \
	"Screenshots: not captured - ${BT}${BT}: nothing"; do
	line "${free}" <"${TPL}" >"${B}"
	fp --body "${B}" visual
	assert_eq "finish-preflight-visual: a free-form reason is not accepted (${free})" "${out}" \
		"visual${T}missing${T}apps/web/app/globals.css${T}2"
done
{
	printf '## Notes for the reviewer\n\n![x](https://example.com/a.png)\nScreenshots: skipped - hotfix\n\n'
	cat "${TPL}"
} >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: an image or line outside the section does not count" "${out}" \
	"visual${T}missing${T}apps/web/app/globals.css${T}2"

git -C "${R}" switch -q -c issue/2-logic main
put "${R}" lib/total.ts t
for p in spec/design/export/index.html docs/site/extra.css apps/web/app/page.test.tsx \
	apps/web/app/button.stories.tsx apps/web/tests/render.html apps/web/__tests__/a.jsx \
	e2e/pages/cart.html apps/web/fixtures/mail.html openspec/steer/design/x.html \
	apps/web/app/card.spec.jsx README.md apps/web/public/logo.svg; do
	put "${R}" "${p}" x
done
cp "${TPL}" "${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: no rendered file changed, section untouched -> empty" "${out}" \
	"visual${T}empty${T}"
na <"${TPL}" >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: no rendered file changed, N/A ticked -> clean" "${out}" "visual${T}clean${T}"

git -C "${R}" switch -q -c issue/3-every main
for p in a.tsx b.jsx c.vue d.svelte e.astro f.css g.scss h.sass i.less j.html k.htm l.jinja \
	m.jinja2 n.j2 o.erb p.hbs; do
	put "${R}" "web/${p}" x
done
git -C "${R}" rm -q apps/web/app/page.tsx && git -C "${R}" commit -q -m rm
cp "${TPL}" "${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: every rendered extension, and a deleted file" "${out}" \
	"visual${T}missing${T}apps/web/app/page.tsx${T}17"

git -C "${R}" switch -q issue/1-ui
cp "${TPL}" "${B}"
fp visual
assert_eq "finish-preflight-visual: no --body, rendered files changed -> due" "${out}" \
	"visual${T}due${T}apps/web/app/globals.css${T}2"
git -C "${R}" switch -q issue/2-logic
fp visual
assert_eq "finish-preflight-visual: no --body, no rendered file changed -> silent" "${out}" ""
fp --remote nope visual
assert_eq "finish-preflight-visual: no --body, no remote -> silent" "${out}" ""
git -C "${R}" switch -q issue/1-ui
fp --body "${B}" drift
case "${out}" in *"visual${T}"*) bad "finish-preflight-visual: drift alone printed a visual line" ;; *) ok ;; esac
fp --body "${B}"
assert_has "finish-preflight-visual: no check named runs visual too" "${out}" "^visual${T}missing${T}"
printf 'Fixes the thing.\n' >"${B}"
fp --body "${B}" visual
assert_eq "finish-preflight-visual: a body with no section -> unchecked" "${out}" \
	"visual${T}unchecked${T}no Visual changes section in the PR body"
fp --body "${WORK}/missing.md" visual
assert_eq "finish-preflight-visual: unreadable body -> unchecked" "${out}" \
	"visual${T}unchecked${T}PR body not readable: ${WORK}/missing.md"
cp "${TPL}" "${B}"
fp --remote nope --body "${B}" visual
assert_eq "finish-preflight-visual: no remote -> unchecked" "${out}" "visual${T}unchecked${T}no remote named nope"
D="${WORK}/pr.diff"
git -C "${R}" diff main...issue/1-ui >"${D}"
fp --diff "${D}" --body "${B}" visual
assert_eq "finish-preflight-visual: --diff (another author's PR) -> silent" "${out}" ""

finish
