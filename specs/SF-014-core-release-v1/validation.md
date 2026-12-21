# Validation: SF-014

## CLI gates
- Core CI green
- `git ls-files -s '*.sh' | awk '$1 != "100755"'` prints nothing

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | README quickstart, clean machine | hub passes linter | Pass in 3 s on a fresh clone (`--from-worktree`, before the tag); re-run against `v1.0.0` after tagging |
| 2 | Smoke phases 1–4 on rc tag | all pass | Phases 1–4 passed on v0.3.x–v0.5.x (hub docs/smoke-test-report.md); re-run phase 4 on `v1.0.0` with the next real feature |

## Agent Execution Evidence

### $ bats tests/ | tail -1
```
ok 108 run-local-factory --dry-run puts the claude prompt right after -p and creates no branch
exit: 0
```

### $ git ls-files -s '*.sh' | awk '$1 != "100755"'
```
exit: 0
```

### $ actionlint
```
exit: 0
```

### Quickstart on a fresh clone (init-product, onboard-service, check-factory-compliance)
```
2. List service repos in workspace.yaml, then run ./scripts/sync-workspace.sh.
  3. Commit and push.

...
---
OK: compliant
exit: 0
elapsed: 3s
```
