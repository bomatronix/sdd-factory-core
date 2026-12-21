# Validation: SF-009

## CLI gates
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Label valid issue | one run, URL comment | pending pilot (needs App + Claude secrets) |
| 2 | Relabel during run | no second run | pending pilot; concurrency group + open-PR check in workflow |
| 3 | Missing trailer | comment, no run | Gate A script pass (bats 2); workflow path pending pilot |
| 4 | Bad runner name | fast failure | pending pilot; first guard step |

## Agent Execution Evidence

### $ bats tests/dispatch.bats
```
1..9
ok 1 Gate A accepts a traceable issue body and prints the outputs
ok 2 Gate A names the missing or malformed trailer, also with CRLF bodies
ok 3 Gate A on a PR checks the branch name and the .specify files
ok 4 handover opens a PR with trailers, spec link, Closes and the gate table
ok 5 handover reuses an open PR instead of opening a second one
ok 6 handover posts BLOCKED.md and labels needs-human, without a PR
ok 7 handover refuses a PR when the last gate attempt failed
ok 8 handover flags a run that left no commit
ok 9 spoke template passes setup command and factory repo; dispatch guards runner and dedupes
```
exit: 0 (77 of 77 tests in the full suite passed, 2026-12-20)

### $ actionlint .github/workflows/*.yml
```
```
exit: 0
