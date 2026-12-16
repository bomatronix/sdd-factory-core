---
feature_id: SF-016-pilot-spoke-and-smoke-test
status: draft
affected_repos: [sdd-factory-core, "product-{{PILOT}}-home", "{{PILOT_SERVICE}}"]
depends_on: [SF-015-pilot-product-hub]
max_acu_budget: 30
max_agent_minutes: 60
max_ci_retries: 3
milestone: M2
---
# SF-016 Pilot spoke and 5-phase smoke test (course Prompt 3)

## Intent
Onboard one service spoke and prove the whole factory end to end with the harmless `000-factory-smoke-test`
feature (`GET /v1/factory-ping` → `{"status":"ok","service":"<name>"}`), producing a Smoke Test Report.

## Scope
In:
- Part A, onboarding: apply spoke template; install `implement-sdd-issue` skill; write local constitution (inheritance header, stack, libraries, forbidden patterns, `cli-gates` e.g. `ruff check . && mypy --strict src/ && pytest --cov=src --cov-fail-under=85`); wire workflows; linter exit 0; leftover service design notes moved into `.specify/specs/`, duplicated hub specs replaced by links.
- Part B, phases (each run when its milestone is done):
  1. Workspace sync and compliance on hub and spoke (M2).
  2. Hub spec + locked OpenAPI 3.1 contract via `draft-cross-repo-spec`; capture `HUB_SPEC_SHA` (M2; workflow check in M3).
  3. Local run: `run-local-factory.sh 000-factory-smoke-test <service> claude` → branch, `.specify` files, passing gates, evidence (M2).
  4. Cloud: `decompose-to-issues` → `agent-ready` issue → dispatch → PR passing gates A to E → merge → hub status `implemented` (M4).
  5. Upgrade dry run: tag `v1.0.1-rc1` with a harmless template change, `upgrade-factory.sh` + `sync-workspace.sh`, product files untouched, clean up tag and branches (M5).
- Smoke Test Report: Phase, Status, Evidence / Run URL, Friction Found; saved as `docs/smoke-test-report.md` in the hub.
Out: production traffic.

## Acceptance criteria
1. Every phase PASS with linked evidence.
2. Every friction item becomes a follow-up issue in core.
3. Test tag, branches, issue and PR cleaned up after phase 5.

## Open questions
- Pilot service stack and gates? Default proposal: Python 3.12, FastAPI, Pydantic v2, ruff, mypy, pytest.
