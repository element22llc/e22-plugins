# Dockerfile reference templates

**On-demand, not bootstrap-installed.** These are the starting-point container
images for a product's **deployable apps**. Unlike the rest of the scaffold, they
are *not* copied into a repo at `/steer:init` time - a fresh repo has no app yet,
and a Dockerfile with nothing to build would ship broken. They are instantiated
**when the first deployable app is created** and then owned by the product, the
same way `compose.yaml` is adapted per repo.

## Which profiles get one

Only **`app`** and **`service`** - the profiles that deploy as containers (default
target: AWS ECS). **`library`** and **`cli`** publish to package registries and
**`infra`** provisions cloud resources, so none of them get a Dockerfile.

## Where it lands

In a pnpm monorepo each `apps/<app>/` is independently deployable, so:

- The Dockerfile installs at **`apps/<app>/Dockerfile`** (one per deployable app).
- `.dockerignore` installs at the **repo root** - the build context is the repo
  root (`docker build -f apps/<app>/Dockerfile .`) so the lockfile and workspace
  `packages/` are in scope. Its source is stored here **without the leading dot**
  (`templates/docker/dockerignore`) - the same convention the scaffold bundle
  uses, so it cannot act on this plugin repo. Add the dot when you install it.

## When it is instantiated

- **`/steer:build`** - when it scaffolds the real first app (step 5).
- **`/steer:adopt`** - Phase 10, for an already-deployable app that has no
  Dockerfile (copy-and-adapt, never clobber an existing one).
- **Spec-first work** - when a feature adds the first `apps/<app>`, add its
  Dockerfile from here (the `apps/README.md` scaffold points here).

## Pick by stack

| Template | Stack | Notes |
|---|---|---|
| `Dockerfile.node` | Node / Next.js (the default) | Multi-stage; requires `output: "standalone"` + `outputFileTracingRoot` set to the repo root in `next.config`. Set the `APP` build arg to the app dir. The build stage runs `pnpm fetch` from the lockfile **alone** (no `package.json` or workspace manifests) so the store layer caches until dependencies change and works whether or not `packages/` exists. Node 25+ ships no corepack, so pnpm is copied from the official `ghcr.io/pnpm/pnpm` image and switches itself to the root `packageManager` version, which must be the mise-pinned pnpm that wrote `pnpm-lock.yaml`. Drop the `public/` COPY if the app has no `public/`. |
| `Dockerfile.python` | Python / FastAPI + uv | Multi-stage `uv sync --frozen`; point the CMD at the app's ASGI entry point. The image copies only `apps/<app>/`; a service that imports shared workspace packages needs extra `COPY` lines (and a uv workspace) before `uv sync`. |

## In-app help

`Dockerfile.node`'s `docs` stage builds the app guide (`spec/app/`, minus
`runbooks/`) with the scaffold's `scripts/docs-build.sh` and copies the static
pages to `apps/<app>/public/help/`; the HTML is never committed. Locally,
`mise run docs:build` writes the same pages to the git-ignored `build/help/`,
and `mise run docs:serve` previews them. The build is strict, so `ci:image`
fails on a broken link or a `nav` entry for a deleted page. `Dockerfile.python`
has no docs stage: a Python service has no UI to host help. In an OpenSpec
repo the guide is `openspec/steer/app/`: name that folder in the stage's `COPY`
line and in `docs_dir` of `zensical.toml`. A polyrepo member
has no `spec/app/` of its own (the guide lives in the workspace), so delete the
docs stage and its `COPY --from=docs` line there.

The app does the rest, per product:

- **Route `/help`.** Pages are plain `.html` files (`use_directory_urls =
  false`), so they serve straight from `public/help/`; only `/help` itself
  needs a `next.config` rewrite to `/help/index.html`.
- **Decide who reads it - authorization, a high-risk area: plan first.** A
  proxy session check runs on `public/` files only when the `proxy.ts`
  matcher includes `/help/:path*`, and Next.js calls a proxy check optimistic
  (it reads the cookie, not the session). A route handler that serves the
  pages from a folder outside `public/` (change the docs stage's `COPY`
  target) runs the full session check. Public help needs no check and is the
  client's call. Whichever you take, a CDN in front of the app must not cache
  `/help` past it. Record the choice in the help feature's `contract.md`.
- **Look like the product.** Set the palette and logo in `zensical.toml`'s
  `[project.theme]` from `DESIGN.md`; the nav's "Back to the app" links to
  `/`. A page with a Mermaid diagram loads mermaid.js from unpkg.com in the
  reader's browser, so a strict Content-Security-Policy must allow it, or the
  guide carries no diagrams.

## Base-image pinning

The `FROM` major must satisfy `policy/versions.yml` (today: `node >= 22`,
`python >= 3.11`) - the version-pin scanner and hook enforce it in CI and locally.
Keep it in sync with `mise.toml`'s runtime pin; a deliberately older base says
why with `# steer:allow-pin <reason>` alone on the line above its `FROM`, where
Docker accepts no trailing comment. The Node template tracks the Active LTS line
(Node 26 since 2026-10-28).

## Runtime hardening

Both runtime stages apply Debian's security updates (`apt-get upgrade`) and delete
the package manager the base image bundles - npm and Node's C headers, or pip. The
app never runs them, yet they carry most of an official image's HIGH/CRITICAL CVEs,
and an official image routinely trails Debian's security fixes. Keep both steps when
you adapt a template: `ci:image` scans what this stage leaves. The deploy build must
not reuse a cached layer for that step (`docker build --no-cache`, or no layer cache
in the deploy job), or it ships an older image than the one CI scanned.

## CI

The scaffold `.github/workflows/ci.yml` **builds every `apps/*/Dockerfile` (and a
root `Dockerfile`, if any) when present, then scans each image with `trivy image`**
for HIGH/CRITICAL CVEs that have a fix - no registry push, no credentials. That is
what keeps an instantiated Dockerfile from rotting. A finding is fixed by a rebuild
on a newer base or an upgrade, or waived in `.trivyignore.yaml` with a `statement`
and an `expired_at` date. When no Dockerfile exists the step is skipped with a
notice, so a green `ci` never falsely implies an image built. Pushing/deploying the
image is a per-app concern (confirm the target per app) and lives outside this
stack-agnostic CI.
