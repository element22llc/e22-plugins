#!/usr/bin/env sh
# shellcheck disable=SC2015,SC2034,SC2153,SC2154 # lib.sh idioms, and names it assigns
. "$(dirname -- "$0")/../lib.sh"

# The scanner reads git's file list inside a work tree, so a WORK under some
# enclosing repo, or a developer's global excludes, would change what it sees.
export GIT_CEILING_DIRECTORIES="${WORK}" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

# ---------------------------------------------------------------------------
# scripts/scan-version-pins.sh - CI version-pin scanner (deterministic policy)
# (pins assembled via pin() so this file's source carries no name:NN literal.)
# ---------------------------------------------------------------------------
SCAN="${PLUGIN}/scripts/scan-version-pins.sh"
BUNDLED_POLICY="${PLUGIN}/policy/versions.yml"
scan() { # <dir>  -> sets `rc`; uses the bundled policy
	STEER_POLICY_FILE="${BUNDLED_POLICY}" sh "${SCAN}" "$1" >/dev/null 2>&1
	rc=$?
}

SD="${WORK}/scan1"
mkdir -p "${SD}"
printf 'services:\n  db:\n    image: %s\n' "$(pin postgres 11)" >"${SD}/compose.yaml"
scan "${SD}"
assert_rc "scan: denied pin -> exit 1" "${rc}" 1

printf 'services:\n  db:\n    image: %s # steer:allow-pin vendor LTS\n' "$(pin postgres 11)" >"${SD}/compose.yaml"
scan "${SD}"
assert_rc "scan: suppressed pin -> exit 0" "${rc}" 0

# Docker rejects a comment after FROM, so the marker may stand alone on the line above - for that pin only.
rm -f "${SD}/compose.yaml"
printf '# steer:allow-pin vendor LTS\nFROM %s\n' "$(pin node 18)" >"${SD}/Dockerfile"
scan "${SD}"
assert_rc "scan: marker alone on the line above a FROM -> exit 0" "${rc}" 0
printf '# steer:allow-pin vendor LTS\nFROM %s AS a\nFROM %s AS b\n' "$(pin node 18)" "$(pin node 18)" >"${SD}/Dockerfile"
scan "${SD}"
assert_rc "scan: it does not excuse the pin after that" "${rc}" 1
printf 'ARG A=%s # pin-ok: old\nFROM %s\n' "$(pin node 18)" "$(pin node 18)" >"${SD}/Dockerfile"
scan "${SD}"
assert_rc "scan: a trailing marker covers its own line only" "${rc}" 1

printf 'FROM %s\n' "$(pin node 22)" >"${SD}/Dockerfile"
scan "${SD}"
assert_rc "scan: supported pin -> exit 0" "${rc}" 0

# Templated / variable values are NOT resolved -> never false-positived.
printf 'services:\n  db:\n    image: postgres:${PG_MAJOR}\n' >"${SD}/compose.yaml"
rm -f "${SD}/Dockerfile"
scan "${SD}"
assert_rc "scan: templated value not flagged" "${rc}" 0

# Excluded dependency trees are skipped even with a denied pin inside.
mkdir -p "${SD}/node_modules/x"
printf 'image: %s\n' "$(pin postgres 11)" >"${SD}/node_modules/x/compose.yaml"
rm -f "${SD}/compose.yaml"
scan "${SD}"
assert_rc "scan: excluded dir (node_modules) skipped" "${rc}" 0

# Bash-mediated pin in a committed script IS caught (the hook can't see it).
printf '#!/bin/sh\ndocker run %s\n' "$(pin postgres 11)" >"${SD}/run.sh"
scan "${SD}"
assert_rc "scan: committed Bash pin caught -> exit 1" "${rc}" 1
rm -f "${SD}/run.sh"

# No policy file -> config error.
SDNP="${WORK}/scan-nopolicy"
mkdir -p "${SDNP}"
printf 'image: %s\n' "$(pin postgres 11)" >"${SDNP}/compose.yaml"
sh "${SCAN}" "${SDNP}" >/dev/null 2>&1
assert_rc "scan: missing policy -> exit 2" "$?" 2

