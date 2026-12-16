# Validation: SF-011

## CLI gates
- Unit tests for the input assembler
- Schema validation of a recorded reviewer response

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Clean PR | approve | |
| 2 | Undocumented endpoint | blocker finding | |
| 3 | PII in logs | constitution finding | |

## Agent Execution Evidence
