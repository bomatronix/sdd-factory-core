# Validation: SF-012

## CLI gates
- `bats tests/status.bats`
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Merge smoke PR | hub status implemented | bats test 3 locally; live check on pilot after release |
| 2 | Exceed retry cap | needs-human both sides | hub side: bats test 4; spoke side: live check on pilot |
| 3 | Dependency merges | blocked issues promoted | bats test 7 (fake gh) |
| 4 | Concurrent events | no lost update | bats test 6 (rejected push re-applied) |

## Agent Execution Evidence

### $ bats tests/status.bats
```
1..9
ok 1 opened moves the spec to in-progress, writes the spoke table and pushes a traceable commit
ok 2 a re-delivered event changes nothing and makes no commit
ok 3 the spec is implemented only once every affected repo has merged, and a late opened never undoes a merge
ok 4 escalated sets needs-human
ok 5 a bad payload or an unknown feature is rejected without a commit
ok 6 a rejected push is retried on the newest main
ok 7 when a feature is implemented, blocked issues of features that are now unblocked become agent-ready
ok 8 ready lists only features whose dependencies are all implemented
ok 9 spoke PR workflow wires Gate E, hub events and the hub sync caller
exit: 0
```

### $ actionlint
```
exit: 0
```

### $ bats tests/ | tail -1
```
ok 96 run-local-factory --dry-run puts the claude prompt right after -p and creates no branch
exit: 0
```

### $ git ls-files -z '*.sh' | xargs -0 shellcheck -x
```
exit: 0
```
