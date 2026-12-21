# Validation: SF-011

## CLI gates
- `bats tests/review.bats`
- `actionlint`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Clean PR | approve | bats 2 (fake reviewer); live check on the pilot after release |
| 2 | Undocumented endpoint | blocker finding | bats 3 (gate fails, inline comment cites the contract); live check after release |
| 3 | PII in logs | constitution finding | prompt rule only; live check after release |

## Agent Execution Evidence

### $ bats tests/review.bats
```
1..9
ok 1 the assembled input has every source of truth and nothing from the agent run or the conversation
ok 2 a clean PR passes and the review shows criteria coverage
ok 3 a blocker finding fails the gate and becomes an inline comment citing the contract
ok 4 invalid output is retried once
ok 5 invalid output twice fails with reviewer output invalid
ok 6 an input over the size limit is not sent and asks for a human review
ok 7 parse accepts a fenced JSON block inside the result text
ok 8 post-review falls back to the summary alone when GitHub refuses the inline comments
ok 9 verify-spoke-pr runs Gate D after A to C and Gate E counts it
exit: 0
```

### $ actionlint
```
exit: 0
```

### $ bats tests/ | tail -1
```
ok 105 run-local-factory --dry-run puts the claude prompt right after -p and creates no branch
exit: 0
```

### $ git ls-files -z '*.sh' | xargs -0 shellcheck -x
```
exit: 0
```
