---
feature_id: SF-009-agent-dispatch-workflow
status: in-progress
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

## Decisions
- Runners: `claude-code` (anthropics/claude-code-action v1.0.298, `CLAUDE_CODE_OAUTH_TOKEN` or `ANTHROPIC_API_KEY`)
  and `codex` (openai/codex-action v1.16, `OPENAI_API_KEY`, `:workspace` profile). `devin` is rejected as
  unsupported until a Devin account exists. Adapters checked against the actions' current action.yml, 2026-12-20.
- Handover instead of agent-driven GitHub writes: the agent runs the skill in a new `FACTORY_MODE=ci` (commit or
  BLOCKED.md, never push). `scripts/agent-handover.sh` then pushes and opens the PR, or posts the blocker and adds
  `needs-human`. The agent gets no write token, and the PR is opened with a factory App token so the spoke's PR
  gates trigger (PRs opened with `GITHUB_TOKEN` trigger no workflows). Uncommitted agent changes (Codex cannot
  write `.git` in its sandbox) are committed by the workflow with the trailers.
- Handover never opens a PR that Gate A would reject or whose last gate attempt in `tasks.md` failed.
- The hub snapshot at `Hub-Spec-SHA` is checked out read-only at `.factory-hub/` with a contents:read App token.
  The hub repo comes from the issue's `Spec:` link, or the `FACTORY_HUB_REPO` variable.
- Dedupe: per-issue `concurrency` group (queued, not cancelled), then skip when `agent-ready` is gone, the issue
  has `needs-human`, or an open PR from `feat/<feature-id>` exists. No marker-comment timing heuristic needed.
- Budget: `max_agent_minutes` from the hub spec is the step `timeout-minutes` (job cap 90). `max_acu_budget`
  applies only to Devin, which is not supported yet.
- Dependencies: the spoke's `FACTORY_SETUP_COMMAND` variable runs before the agent (Codex has no network).
- The factory scripts run from a checkout of the core at the spoke's `.factory-version`.

## Open questions
None.
