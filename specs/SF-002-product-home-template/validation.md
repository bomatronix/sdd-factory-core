# Validation: SF-002

## CLI gates
- `test $(wc -c < templates/product-home/AGENTS.md) -lt 16384`
- `grep -rhoE '\{\{[A-Z_]+\}\}' templates/product-home | sort -u` returns only the 3 documented placeholders
- After SF-004 lands: stamp to a temp dir and run `check-factory-compliance.sh --tier hub` → exit 0

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Stamp template with sed replacement | no placeholders remain | |
| 2 | Claude Code opened in stamped hub | reads AGENTS.md via CLAUDE.md, lists skills | |

## Agent Execution Evidence
