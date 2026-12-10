#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# scripts/finish-preflight.sh `size` - the source lines the branch adds, with
# tests, lockfiles, prose, generated and binary files left out.
FP="${PLUGIN}/scripts/finish-preflight.sh"
T="$(printf '\t')"
mkdir -p "${WORK}/bin"
printf '#!/usr/bin/env sh\nexit 1\n' >"${WORK}/bin/gh"
chmod +x "${WORK}/bin/gh"
PATH="${WORK}/bin:${PATH}"
export PATH
command -v git >/dev/null 2>&1 || finish

git init -q --bare "${WORK}/fs-origin.git"
git -C "${WORK}/fs-origin.git" symbolic-ref HEAD refs/heads/main
R="$(git_repo fsRepo main)"
git -C "${R}" remote add origin "${WORK}/fs-origin.git"
lines() { # <repo> <path> <count> - write <count> lines and commit
	mkdir -p "$(dirname -- "$1/$2")"
	awk -v n="$3" 'BEGIN { for (i = 1; i <= n; i++) print "line " i }' >"$1/$2"
	git -C "$1" add "$2" && git -C "$1" commit -q -m "$2"
}
lines "${R}" lib/total.ts 5
printf 'lib/*.gen.ts linguist-generated\n' >"${R}/.gitattributes"
git -C "${R}" add .gitattributes && git -C "${R}" commit -q -m attrs
git -C "${R}" push -q origin main
fp() { out="$(cd "${R}" && sh "${FP}" "$@" 2>/dev/null)" && rc=0 || rc=$?; }

git -C "${R}" switch -q -c issue/1-small main
lines "${R}" lib/total.ts 15
lines "${R}" lib/cart.py 20
fp size
assert_rc "finish-preflight-size: a run exits 0" "${rc}" 0
assert_eq "finish-preflight-size: added source lines and files -> small" "${out}" "size${T}small${T}30${T}2"

git -C "${R}" switch -q -c issue/2-large main
lines "${R}" apps/web/app/checkout.tsx 1000
fp size
assert_rc "finish-preflight-size: large still exits 0" "${rc}" 0
assert_eq "finish-preflight-size: 1000 added source lines -> large" "${out}" "size${T}large${T}1000${T}1"

git -C "${R}" switch -q -c issue/3-excluded main
lines "${R}" tests/test_total.py 400
lines "${R}" lib/total.test.ts 400
lines "${R}" lib/cart_test.go 400
lines "${R}" pnpm-lock.yaml 900
lines "${R}" uv.lock 900
lines "${R}" docs/guide.md 900
lines "${R}" spec/features/cart/contract.md 900
lines "${R}" drizzle/meta/0003_snapshot.json 900
lines "${R}" dist/app.js 900
lines "${R}" lib/client.gen.ts 900
printf '\000\001\002' >"${R}/logo.png"
git -C "${R}" add logo.png && git -C "${R}" commit -q -m png
lines "${R}" lib/total.ts 12
fp size
assert_eq "finish-preflight-size: tests, lockfiles, prose, spec, generated and binary are not counted" \
	"${out}" "size${T}small${T}7${T}1"

git -C "${R}" switch -q -c issue/4-nothing main
fp size
assert_eq "finish-preflight-size: no change -> small, zero" "${out}" "size${T}small${T}0${T}0"

git -C "${R}" switch -q issue/2-large
fp
assert_has "finish-preflight-size: no check named runs size too" "${out}" "^size${T}large${T}"
fp numbers
case "${out}" in *"size${T}"*) bad "finish-preflight-size: numbers alone printed a size line" ;; *) ok ;; esac
fp --remote nope size
assert_eq "finish-preflight-size: no remote -> unchecked" "${out}" "size${T}unchecked${T}no remote named nope"
D="${WORK}/pr.diff"
git -C "${R}" diff main...issue/2-large >"${D}"
fp --diff "${D}" size
assert_eq "finish-preflight-size: --diff (another author's PR) -> silent" "${out}" ""

finish
