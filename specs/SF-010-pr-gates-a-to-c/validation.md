# Validation: SF-010

## CLI gates
- `bats tests/gates`
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Clean smoke-test PR | A, B, C green | local: C passes and CLI re-run passes on the pilot branch (below); CI run pending pilot wiring |
| 2 | Missing SHA | A red | pass (tests/dispatch.bats 2) |
| 3 | Removed assert | B red | pass (tests/gates.bats 2) |
| 4 | Removed assert + label + plan section | B green | pass (tests/gates.bats 4) |
| 5 | Extra response field | C red | pass (tests/gates.bats 6) |

## Agent Execution Evidence

### $ bats tests/gates.bats
```
1..10
ok 1 Gate B passes new tests and stronger tests
ok 2 Gate B fails on a dropped assertion, a skip marker, a deleted test and a lowered threshold
ok 3 Gate B catches TypeScript .only and fewer expect calls
ok 4 Gate B bypass needs both the label and a real plan.md entry
ok 5 Gate C passes a conforming service and warns on an undocumented 405
ok 6 Gate C fails when the service returns a field that is not in the contract
ok 7 Gate C fails on a missing path and on a missing export command
ok 8 CLI gates re-run passes when CI and evidence agree
ok 9 CLI gates re-run fails on a red gate, stale evidence or missing evidence
ok 10 spoke PR gate caller passes the setup command; each gate is its own job
```
exit: 0 (87 of 87 tests in the full suite passed, 2026-12-20)

### $ scripts/gates/contract-conformance.sh 000-factory-smoke-test <hub> .   (ping-service feat branch, contract-export added locally)
```
WARN GET /v1/factory-ping 405: not documented by the service; check it by test (specs/000-factory-smoke-test/contracts/factory-ping.openapi.yaml)
PASS Gate C: service conforms to 1 contract(s)
```
exit: 0

### $ scripts/gates/rerun-cli-gates.sh 000-factory-smoke-test .   (ping-service feat branch; PASS/FAIL lines)
```
PASS ruff check . (CI exit 0, evidence exit 0)
PASS mypy --strict src (CI exit 0, evidence exit 0)
PASS python3 -m pytest -q --cov=ping_service --cov-fail-under=85 (CI exit 0, evidence exit 0)
PASS all 3 cli-gates pass in CI and match the evidence
```
exit: 0

### $ actionlint .github/workflows/*.yml
```
```
exit: 0
