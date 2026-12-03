# Architecture diagram

The **living, global view of the system** - the one picture a new contributor (or
Claude) opens to see how the pieces fit. [`ARCHITECTURE.md`](../../ARCHITECTURE.md)
links here rather than inlining a diagram, so this file is the single home for the
system-level diagram and the narrative there stays prose + tables.

**Keep it current** - update this diagram in the *same PR* that changes the stack,
adds/removes/renames an app or package, or reshapes cross-component data flow
(living-docs rule). A stale architecture diagram is worse than none.

**Which tier are you on?** Full how-to (diagram types, LikeC4 setup, drift
discipline) is in **`/steer:reference architecture-diagrams`**.

- **Tier 1 - Mermaid (default, no toolchain).** Hand-author the blocks below. They
  render natively in GitHub's file view and in the docs site - nothing to install.
- **Tier 2 - LikeC4 (opt-in).** Define a C4 model in the sibling folder
  `architecture/` (`architecture/*.likec4` is the *model*; this file is the
  *rendered diagram*) and generate the Mermaid below from it (`mise run
  diagrams:render` - see the reference topic). When on Tier 2 the blocks the model
  generates (context, containers, any sequence view) are **generated; do not
  hand-edit** - edit the `.likec4` source and regenerate. Data flow, Deployment
  and Data model stay hand-authored unless you generate them too.

## System context & containers

*Replace the placeholders with the real apps, packages, datastores, and external
systems. Group deployable containers in subgraphs; keep it to the level a reader can
hold in their head - link detailed/per-area diagrams from the list at the bottom.*

```mermaid
flowchart TD
    user([User / role])

    subgraph system[This system]
        web["Web app<br/>apps/web"]
        api["API / server<br/>apps/api"]
        core["Domain services<br/>packages/core"]
    end

    db[("Primary datastore")]
    ext["External service<br/>(e.g. auth, payments)"]

    user --> web
    web --> api
    api --> core
    core --> db
    api --> ext
```

## Data flow

*Where data enters, where it is stored, and what leaves your perimeter - the
diagram a client's security or privacy review asks for. Hand-authored unless you
generate it from the model - then say so here. One subgraph per trust zone;
label each arrow with the kind of data it carries (Public, Internal, PII,
Credentials, Payment). A label you have not
confirmed with the PO or dev stays in brackets. Update it in the PR that adds an
external integration, a datastore, or a new kind of stored data. If this system
stores and sends nothing, replace the block with one line:
`N/A - <reason>`.*

```mermaid
flowchart LR
    subgraph device["Zone: user device"]
        browser["Browser"]
    end

    subgraph ours["Zone: our cloud account"]
        app["Web app / API<br/>apps/web"]
        db[("Primary datastore")]
    end

    subgraph third["Zone: third parties"]
        idp["e.g. auth provider"]
        mail["e.g. email service"]
    end

    browser -- "[Credentials, PII]" --> app
    app -- "[PII]" --> db
    app -- "[Credentials]" --> idp
    app -- "[PII: email address]" --> mail
```

## Deployment

*Where each container runs in each environment, and how code reaches
production. Hand-authored unless you generate it from the model - then say so
here. Name the environments
`policy/delivery.yml` declares; update this in the PR that changes an
environment, a hosting service, or the promotion path. Until an environment
exists, replace the block with one line: `N/A - <reason>`. Literal network
topology is the separate D2 file (`/steer:reference architecture-diagrams`).*

```mermaid
flowchart LR
    ci["CI<br/>GitHub Actions"]
    registry[("Image registry")]

    subgraph nonprod["Environment: non-prod"]
        np_app["apps/web<br/>(e.g. container service)"]
        np_db[("PostgreSQL")]
    end

    subgraph prod["Environment: prod"]
        p_app["apps/web"]
        p_db[("PostgreSQL")]
    end

    ci -- "merge to main" --> registry
    registry --> np_app
    registry -- "promotion" --> p_app
    np_app --> np_db
    p_app --> p_db
```

## Data model

*The core domain entities and how they relate - names and relationships only,
no columns. Hand-authored unless you generate it from the model - then say so
here. Update it in the PR whose migration
adds, removes or renames an entity. If this repo owns no persistent schema,
replace the block with one line: `N/A - <reason>`.*

```mermaid
erDiagram
    ORGANIZATION ||--o{ USER : "has"
    USER ||--o{ PROJECT : "owns"
    PROJECT ||--o{ ITEM : "contains"
```

## Request -> response flow

*The primary path through the layers (UI -> server -> services -> data). Replace with a
representative flow; add more sequence blocks only for flows that aren't obvious from
the container diagram above.*

```mermaid
sequenceDiagram
    actor User
    participant Web as Web app
    participant API as API
    participant Core as Domain services
    participant DB as Datastore

    User->>Web: Action
    Web->>API: Request
    API->>Core: Invoke use-case
    Core->>DB: Query / write
    DB-->>Core: Result
    Core-->>API: Domain result
    API-->>Web: Response
    Web-->>User: Rendered view
```

## Detailed & per-area diagrams

Link deeper diagrams that don't belong in the global view above - they live in this
folder or a subfolder and are referenced (not inlined) from here.

- [none yet - add links as the system grows]
