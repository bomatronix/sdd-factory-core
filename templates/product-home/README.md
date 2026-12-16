# {{PRODUCT_NAME}} home

Product hub for **{{PRODUCT_NAME}}**: global rules, cross-repo specs and locked contracts.
Built on [`sdd-factory-core`](https://github.com/{{ORG}}/sdd-factory-core) `{{FACTORY_VERSION}}`.

## Mission

_One paragraph: who {{PRODUCT_NAME}} serves and the outcome it exists to deliver._

## Setup

1. Clone this repo.
2. List service repositories in `workspace.yaml`.
3. Run `./scripts/sync-workspace.sh` to clone them into `repos/` and install factory skills.
4. Run `<path-to-sdd-factory-core>/scripts/check-factory-compliance.sh .` and expect exit code 0.

## Working on a feature

1. Draft: ask your agent to run the `draft-cross-repo-spec` skill.
2. Review and approve the spec, then set `status: ready-for-issues`.
3. Decompose: run `decompose-to-issues` to open one issue per affected service.
4. Implement in the cloud (label `agent-ready`) or locally:
   `./scripts/run-local-factory.sh <feature-id> <service> [claude|codex|opencode]`.
