# Runbooks and environments - [Product Name]

<!-- Dev-facing, never published to the in-app help. Created once the
product is deployed. One runbook per operation in this folder, from the
runbook template; a runbook kept beside its code (an infra/README.md section)
stays there and is linked from the index. -->

## Runbooks

| Operation | Runbook | When |
|---|---|---|
| [Operation] | [link] | [When to use it] |

Logs and alerts: [where they live].

## Environments

<!-- Non-secret pointers only: public URLs, health checks, dashboard and log
links. Never a connection string or credential: secrets live in the declared
store, and only their variable names are in .env.example. How environments
deploy and promote: infra/README.md. -->

| Environment | URL | Health check | Notes |
|---|---|---|---|
| non-prod | | | |
| prod | | | |
