---
feature_id: SF-006-implement-sdd-issue-skill
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-001-factory-conventions, SF-003-service-spoke-template]
max_acu_budget: 25
max_agent_minutes: 60
max_ci_retries: 3
milestone: M2
---
# SF-006 Implementation skill

## Intent
`skills/implement-sdd-issue/SKILL.md` is the one procedure every coding agent follows in a spoke, whether started
by a cloud issue or by `run-local-factory.sh`. Its output must be reviewable without trusting the agent.

## Scope
In (the six steps from the course, made precise):
1. Read global constitution (hub path or fetched at `Hub-Spec-SHA`) then `.specify/memory/constitution.md`; global wins on conflict.
2. Create or update `.specify/specs/<feature-id>/plan.md`, `tasks.md`, `validation.md`, each linking the hub spec at the SHA.
3. Implement code and tests against the locked `contracts/`. Test-tampering rule: never delete or weaken existing assertions, skip tests, or lower coverage thresholds unless `plan.md` has an "Authorized test changes" section naming them.
4. Run every command in the constitution's `cli-gates` block and every scenario in `validation.md`; paste exact output, with the command and exit code, under `## Agent Execution Evidence`.
5. Escalation guard: track attempts in `tasks.md`; after `max_ci_retries` failed gate runs, stop, open no PR, and post a structured blocker comment (what failed, last output tail, what was tried, the question for a human); add `needs-human`.
6. Commit on `feat/<feature-id>`; in remote mode push and open a PR whose body has both trailers, the spec link and a validation summary; in local mode stop after commit.
- Mode detection: `FACTORY_MODE=local|remote` (set by the runner), defaulting to local.
Out: runner plumbing (SF-007, SF-009).

## Acceptance criteria
1. Given the `000-factory-smoke-test` issue in a FastAPI spoke, a Claude Code run following the skill produces the endpoint, a passing test, the three `.specify` files, and evidence that includes each gate's exit code.
2. Given a spoke where one gate is made to always fail, the run stops after `max_ci_retries` attempts, opens no PR, and the blocker comment matches the documented template.
3. Given an existing test asserting a value, the run does not modify that assertion (checked by SF-010 Gate B on the result).
4. The skill text is under 8 KiB and uses no vendor-specific tool names.

## Decisions
- Local mode writes the blocker to `.specify/specs/<id>/BLOCKED.md` (committed); remote mode comments on the issue
  and adds `needs-human`. Format in `docs/conventions.md`.
- Evidence is produced by `scripts/run-gates.sh`, not typed by the agent; attempts are rows in `tasks.md`.
- `scripts/start-feature.sh` creates the three `.specify` files with both trailers filled in.

## Open questions
None.
