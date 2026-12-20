# Validation: SF-004

## CLI gates
- `shellcheck scripts/*.sh`
- `bats tests/compliance`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Good hub fixture | exit 0 | |
| 2 | Good spoke fixture | exit 0 | |
| 3 | AGENTS.md 17 KiB | exit 1, `router-size` FAIL | |
| 4 | Version drift in workflow ref | exit 1, `workflow-pin` FAIL | |
| 5 | Invalid spec frontmatter | exit 1, `spec-frontmatter` FAIL | |

## Agent Execution Evidence

### $ bats tests/  (filtered to SF-004-compliance-linter)
```
ok 1 freshly stamped hub is compliant
ok 2 freshly stamped spoke is compliant
ok 3 hub with a valid feature spec is compliant
ok 4 AGENTS.md over 16 KiB fails router-size
ok 5 missing CLAUDE.md fails layout
ok 6 fat CLAUDE.md fails pointer-thin
ok 7 pointer that does not mention AGENTS.md fails pointer-thin
ok 8 missing .factory-version fails layout
ok 9 malformed .factory-version fails factory-version
ok 10 workflow ref drifting from .factory-version fails workflow-pin
ok 11 --factory-version mismatch fails factory-version
ok 12 invalid spec frontmatter fails spec-frontmatter
ok 13 missing global constitution heading fails constitution-headings
ok 14 missing local constitution heading fails constitution-headings
ok 15 missing required directory fails layout
ok 16 non-executable hub script fails scripts-exec
ok 17 empty cli-gates block fails cli-gates-block
ok 18 leftover placeholder fails placeholders
ok 19 --json reports failures as JSON
ok 20 undetectable tier exits 2
ok 21 unknown option exits 2
ok 22 runs in under 10 seconds on a hub with 50 specs
ok 24 every invalid frontmatter fixture fails on its own
ok 29 patterns.env FEATURE_ID_RE matches the JSON Schema pattern
```
exit: 0 (39 of 39 tests passed, 2026-12-16)

### $ shellcheck -x scripts/*.sh scripts/lib/*.sh templates/*/scripts/*.sh tests/helpers/*.sh
```
exit: 0
```
