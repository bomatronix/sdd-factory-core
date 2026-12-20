# Validation: SF-005

## CLI gates
- Linter exit 0 on the generated spec folder
- `npx @redocly/cli lint specs/*/contracts/*.openapi.yaml`

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Draft spec from one-line intent | 4 files, linter passes | |
| 2 | Decompose with unmet dependency (dry run) | 2 `blocked-dependency` issue commands | |
| 3 | Decompose twice | second run creates nothing | |
| 4 | Dirty hub tree | refuses | |

## Agent Execution Evidence

### $ bats tests/skills.bats
```
ok 30 new-spec creates a draft spec folder that passes the linter
ok 31 decompose refuses a draft spec, a dirty tree and unpushed commits
ok 32 decompose with an unmet dependency opens blocked-dependency issues with both trailers and SHA links
ok 33 decompose labels agent-ready when dependencies are implemented, and never duplicates
ok 34 decompose --dry-run prints the plan and changes nothing
ok 35 start-feature and run-gates record exact evidence, exit codes and attempts
ok 36 skills are vendor-neutral, have frontmatter, and implement-sdd-issue stays under 8 KiB
```
exit: 0 (56 of 56 tests in the full suite passed, 2026-12-20)

### $ shellcheck -x $(git ls-files '*.sh')
```
```
exit: 0
