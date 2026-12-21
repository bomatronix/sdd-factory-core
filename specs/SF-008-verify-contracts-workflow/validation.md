# Validation: SF-008

## CLI gates
- `actionlint .github/workflows/*.yml`
- Local: `scripts/check-contract-lock.sh` bats tests

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Valid contract | green | pass locally against the pilot hub (real redocly); CI run pending pilot wiring |
| 2 | Invalid OpenAPI | red + annotation | pass (bats, stubbed redocly) |
| 3 | Locked contract edited | red | pass (bats, incl. `::error file=` annotation) |

## Agent Execution Evidence

### $ bats tests/contracts.bats
```
1..11
ok 1 hub with no contracts passes and says there is nothing to lint
ok 2 valid OpenAPI contract passes and skips the template folder
ok 3 redocly errors fail the run
ok 4 JSON Schema files are meta-validated
ok 5 an unrecognised contract file fails
ok 6 editing a locked contract without moving the spec to draft fails
ok 7 editing a locked contract passes when the same change moves the spec back to draft
ok 8 draft and verified contracts can change freely
ok 9 inside GitHub Actions failures are file annotations
ok 10 unknown base ref is a usage error
ok 11 hub template calls the reusable workflow at the pinned version and passes factory_repo
```
exit: 0 (68 of 68 tests in the full suite passed, 2026-12-20)

### $ scripts/verify-contracts.sh . --base HEAD~3   (in product-demo-home, real redocly)
```
No configurations were provided -- using built in recommended configuration by default.
validating specs/000-factory-smoke-test/contracts/factory-ping.openapi.yaml...
specs/000-factory-smoke-test/contracts/factory-ping.openapi.yaml: validated in 43ms
Woohoo! Your API description is valid. 🎉
PASS openapi 1 file(s)
PASS lock specs/000-factory-smoke-test/contracts/factory-ping.openapi.yaml
verify-contracts: OK
```
exit: 0

### $ actionlint .github/workflows/*.yml
```
```
exit: 0
