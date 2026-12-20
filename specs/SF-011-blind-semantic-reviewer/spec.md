---
feature_id: SF-011-blind-semantic-reviewer
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-010-pr-gates-a-to-c]
max_acu_budget: 20
max_agent_minutes: 60
max_ci_retries: 3
milestone: M4
---
# SF-011 Blind semantic reviewer (Gate D)

## Intent
A second model, with no access to the coding agent's session, reads only the diff and the pinned sources of truth
and reviews whether the PR does what the spec says and nothing it forbids.

## Scope
In:
- Gate D job in `verify-spoke-pr.yml`, running after A to C pass.
- Inputs assembled by script: PR diff, hub `spec.md` and `contracts/` at `Hub-Spec-SHA`, global and local constitutions, spoke `plan.md` and `validation.md`. Nothing from the agent run, issue comments or PR conversation.
- Reviewer prompt in `prompts/blind-review.md` with a fixed JSON output schema: verdict (`approve` / `request_changes`), findings (file, line, severity, rule violated, explanation), spec coverage per acceptance criterion.
- Posts a GitHub PR review (inline comments + summary); `request_changes` with any `blocker` finding fails the gate.
- Model and provider configurable (`REVIEWER_MODEL`, default a current Claude model via the Anthropic API); token cap and diff-size limit with a clear "too large for review" outcome.
Out: auto-fixing findings.

## Acceptance criteria
1. On the clean smoke-test PR, verdict `approve`, coverage marks every acceptance criterion met.
2. On a PR that adds an undocumented endpoint, at least one `blocker` finding citing the contract.
3. On a PR that logs a PII field, a finding citing the global constitution's redaction rule.
4. The assembled input never contains issue comments or agent transcript (checked by a unit test on the assembler).
5. Output that fails the JSON schema is retried once, then the gate fails with "reviewer output invalid".

## Open questions
- Which model and API key for the reviewer? Proposed: Anthropic API, current Sonnet-class model for cost, Opus-class for large diffs.
