# Validation: SF-010

## CLI gates
- `bats tests/gates`
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Clean smoke-test PR | A, B, C green | |
| 2 | Missing SHA | A red | |
| 3 | Removed assert | B red | |
| 4 | Removed assert + label + plan section | B green | |
| 5 | Extra response field | C red | |

## Agent Execution Evidence
