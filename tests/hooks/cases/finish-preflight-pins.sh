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
}'
	put package.json '{ "dependencies": { "next": "^15.0.3" } }'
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
edit infra/main.tf "s/17.2-alpine@sha256:${DIG1}/17.3-alpine@sha256:${DIG2}/; s/~> 5.1/~> 5.2/"
edit package.json 's/15.0.3/15.1.0/'
put pnpm-lock.yaml 'lock: 2
added: yes'
pins "SHA, digest, image tag, operator and quoted versions plus a lockfile -> only" "pins${T}only${T}"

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

: >"${D}"
out="$(cd "${R}" && sh "${FP}" --diff "${D}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: an empty diff -> unchecked" "${out}" "pins${T}unchecked${T}no file in the diff"
out="$(cd "${R}" && sh "${FP}" pins 2>/dev/null)"
assert_eq "finish-preflight-pins: no --diff -> silent" "${out}" ""

finish
