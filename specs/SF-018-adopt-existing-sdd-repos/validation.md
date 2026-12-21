# Validation: SF-018

## CLI gates
- `bats tests/adopt.bats`
- `scripts/check-factory-compliance.sh` on the adopted fixture hub and spoke

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Adopt Spec Kit fixture | existing files intact, spoke compliant after skill | |
| 2 | Lift specs | hub specs with frontmatter + Source line, hub compliant | |
| 3 | Dry run | change list, no writes | |
| 4 | Run twice | no-op | |
| 5 | No specs found | plain spoke + message | |

## Agent Execution Evidence
