# Plan: SF-007

## Steps
1. `init-product.sh` using `git archive` of the core tag into a temp dir.
2. `sync-workspace.sh` with `yq` to read `workspace.yaml`.
3. `run-local-factory.sh` with an adapter table; verify each CLI's current non-interactive flags before coding.
4. bats tests using local bare repos as fake remotes.

## Files touched
`scripts/init-product.sh`, `templates/product-home/scripts/*.sh`, `tests/scripts/*.bats`

## Risks
Agent CLI flags change often; keep adapters in one place and test them in SF-016.
