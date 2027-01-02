#!/usr/bin/env sh
# steer - renders the technical docs into build/technical-docs.pdf with pandoc + Typst, no browser.
# Rationale: the steer plugin's templates/reference/ARCHITECTURE-DIAGRAMS.md -> "Technical docs PDF".
# Usage: sh scripts/docs-pdf.sh [latest|production]; `mise run docs:pdf` supplies the pinned tools.
set -eu

edition="${1:-latest}"
case "${edition}" in
latest | production) ;;
*)
	printf 'usage: sh scripts/docs-pdf.sh [latest|production]\n' >&2
	exit 2
	;;
esac

assets="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)/docs-pdf"
work=build/docs-pdf
out=build/technical-docs.pdf
rm -rf "${work}"
mkdir -p "${work}"

# An OpenSpec repo keeps the runbooks and the ADRs here.
docs=spec
[ ! -d openspec/steer ] || docs=openspec/steer

# The reading order. Each name is load-bearing (ARCHITECTURE-DIAGRAMS.md); a missing one is skipped.
set -- ARCHITECTURE.md spec/design/architecture-diagram.md
if [ -f spec/design/infrastructure.svg ]; then
	printf '# Infrastructure topology\n\n![](../../spec/design/infrastructure.svg)\n' >"${work}/infrastructure.md"
	set -- "$@" "${work}/infrastructure.md"
fi
set -- "$@" infra/README.md "${docs}/app/runbooks/README.md"
for f in "${docs}"/app/runbooks/*.md; do
	[ "${f}" = "${docs}/app/runbooks/README.md" ] || set -- "$@" "${f}"
done
for f in "${docs}"/decisions/*.md; do
	set -- "$@" "${f}"
done

# One document, each file in a div that names its source, so the filter can resolve
# relative links and images file by file. Leading YAML frontmatter is dropped.
for f in "$@"; do
	[ -f "${f}" ] || continue
	printf '::: {.steer-source source="%s"}\n\n' "${f}"
	awk 'NR == 1 && /^---[ \t]*$/ { fm = 1; next } fm && /^(---|\.\.\.)[ \t]*$/ { fm = 0; next } !fm' "${f}"
	printf '\n:::\n\n'
done >"${work}/docs.md"

product="$(sed -n 's/^# //p' README.md 2>/dev/null | head -n 1)"
[ -n "${product}" ] || product="$(basename "$(pwd)")"
sha="$(git rev-parse --short=12 HEAD 2>/dev/null || printf 'no-commit')"
git diff --quiet HEAD -- 2>/dev/null || sha="${sha} + uncommitted changes"
date="$(date -u +%Y-%m-%d)"
version="${STEER_PDF_VERSION:-$(find .changes -maxdepth 1 -name '*.md' ! -name 'header.tpl.md' -exec basename {} .md \; 2>/dev/null |
	sed 's/^v//' | sort -V | tail -n 1)}"
version="${version#v}"
if [ "${edition}" = production ]; then
	subtitle="Production release v${version:-unreleased}"
	label="v${version:-unreleased}"
else
	subtitle="Latest from the default branch - not the production version"
	label="latest, not production"
fi
footer="$(printf '%s - %s - %s - commit %s' "${product}" "${label}" "${date}" "${sha}" | sed 's/[\\"]/\\&/g')"
printf '#set page(footer: context { set text(size: 8pt); [#"%s"]; h(1fr); counter(page).display("1 / 1", both: true) })\n' \
	"${footer}" >"${work}/footer.typ"

STEER_PDF_WORK="${work}" STEER_PDF_FONT="${assets}/Inter-Regular.ttf" STEER_PDF_MERMAN_CONFIG="${assets}/merman.json" \
	pandoc "${work}/docs.md" --from markdown-citations-tex_math_dollars-raw_tex-yaml_metadata_block-subscript-superscript --output "${out}" --pdf-engine=typst \
	--pdf-engine-opt=--ignore-system-fonts --pdf-engine-opt=--font-path="${assets}" \
	--lua-filter="${assets}/filter.lua" --include-in-header="${work}/footer.typ" \
	--toc --toc-depth=2 --variable=papersize:a4 \
	--metadata=title:"${product} - technical documentation" --metadata=subtitle:"${subtitle}" --metadata=date:"${date} - commit ${sha}"
printf 'Wrote %s (%s edition).\n' "${out}" "${edition}"
