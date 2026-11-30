## High-risk areas

These take **a vetted plan before any code** - do not propose architectural
changes here speculatively:

- **Auth & sessions** - sign-in/up, password reset, token issuance, session invalidation
- **Authorization & permissions** - role checks, access control, multi-tenancy boundaries
- **Database migrations** - schema changes, backfills, migration scripts
- **Infrastructure** - anything in `/infra`, especially networking, IAM, secret stores
- **Secrets handling** - anything reading, writing, or transmitting credentials/keys/tokens
- **Deletion logic** - hard deletes, cascading deletes, retention/cleanup jobs
- **Billing & payments** - pricing, charging, refunds, subscription state
- **Deployment & release logic** - CI/CD workflows, release scripts, feature-flag rollouts

Handling: contract or ADR first; the plan vetted before any code; smaller PRs;
line-by-line review; validate in non-prod before prod. **The dev signs the plan
off first only where it is hard to reverse**: it deletes or rewrites stored
data (a destructive migration, a backfill, deletion or retention logic),
changes security or access posture (sign-in, sessions, tokens, roles, tenant
boundaries), touches `/infra`, real credentials, payment data or real
third-party calls, or changes how production deploys or releases. Elsewhere build on the vetted plan and put it
under the PR's *Notes for the reviewer* - the review is the gate. With no dev in
the session, in/out scope recorded on the issue comes first: `@claude implement
this` alone is not enough here.

**Pre-production relaxation:** while the product is pre-production (nothing
deployed, no real users or data), these areas may be built for real locally
with no sign-off - document each choice as you go and list them in the PR so
review hardens them at productionization. Pre-production is a property of the
**product, not the laptop**. **Never relaxed:** real secrets or credentials,
`/infra`, deploys, real third-party calls - a plan touching one is handled as
in production.

### Secrets handling

- **Never commit a secret** - not in code, configs, `mise.toml`, specs, or
  commit messages. A committed one is compromised: stop, tell the dev, and
  rotate it; don't just delete the line.
- **Local development:** config lives in a git-ignored `.env` / `.env.local`,
  holding what the app needs to boot - local Compose URLs and freshly generated
  local-only values, never anything copied from a deployed environment. Document
  the *names* in `.env.example`; `.worktreeinclude` carries the file into each
  new worktree.
- **Deployed environments:** secrets live in **the declared store** - the org
  pack's, or an ADR's if this repo chose another - injected at deploy/runtime,
  never baked into images or CI logs. No declared store yet is a question for
  the dev, not a default you pick. Non-secret config may live in `mise.toml`'s
  `[env]`; secrets may not.