# Inside a git work tree only tracked and untracked-not-ignored files are read.
SG="${WORK}/scan-git"
mkdir -p "${SG}/.helm-plugins/x" "${SG}/sub/.helm-plugins"
git -C "${SG}" init -q >/dev/null 2>&1
printf '.helm-plugins/\n' >"${SG}/.gitignore"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/.helm-plugins/x/compose.yaml"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/sub/.helm-plugins/compose.yaml"
scan "${SG}"
assert_rc "scan: git-ignored vendored dir skipped" "${rc}" 0
scan "${SG}/sub"
assert_rc "scan: git-ignored dir skipped from a subdirectory root" "${rc}" 0

printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/compose.yaml"
git -C "${SG}" add compose.yaml
scan "${SG}"
assert_rc "scan: tracked pin caught -> exit 1" "${rc}" 1
git -C "${SG}" rm -q --cached compose.yaml
rm -f "${SG}/compose.yaml"

printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/new.yml"
scan "${SG}"
assert_rc "scan: untracked-not-ignored pin caught -> exit 1" "${rc}" 1
rm -f "${SG}/new.yml"

mkdir -p "${SG}/sub dir"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/sub dir/my compose.yml"
scan "${SG}"
assert_rc "scan: filename with spaces caught -> exit 1" "${rc}" 1
rm -rf "${SG}/sub dir"

mkdir -p "${SG}/node_modules/x"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/node_modules/x/compose.yaml"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/README.md"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/gone.yml"
git -C "${SG}" add node_modules README.md gone.yml
rm -f "${SG}/gone.yml"
scan "${SG}"
assert_rc "scan: tracked dependency tree, prose and deleted path skipped" "${rc}" 0
git -C "${SG}" rm -rq --cached node_modules README.md gone.yml
rm -rf "${SG}/node_modules" "${SG}/README.md"

printf 'image: %s\n' "$(pin postgres 11)" >"${WORK}/outside.yml"
ln -s "${WORK}/outside.yml" "${SG}/link.yml"
git -C "${SG}" add link.yml
scan "${SG}"
assert_rc "scan: tracked symlink not followed" "${rc}" 0
git -C "${SG}" rm -q --cached link.yml
rm -f "${SG}/link.yml"

# A root the enclosing repo ignores is walked, not read as an empty file list.
mkdir -p "${SG}/.helm-plugins/y"
printf 'image: %s\n' "$(pin postgres 11)" >"${SG}/.helm-plugins/y/compose.yaml"
scan "${SG}/.helm-plugins/y"
assert_rc "scan: git-ignored root walked -> exit 1" "${rc}" 1

# An ignore-everything-then-whitelist .gitignore must not read as an ignored root.
SW="${WORK}/scan-whitelist"
mkdir -p "${SW}/sub/.vend"
git -C "${SW}" init -q >/dev/null 2>&1
printf '*\n!*/\n!*.yml\nsub/.vend/\n' >"${SW}/.gitignore"
printf 'image: %s\n' "$(pin postgres 11)" >"${SW}/sub/.vend/v.yml"
scan "${SW}"
assert_rc "scan: whitelist-style .gitignore still honored at the top level" "${rc}" 0

MARK="${WORK}/fsmonitor-ran"
printf '#!/bin/sh\n: >"%s"\n' "${MARK}" >"${WORK}/fsmonitor.sh"
chmod +x "${WORK}/fsmonitor.sh"
git -C "${SW}" config core.fsmonitor "${WORK}/fsmonitor.sh"
scan "${SW}"
[ ! -e "${MARK}" ] && ok || bad "scan: repo-configured core.fsmonitor was executed"
git -C "${SW}" config --unset core.fsmonitor

printf 'image: %s\n' "$(pin postgres 11)" >"${SW}/top.yml"
out="$(STEER_POLICY_FILE="${BUNDLED_POLICY}" sh "${SCAN}" "${SW}/" 2>&1)"
assert_has "scan: trailing-slash root keeps one slash" "${out}" "${SW}/top.yml:1:"
rm -f "${SW}/top.yml"

# A failing `git ls-files` falls back to the walk rather than scanning nothing.
SHIM="${WORK}/git-shim"
mkdir -p "${SHIM}"
REAL_GIT="$(command -v git)"
printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = ls-files ] && exit 1; done\nexec "%s" "$@"\n' "${REAL_GIT}" >"${SHIM}/git"
chmod +x "${SHIM}/git"
PATH="${SHIM}:${PATH}" STEER_POLICY_FILE="${BUNDLED_POLICY}" sh "${SCAN}" "${SG}" >/dev/null 2>&1
assert_rc "scan: failing ls-files falls back to the walk -> exit 1" "$?" 1

