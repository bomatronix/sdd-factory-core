# Validation: SF-008

## CLI gates
- `actionlint .github/workflows/*.yml`
- Local: `scripts/check-contract-lock.sh` bats tests

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Valid contract | green | |
| 2 | Invalid OpenAPI | red + annotation | |
| 3 | Locked contract edited | red | |

## Agent Execution Evidence
