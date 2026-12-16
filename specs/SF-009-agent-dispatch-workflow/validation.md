# Validation: SF-009

## CLI gates
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Label valid issue | one run, URL comment | |
| 2 | Relabel during run | no second run | |
| 3 | Missing trailer | comment, no run | |
| 4 | Bad runner name | fast failure | |

## Agent Execution Evidence
