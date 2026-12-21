---
feature_id: SF-014-core-release-v1
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-001-factory-conventions, SF-002-product-home-template, SF-003-service-spoke-template, SF-004-compliance-linter, SF-005-spec-authoring-skills, SF-006-implement-sdd-issue-skill, SF-007-workspace-and-local-runner, SF-008-verify-contracts-workflow, SF-009-agent-dispatch-workflow, SF-010-pr-gates-a-to-c, SF-011-blind-semantic-reviewer, SF-012-retry-cap-and-status-sync]
max_acu_budget: 10
max_agent_minutes: 60
max_ci_retries: 3
milestone: M4
---
# SF-014 Core release v1.0.0

## Intent
Cut the first pinned release that hubs and spokes can reference with `@v1.0.0`.

## Scope
In:
- Core `README.md`: the three tiers, the lifecycle from idea to merged PR, quickstart (init → sync → draft spec → decompose → run local or cloud), required secrets and org settings, supported runners.
- `CHANGELOG.md`, `migrations/MIGRATION_GUIDE.md` v1.0.0 baseline entry.
- `chmod +x` on every `.sh` (checked in CI).
- Core CI: shellcheck, actionlint, bats, schema tests, linter on stamped templates.
- Annotated tag `v1.0.0` and a GitHub release with notes.
Out: SF-013 features (they ship as v1.1.0).

## Acceptance criteria
1. Core CI green on `main` at the tagged commit.
2. `git ls-files -s '*.sh'` shows mode 100755 for every script.
3. Following the README quickstart on a clean machine reaches a passing linter on a new hub in under 15 minutes.
4. Smoke test phases 1 to 4 (SF-016) pass against `@v1.0.0`.

## Open questions
- None.

## Decisions
- Version history before v1.0.0 is kept as pre-releases v0.2.0 to v0.5.1 in `CHANGELOG.md`; v1.0.0 is the
  migration baseline. Manual upgrade steps live in `migrations/MIGRATION_GUIDE.md` until SF-013 automates them.
- Core CI pins its own actions by commit SHA (like the reusable workflows) and fails on a non-executable `.sh`.
- The tag and the GitHub release are made by a human (cloud sessions cannot push tags).
- Known, not fixed in v1.0.0: `actions/create-github-app-token` warns that `app-id` is deprecated for `client-id`;
  switching needs a new secret per repo, so it waits for a later release.
