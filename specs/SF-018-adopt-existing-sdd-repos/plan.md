# Plan: SF-018

## Steps
1. Fixtures: a Spec Kit-style repo and a plain `specs/` repo, each with two feature specs, a constitution and code.
2. Layout detection and the add / merge / leave-alone file plan, with `--dry-run`.
3. Merge rules for the spoke constitution and the agent router files.
4. Spec lift into the hub with frontmatter and `Source:` lines.
5. `adopt-sdd-repo` skill for the semantic mapping and the human questions.
6. Docs: README section, migration-guide note.

## Files touched
`scripts/adopt-service.sh`, `scripts/lib/adopt.py`, `skills/adopt-sdd-repo/SKILL.md`, `tests/adopt.bats`,
`tests/fixtures/adopt/`, `README.md`, `migrations/MIGRATION_GUIDE.md`, `docs/conventions.md`

## Risks
- Overwriting a team's own constitution or agent instructions: merges append, never replace, and the tests compare
  every pre-existing file byte for byte apart from the appended block.
- Feature ID clashes in the hub: refuse and report rather than overwrite (decision pending in Open questions).
