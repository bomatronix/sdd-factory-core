# Plan: SF-001

## Approach
Schema-first. Write the JSON Schemas and layout manifest, then the reference doc that explains them.

## Steps
1. Draft `spec-frontmatter.schema.json` (draft 2020-12) with enums and `additionalProperties: false`.
2. Write valid and invalid fixtures under `tests/fixtures/frontmatter/`.
3. Write `tier-layout.yaml` from the target trees in the course diagram.
4. Write `dispatch-event.schema.json`.
5. Write `docs/conventions.md` (lifecycle table, labels, trailers, branches, semver policy).
6. Write ADR 002 after the auth decision.

## Files touched
`schemas/*`, `tests/fixtures/frontmatter/*`, `docs/conventions.md`, `docs/decisions/002-cross-repo-auth.md`

## Risks
Changing these later is a structural (minor) version bump with a migration; get field names right now.
