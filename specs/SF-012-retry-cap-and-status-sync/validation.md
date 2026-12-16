# Validation: SF-012

## CLI gates
- `bats tests/sync`
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Merge smoke PR | hub status implemented | |
| 2 | Exceed retry cap | needs-human both sides | |
| 3 | Dependency merges | blocked issues promoted | |
| 4 | Concurrent events | no lost update | |

## Agent Execution Evidence
