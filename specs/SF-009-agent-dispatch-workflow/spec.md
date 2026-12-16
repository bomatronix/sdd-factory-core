---
feature_id: SF-009-agent-dispatch-workflow
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-006-implement-sdd-issue-skill]
max_acu_budget: 25
max_agent_minutes: 60
max_ci_retries: 3
milestone: M3
---
# SF-009 Agent dispatch workflow

## Intent
Labelling a spoke issue `agent-ready` starts exactly one cloud agent run, with a hard budget, and links the run back on the issue.

## Scope
In:
- `.github/workflows/dispatch-agent.yml` (`workflow_call`; inputs `runner`, `issue_number`; secrets per runner).
- Spoke caller `agent-dispatch.yml`: `on: issues: types: [labeled]`, `if: label == agent-ready`, `runner: ${{ vars.AGENT_RUNNER || 'claude-code' }}`, `secrets: inherit`.
- Idempotency guard: skip if an open PR references the issue, if a `feat/<feature-id>` branch has activity in the last N minutes, or if a hidden marker comment records an active session; `concurrency` group per issue.
- Gate: issue body must pass the SF-010 Gate A trailer regex before any spend.
- Runner adapters (verify current APIs at build time):
  - `claude-code`: `anthropics/claude-code-action` with the issue as prompt and the skill path; `ANTHROPIC_API_KEY`.
  - `codex`: OpenAI Codex GitHub action or `codex exec`; `OPENAI_API_KEY`.
  - `devin`: Devin sessions API (v3 organizations endpoint is current; course text says v1) with the budget from `max_acu_budget`; `DEVIN_API_KEY`.
- Posts the run or session URL as an issue comment; on adapter error comments the error and adds `needs-human`.
Out: PR checks (SF-010).

## Acceptance criteria
1. Labelling a valid smoke-test issue starts one run and posts its URL within 2 minutes.
2. Removing and re-adding the label while a run is active starts no second run.
3. An issue missing `Hub-Spec-SHA` gets a comment explaining the missing field and no run.
4. `runner` input outside the supported set fails fast with a clear error.
5. Budget field is passed to runners that support one; for runners without one, a `timeout-minutes` cap applies.

## Open questions
- Which runners for v1.0.0? Proposed: claude-code first, codex second, devin when an account exists.
