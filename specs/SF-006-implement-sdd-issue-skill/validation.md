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
