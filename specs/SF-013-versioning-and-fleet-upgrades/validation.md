# Validation: SF-013

## CLI gates
- `bats tests/upgrade`
- `shellcheck`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | v1.0.0 → v1.0.1-rc1 | only factory-owned paths change | |
| 2 | Run twice | no-op | |
| 3 | Rollback Plan migration | template + backfill | |
| 4 | Tag push | upgrade PR per registry entry | |
| 5 | Downgrade | refused | |

## Agent Execution Evidence