# Outside git a .gitignore means nothing: the walk still reads the vendored dir.
SN="${WORK}/scan-nogit"
mkdir -p "${SN}/.helm-plugins"
printf '.helm-plugins/\n' >"${SN}/.gitignore"
printf 'image: %s\n' "$(pin postgres 11)" >"${SN}/.helm-plugins/compose.yaml"
scan "${SN}"
assert_rc "scan: non-git root walked -> exit 1" "${rc}" 1

# End of life: a warning that names the line, never a failure. The dates sit beside the policy file.
SE="${WORK}/scan-eol"
EP="${WORK}/eol-policy"
mkdir -p "${SE}" "${EP}"
cp "${BUNDLED_POLICY}" "${EP}/versions.yml"
cat >"${EP}/eol.yml" <<'EOF'
schema: 1

products:
  redis:
    "7": "2029-12-01"
    "8.0": "2026-12-01"
    "8.1": "2026-12-01"
  node:
    "24": "2028-04-30"
    "26": "2029-04-30"
EOF
eolscan() { # <today> <product> <version> [trailing comment] - sets out + rc
	printf 'FROM %s%s\n' "$(pin "$2" "$3")" "${4:-}" >"${SE}/Dockerfile"
	out="$(STEER_TODAY="$1" STEER_POLICY_FILE="${EP}/versions.yml" sh "${SCAN}" "${SE}" 2>&1)"
	rc=$?
	printf '%s' "${rc}" >"${RC_FILE}"
}
eolscan 2027-12-15 node 24
assert_has "scan: end of life within six months -> warning with its line" "${out}" \
	"^::warning file=${SE}/Dockerfile,line=1::$(pin node 24) reaches end of life on 2028-04-30\\."
assert_rc "scan: an end-of-life warning never fails the scan" "${rc}" 0
eolscan 2027-12-15 node 24.3
assert_has "scan: a minor of a major-only cycle matches its major" "${out}" "$(pin node 24.3) reaches end of life"
eolscan 2027-10-29 node 24
assert_empty "scan: end of life more than six months away -> silent" "${out}"
eolscan 2028-04-30 node 24
assert_has "scan: past end of life -> said so" "${out}" "$(pin node 24) reached end of life on 2028-04-30"
eolscan 2027-12-15 redis 8.0
assert_has "scan: minor cycle matched exactly" "${out}" "$(pin redis 8.0) reached end of life on 2026-12-01"
eolscan 2027-12-15 redis 8.10
assert_empty "scan: a cycle with no date -> silent, not read as 8.1" "${out}"
eolscan 2027-12-15 redis 8
assert_empty "scan: a tag floating on the newest major -> silent" "${out}"
eolscan 2027-12-15 node 24 " # steer:allow-pin RDS parity"
assert_empty "scan: a deliberate pin gets no end-of-life warning" "${out}"
eolscan 2099-01-01 node 16
assert_rc "scan: a denied pin still fails" "${rc}" 1
printf '%s' "${out}" | grep -q '::warning' && bad "scan: a denied pin is reported once, as denied (got: ${out})" || ok
rm -f "${EP}/eol.yml"
eolscan 2099-01-01 node 24
assert_empty "scan: no dates file -> silent" "${out}"

# The shipped pair: consumer layout, real dates, far enough ahead that every dated cycle is past.
SC="${WORK}/scan-consumer"
mkdir -p "${SC}"
cp -R "${PLUGIN}/templates/scaffold/policy" "${PLUGIN}/templates/scaffold/scripts" "${SC}/"
node_floor="$(sed -n '/^  node:/,/minimum/s/.*minimum_supported: "\(.*\)"/\1/p' "${BUNDLED_POLICY}")"
printf 'FROM %s\n' "$(pin node "${node_floor}")" >"${SC}/Dockerfile"
out="$(cd "${SC}" && STEER_TODAY=2099-01-01 sh scripts/scan-version-pins.sh . 2>&1)"
assert_has "scan: shipped scanner reads the shipped dates" "${out}" "^::warning file=Dockerfile,line=1::$(pin node "${node_floor}") reached end of life on"

finish
