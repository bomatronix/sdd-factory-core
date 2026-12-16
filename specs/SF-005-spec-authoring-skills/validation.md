# Validation: SF-005

## CLI gates
- Linter exit 0 on the generated spec folder
- `npx @redocly/cli lint specs/*/contracts/*.openapi.yaml`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Draft spec from one-line intent | 4 files, linter passes | |
| 2 | Decompose with unmet dependency (dry run) | 2 `blocked-dependency` issue commands | |
| 3 | Decompose twice | second run creates nothing | |
| 4 | Dirty hub tree | refuses | |

## Agent Execution Evidence
