# Validation: SF-006

## CLI gates
- `wc -c skills/implement-sdd-issue/SKILL.md` < 8192
- `grep -Ei 'devin|cursor|copilot' skills/implement-sdd-issue/SKILL.md` finds nothing

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Smoke-test issue, Claude Code, local | branch + 3 files + evidence | |
| 2 | Same with Codex CLI | same | |
| 3 | Always-failing gate | stops at retry cap, blocker written, no PR | |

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
