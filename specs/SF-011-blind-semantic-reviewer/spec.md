---
feature_id: SF-011-blind-semantic-reviewer
status: in-progress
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
- _Resolved 2026-12-21 (Rakesh):_ the reviewer runs on Claude through the spoke's existing
  `CLAUDE_CODE_OAUTH_TOKEN` (subscription), model `claude-sonnet-5-5`; no new secret. `ANTHROPIC_API_KEY` also works.
  Override per spoke with repository variable `REVIEWER_MODEL`.

## Decisions
- Blind by construction: `scripts/lib/review.py assemble` builds the only input from a fixed list (prompt, global
  and local constitutions, hub spec and contracts at Hub-Spec-SHA, spoke plan.md and validation.md, merge-base
  diff). The reviewer is `claude -p` with `--tools ""` from an empty folder, so it cannot read anything else.
- Output schema `schemas/blind-review.schema.json`; `--json-schema` asks Claude for it, and `parse` also accepts a
  fenced or bare JSON reply. Invalid output is retried once, then the gate fails "reviewer output invalid".
- Any `blocker` finding fails Gate D (an `approve` verdict with a blocker is treated as incoherent, not a pass).
- The review is posted as a COMMENT review with inline comments; pass/fail comes from the Gate D check, not a
  "changes requested" review state, so an old review never blocks a fixed PR. If GitHub refuses an inline comment
  (line outside the diff), the summary is posted alone.
- Size limit: input over 300 000 bytes (`REVIEWER_MAX_BYTES`) is not sent; Gate D passes with a warning and a review
  saying a human must review. No token cap beyond that in v1.
- Gate D needs Gates A to C to pass first; Gate E counts a failed Gate D like any other gate.
- An empty diff (merge base to head) is not sent to the reviewer; Gate D passes with "nothing to review". Found live:
  the reviewer correctly refused to approve criteria it could not see.
- The schema is passed to `claude --json-schema` without `$schema`/`$id`: Claude Code 2.1.353 rejects the draft
  2020-12 meta-schema ("no schema with key or ref"). Found live on ping-service PR #3 (v0.5.0); fixed in v0.5.1.
