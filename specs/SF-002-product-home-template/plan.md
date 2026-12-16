# Plan: SF-002

## Steps
1. Write AGENTS.md router first; measure size with `wc -c`.
2. Write constitution template with section headings the linter will require (SF-004).
3. Add spec templates copied from `specs/_template/` in this repo.
4. Add workflow and script stubs with pinned `@{{FACTORY_VERSION}}` refs.
5. Add `workspace.yaml` example with two services (`web-frontend`, `billing-service`).

## Files touched
`templates/product-home/**`

## Risks
Router bloat over time; the 16 KiB limit is enforced by SF-004.
