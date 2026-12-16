# Validation: SF-003

## CLI gates
- `test $(wc -c < templates/service-spoke/AGENTS.md) -lt 16384`
- Extract `cli-gates` from a filled sample constitution → prints exactly the gate commands
- After SF-004: `check-factory-compliance.sh --tier spoke` on a stamped copy → exit 0

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Spoke inside hub `repos/` | router resolves `../../constitution.md` | |
| 2 | Spoke cloned standalone | router points to hub URL fallback | |

## Agent Execution Evidence
