# Plan: SF-018

## Steps
1. Fixture product: three repos with specs in different shapes (Spec Kit, ad hoc `docs/`, OpenAPI only), one
   cross-repo feature and one deliberate conflict.
2. `adopt-inventory.sh` + `scripts/lib/adopt.py inventory`: walk `repos/*`, classify sources, write
   `adoption/inventory.yaml` (schema in `schemas/adoption-inventory.schema.json`).
3. `adopt-sdd-repos` skill, synthesis half: proposal format (`adoption/proposal.md` template), cross-repo grouping,
   conflict list, constitution suggestions.
4. Apply: `adopt-apply.sh` reads the approved proposal; writes hub specs and contracts; merge-safe spoke onboarding
   (extends `onboard-service.sh` with an append mode).
5. Idempotency and the linter run on all repos.
6. Docs: README section, migration-guide note, conventions entry for `adoption/`.

## Files touched
`scripts/adopt-inventory.sh`, `scripts/adopt-apply.sh`, `scripts/lib/adopt.py`, `scripts/onboard-service.sh`,
`skills/adopt-sdd-repos/SKILL.md`, `schemas/adoption-inventory.schema.json`, `templates/product-home/adoption/`,
`tests/adopt.bats`, `tests/fixtures/adopt/`, `README.md`, `migrations/MIGRATION_GUIDE.md`, `docs/conventions.md`

## Risks
- Synthesis quality varies with how messy the sources are: the proposal is a review step, never applied without a
  human, and every inferred feature is flagged.
- Overwriting a team's files: apply only appends; tests compare every pre-existing file byte for byte apart from the
  appended block.
- Large products: the inventory stores paths and sizes, and the skill reads sources on demand rather than all at once.
