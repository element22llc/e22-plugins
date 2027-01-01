#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# scripts/finish-preflight.sh `pins` - whether a PR's full diff changes nothing
# but version pins and lockfiles. Diffs come from real git, as `gh pr diff` does.
FP="${PLUGIN}/scripts/finish-preflight.sh"
T="$(printf '\t')"
command -v git >/dev/null 2>&1 || finish

R="$(git_repo pinsRepo main)"
D="${WORK}/pr.diff"
SHA1=1111111111111111111111111111111111111111
SHA2=2222222222222222222222222222222222222222
DIG1=$(printf 'a%.0s' $(seq 64))
DIG2=$(printf 'b%.0s' $(seq 64))
put() { # <path> <content>
	mkdir -p "$(dirname -- "${R}/$1")"
	printf '%s\n' "$2" >"${R}/$1"
}
base() { # every file at its starting content, committed
	put .github/workflows/ci.yml "steps:
  - uses: actions/checkout@${SHA1} # v4.2.0
  - run: make test
    timeout-minutes: 10"
	put infra/main.tf 'resource "x" "y" {
  cidr     = "10.0.0.1"
  image    = "postgres:17.2-alpine@sha256:'"${DIG1}"'"
  required = "~> 5.1"
  source   = "git::https://example.com/mod.git?ref=v1.2.3"
  timeout  = {"seconds":30.5}
}'
	put auth/check.py 'if risk >= 0.7 and level == 2.0:
    allow()'
	put auth/secret.env "KEY=${DIG1}"
	put auth/limits.js 'const c = {threshold:0.7}'
	put package.json '{ "dependencies": { "next": "^15.0.3" } }'
	put Dockerfile "FROM $(pin node 22.11.0)"
	put pnpm-lock.yaml 'lock: 1'
	git -C "${R}" add -A && git -C "${R}" commit -q -m base
}
edit() { # <path> <sed expression> - change a committed file in the work tree
	sed "$2" "${R}/$1" >"${R}/$1.t" && mv "${R}/$1.t" "${R}/$1"
}
pins() { # <message> <want> - diff the work tree against HEAD, run pins, reset
	git -C "${R}" add -A
	git -C "${R}" diff --cached -M HEAD >"${D}"
	out="$(cd "${R}" && sh "${FP}" --diff "${D}" pins 2>/dev/null)" && rc=0 || rc=$?
	assert_eq "finish-preflight-pins: $1" "${out}" "$2"
	git -C "${R}" reset -q --hard HEAD
}
base

edit .github/workflows/ci.yml "s/${SHA1} # v4.2.0/${SHA2} # v4.3.1/"
edit infra/main.tf "s/17.2-alpine@sha256:${DIG1}/17.3-alpine@sha256:${DIG2}/; s/~> 5.1/~> 5.2/; s/ref=v1.2.3/ref=v1.3.0/"
edit Dockerfile 's/22.11.0/22.12.0/'
put pnpm-lock.yaml 'lock: 2
added: yes'
pins "action SHA and its note, digest, image tags, ~> and ref= versions plus a lockfile -> only" "pins${T}only${T}"

edit auth/check.py 's/0.7/0.1/'
pins "a comparison threshold is not a pin -> no" "pins${T}no${T}auth/check.py"
edit auth/check.py 's/2.0/0.0/'
pins "an equality literal is not a pin -> no" "pins${T}no${T}auth/check.py"
edit infra/main.tf 's/30.5/99999.5/'
pins "a compact JSON number is not a pin -> no" "pins${T}no${T}infra/main.tf"
edit auth/secret.env "s/${DIG1}/${DIG2}/"
pins "a bare 64-hex value (a key) is not a pin -> no" "pins${T}no${T}auth/secret.env"
edit package.json 's/15.0.3/15.1.0/'
pins "a quoted manifest version is not a ref -> no" "pins${T}no${T}package.json"
edit auth/limits.js 's/0.7/0.1/'
pins "name:number off an image line is not a tag -> no" "pins${T}no${T}auth/limits.js"
git -C "${R}" mv Dockerfile Dockerfile.lock
pins "a rename into a lockfile name is judged at its old path -> no" "pins${T}no${T}Dockerfile"
git -C "${R}" update-index --add --cacheinfo "160000,${SHA1},vendor/sub"
git -C "${R}" commit -q -m sub
git -C "${R}" update-index --cacheinfo "160000,${SHA2},vendor/sub"
git -C "${R}" diff --cached HEAD >"${D}"
out="$(cd "${R}" && sh "${FP}" --diff "${D}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: a submodule bump -> no" "${out}" "pins${T}no${T}vendor/sub"
git -C "${R}" reset -q --hard HEAD

