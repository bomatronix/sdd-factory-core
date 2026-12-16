# Validation: SF-004

## CLI gates
- `shellcheck scripts/*.sh`
- `bats tests/compliance`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Good hub fixture | exit 0 | |
| 2 | Good spoke fixture | exit 0 | |
| 3 | AGENTS.md 17 KiB | exit 1, `router-size` FAIL | |
| 4 | Version drift in workflow ref | exit 1, `workflow-pin` FAIL | |
| 5 | Invalid spec frontmatter | exit 1, `spec-frontmatter` FAIL | |

## Agent Execution Evidence
