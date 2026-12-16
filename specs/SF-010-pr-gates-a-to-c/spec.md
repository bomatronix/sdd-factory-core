---
feature_id: SF-010-pr-gates-a-to-c
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-001-factory-conventions, SF-008-verify-contracts-workflow]
max_acu_budget: 25
max_agent_minutes: 60
max_ci_retries: 3
milestone: M3
---
# SF-010 Deterministic PR gates A to C

## Intent
`verify-spoke-pr.yml` checks agent PRs without trusting the agent: traceability, no test tampering, and conformance to the contract snapshot the work was specified against.

## Scope
In:
- Reusable `verify-spoke-pr.yml` (`workflow_call`) + spoke caller `pr-quality-gate.yml` on `pull_request`.
- Gate A, traceability: PR body has `Feature-ID` and `Hub-Spec-SHA` (SF-001 regex); `.specify/specs/<feature-id>/` exists with plan, tasks, validation; validation has a non-empty Agent Execution Evidence section; branch is `feat/<feature-id>`.
- Gate B, test-tampering guard: fail if, versus base, any existing test file is deleted, or has fewer assertions, or gains skip markers, or a coverage threshold drops; bypass only with label `allow-test-edit` and a matching "Authorized test changes" section in plan.md. Rules per stack, starting with Python (`assert`, `pytest.mark.skip`, `--cov-fail-under`) and TypeScript (`expect(`, `.skip`, `it.only`).
- Gate C, pinned contract conformance: fetch hub `specs/<feature-id>/contracts/` at `Hub-Spec-SHA` with `HUB_READ_TOKEN`; compare against the spoke's served or generated contract (OpenAPI diff via `oasdiff`, protobuf via `buf breaking`); fail on any breaking difference.
- Re-run the constitution `cli-gates` in CI and compare exit codes with the evidence section.
Out: Gate D (SF-011), Gate E (SF-012).

## Acceptance criteria
1. Smoke-test PR from SF-016 passes all three gates.
2. PR missing `Hub-Spec-SHA` fails Gate A with a message naming the field.
3. PR deleting one `assert` from an existing test fails Gate B; adding `allow-test-edit` plus the plan section passes.
4. PR whose endpoint returns a field not in the pinned contract fails Gate C.
5. Each gate is its own job so failures are visible per gate in the PR checks list.

## Open questions
- How does Gate C get the spoke's actual contract? Options: generated OpenAPI from the framework (FastAPI `/openapi.json` export) or a committed `contracts/` copy in the spoke. Proposed: generated, per-stack command in the local constitution.
