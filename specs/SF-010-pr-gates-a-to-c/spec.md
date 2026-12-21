---
feature_id: SF-010-pr-gates-a-to-c
status: in-progress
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

## Decisions
- Gate C compares OpenAPI structurally with `scripts/lib/conformance.py` instead of `oasdiff`: every contract
  path, method, status, parameter and body schema must exist with the same type, properties, required list and
  enum/const values ($refs resolved, title/description ignored). `oasdiff` treats an added response field as
  non-breaking, which would miss acceptance criterion 4. Extra service paths are allowed.
- The service's OpenAPI comes from a new ```contract-export block in the local constitution (a command that prints
  it from code, e.g. FastAPI `app.openapi()`); added to the spoke template. Gate C fails if the block is missing.
- A non-2xx contract response without a body that the service does not document (FastAPI never lists 405) is a
  warning, not a failure; the service's own tests must cover it.
- JSON Schema and .proto contracts are listed but not checked by Gate C yet (no pilot needs them).
- Gate B rules (Python, TypeScript/JavaScript) are regex counts in `scripts/lib/tamper.py`: deleted test files,
  fewer assertions, more skip/only markers, and a lowered or removed coverage threshold in any changed file. The
  bypass needs the `allow-test-edit` label and a non-"None" "Authorized test changes" section in plan.md.
  Moving assertions into helpers can still fool it; Gate D (SF-011) covers semantic weakening.
- The CLI gates re-run fails when a gate is red in CI, or its evidence is missing or not `exit: 0`.
- Gates run the factory scripts at the base branch's `.factory-version`, so a PR cannot choose its own gate code.
- Each gate is a job; jobs skip on `closed` (Gate E handles that in M4). Dependencies come from the
  `FACTORY_SETUP_COMMAND` repository variable.

## Open questions
None.
