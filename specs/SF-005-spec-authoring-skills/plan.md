# Plan: SF-005

## Steps
1. Write `draft-cross-repo-spec` with a step list, file templates by reference, and a final linter run.
2. Write `decompose-to-issues` with explicit shell snippets for SHA capture, dependency check (read each dependency's spec status), duplicate search (`gh issue list --search "Feature-ID: <id>"`), and issue creation.
3. Dry-run mode (`DRY_RUN=1`) that prints the `gh` commands instead of running them.

## Files touched
`skills/draft-cross-repo-spec/SKILL.md`, `skills/decompose-to-issues/SKILL.md`

## Risks
Dependency status lives in another feature's `spec.md`; a stale local clone gives a wrong answer, so the skill pulls first.
