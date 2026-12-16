# Validation: SF-007

## CLI gates
- `shellcheck scripts/*.sh templates/product-home/scripts/*.sh`
- `bats tests/scripts`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | init-product demo | linter exit 0 | |
| 2 | sync twice | second run no changes | |
| 3 | dirty spoke | skipped with warning | |
| 4 | run-local with bad agent | exit 2 | |

## Agent Execution Evidence
