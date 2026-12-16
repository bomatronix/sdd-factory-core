# Validation: SF-015

## CLI gates
- `check-factory-compliance.sh .` → exit 0

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Fresh init | linter exit 0 | |
| 2 | sync-workspace | services in repos/ | |
| 3 | Push to main (M4) | verify-contracts green | |

## Agent Execution Evidence
