# Plan: SF-013

## Steps
1. Ownership-aware copy using `tier-layout.yaml`.
2. Migration runner + template + guide.
3. Migration skill.
4. Spoke cascade in `sync-workspace.sh`.
5. Registry + broadcast workflow.

## Files touched
`scripts/upgrade-factory.sh`, `migrations/*`, `skills/migrate-factory-structure/SKILL.md`, `templates/product-home/scripts/sync-workspace.sh`, `registry.yaml`, `.github/workflows/broadcast-upgrade.yml`

## Risks
The sample script in the course does `rm -rf` on `specs/_template`; restrict deletes to factory-owned paths and test against fixtures.
