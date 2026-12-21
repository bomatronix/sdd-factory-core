# Validation: SF-018

## CLI gates
- `bats tests/adopt.bats`
- `scripts/check-factory-compliance.sh` on the adopted fixture hub and every fixture spoke

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Inventory of 3 fixture repos | every spec-like source listed with repo, path, commit | |
| 2 | Cross-repo feature | one proposed feature, both repos in affected_repos, contract from the API file | |
| 3 | Conflicting sources | conflict reported in the proposal | |
| 4 | Apply | existing files intact, Source lines, linter green everywhere | |
| 5 | Planted drift | every item in the answer key reported | |
| 6 | Feature IDs | one hub ID per feature, mapping covers every original ID | |
| 7 | Status | all adopted specs draft | |
| 8 | Run twice | no-op | |

## Agent Execution Evidence
