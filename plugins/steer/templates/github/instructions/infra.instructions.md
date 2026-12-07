---
applyTo: '**/*.tf,**/*.tofu,**/*.hcl,**/*.tfvars,**/*.tf.json,infra/**,live/**,modules/**,roles/**,playbooks/**,inventory/**'
description: Infrastructure-as-code stack standards - applied when editing Terraform/OpenTofu/Terragrunt/Ansible/Pulumi files.
---
<!-- Generated from the steer plugin's rules/12-stack-infra.md - do not edit by hand. Refresh with /steer:setup sync from Claude Code in a managed repo, or mise run gen:copilot in the plugin repo. -->

## Stack - infrastructure / IaC (e22 org pack)

> **Applies only to a repo on the e22 org pack** - `policy/org.yml` with `pack: e22`, which is also what an absent file means. A repo that declares another pack skips this section and follows the vendor-neutral core rules, which name no product.

This repo does infrastructure-as-code and follows the e22 org pack. The
universal core still applies (mise pinning, the `/spec` spine, CI hygiene); the
stack below replaces the app defaults. Deviations are ADRs, same as any stack choice.

- **IaC engine:** OpenTofu (or Terraform) for cloud resources; Ansible for host
  configuration/provisioning; Pulumi only with an ADR. **Orchestration/DRY:**
  Terragrunt for OpenTofu/Terraform.
- **Toolchain:** pinned in the **root** `mise.toml` for a root-level infra repo
  (`opentofu`/`terragrunt`/`ansible`/`node`/`uv`), or in `infra/mise.toml` for a
  nested `/infra` dir of an app monorepo. Commit `mise.lock`. The `node` runtime
  is still pinned (agent tooling needs it), but there is **no Node project layer** -
  no `package.json`/`biome.json`. `compose.yaml` ships from the core scaffold;
  keep it only if the repo runs local backing services.
- **Layout:** `live/` (deployable units, per-env `terragrunt.hcl`) + `modules/`
  for OpenTofu/Terraform; `roles/` + `playbooks/` (or `site.yml`) + `inventory/`
  for Ansible. Detail in `/infra/README.md` (monorepo) or the repo README.
- **Validate locally before CI:** `tofu fmt -check` + `tofu validate` /
  `terragrunt run --all validate`; `ansible-lint` + `yamllint` for Ansible. These
  run in CI too.
- **State & secrets:** remote state with locking (S3 `use_lockfile`); secrets in
  the cloud secret store (SSM Parameter Store `SecureString` / Secrets Manager),
  Ansible Vault for Ansible - never committed (see Secrets handling). Commit
  provider lockfiles (`.terraform.lock.hcl`).
- **Deployed images are rescanned at the registry:** ECR enhanced scanning,
  continuous, with an explicit monitoring window and HIGH/CRITICAL findings
  routed to alerting (the scaffold's `infra/README.md` -> Vulnerability
  scanning; an infra repo carries it in its own README).
- **Pin image/provider/role majors** the same way app stacks pin them; a
  deliberately older pin says why on its line: `# steer:allow-pin <reason>`.
