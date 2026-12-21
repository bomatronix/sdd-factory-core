# Validation: SF-007

## CLI gates
- `shellcheck scripts/*.sh templates/product-home/scripts/*.sh`
- `bats tests/scripts`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | init-product demo | linter exit 0 | |
| 2 | sync twice | second run no changes | |
| 3 | dirty spoke | skipped with warning | |
| 4 | run-local with bad agent | exit 2 | |

## Agent Execution Evidence

### $ bats tests/workspace.bats
```
ok 47 init-product stamps a compliant hub into an empty git clone
ok 48 init-product refuses a non-empty destination and bad names
ok 49 init-product stamps from a git tag with git archive
ok 50 onboard-service keeps existing code and refuses to overwrite template files
ok 51 sync-workspace clones every service, installs skills, and is a no-op the second time
ok 52 sync-workspace skips a spoke with local changes and reports version drift
ok 53 run-local-factory rejects unknown agents, drafts and unrelated services
ok 54 run-local-factory runs the agent on feat/<id> and reports its commit and evidence
ok 55 run-local-factory fails when the agent leaves no commit
ok 56 every M2 script answers --help with exit 0
```
exit: 0 (56 of 56 tests in the full suite passed, 2026-12-20)

### $ shellcheck -x $(git ls-files '*.sh')
```
```
exit: 0