edit .github/workflows/ci.yml "s/actions\/checkout@${SHA1}/evil\/checkout@${SHA2}/"
pins "the action owner changed with the pin -> no" "pins${T}no${T}.github/workflows/ci.yml"
edit .github/workflows/ci.yml 's/timeout-minutes: 10/timeout-minutes: 90/'
pins "a timeout changed -> no" "pins${T}no${T}.github/workflows/ci.yml"
edit infra/main.tf 's/10.0.0.1/10.0.0.2/'
pins "an IP address is not a version -> no" "pins${T}no${T}infra/main.tf"
edit infra/main.tf 's/17.2-alpine/17.3-bookworm/'
pins "a version and another edit on one line -> no" "pins${T}no${T}infra/main.tf"
edit .github/workflows/ci.yml 's/make test/make test lint/'
put pnpm-lock.yaml 'lock: 2'
pins "a lockfile plus one logic line -> no" "pins${T}no${T}.github/workflows/ci.yml"
edit .github/workflows/ci.yml "s/# v4.2.0/# v4.2.0\\
  - run: echo added/"
pins "an added line with no removed partner -> no" "pins${T}no${T}.github/workflows/ci.yml"
put .github/workflows/new.yml "uses: a/b@${SHA1}"
pins "a new file -> no" "pins${T}no${T}.github/workflows/new.yml"
git -C "${R}" mv infra/main.tf infra/moved.tf
pins "a rename -> no" "pins${T}no${T}infra/moved.tf"
put uv.lock 'new lockfile'
pins "a new lockfile alone -> only" "pins${T}only${T}"
rm "${R}/pnpm-lock.yaml"
pins "a deleted lockfile -> no" "pins${T}no${T}pnpm-lock.yaml"
git -C "${R}" mv pnpm-lock.yaml old.lock
pins "a renamed lockfile -> no" "pins${T}no${T}pnpm-lock.yaml"

# macOS awk aborts on a Latin-1 byte in a UTF-8 locale; what it read before that
# is not the diff.
printf '/* caf\351 */ int allow = 0;\n' >"${R}/z.c"
git -C "${R}" add -A && git -C "${R}" commit -q -m latin1
edit Dockerfile 's/22.11.0/22.12.0/'
printf '/* caf\351 */ int allow = 1;\n' >"${R}/z.c"
git -C "${R}" diff HEAD >"${D}"
out="$(cd "${R}" && LC_ALL=en_US.UTF-8 sh "${FP}" --diff "${D}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: a file after a non-UTF-8 byte is still read -> no" "${out}" "pins${T}no${T}z.c"
mkdir -p "${WORK}/bin"
printf '#!/bin/sh\nprintf "pin\\tyes\\tDockerfile\\n"\nexit 2\n' >"${WORK}/bin/awk"
chmod +x "${WORK}/bin/awk"
out="$(cd "${R}" && PATH="${WORK}/bin:${PATH}" sh "${FP}" --diff "${D}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: a scan that dies part way -> unchecked, never only" "${out}" \
	"pins${T}unchecked${T}the diff scan failed part way"
git -C "${R}" reset -q --hard HEAD

: >"${D}"
out="$(cd "${R}" && sh "${FP}" --diff "${D}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: an empty diff -> unchecked" "${out}" "pins${T}unchecked${T}no file in the diff"
out="$(cd "${R}" && sh "${FP}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: no --diff -> silent" "${out}" ""

finish
