# Validation: SF-003

## CLI gates
- `test $(wc -c < templates/service-spoke/AGENTS.md) -lt 16384`
- Extract `cli-gates` from a filled sample constitution → prints exactly the gate commands
- After SF-004: `check-factory-compliance.sh --tier spoke` on a stamped copy → exit 0

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Spoke inside hub `repos/` | router resolves `../../constitution.md` | |
| 2 | Spoke cloned standalone | router points to hub URL fallback | |

## Agent Execution Evidence

### $ bats tests/  (filtered to SF-003-service-spoke-template)
```
ok 2 freshly stamped spoke is compliant
ok 4 AGENTS.md over 16 KiB fails router-size
ok 17 empty cli-gates block fails cli-gates-block
ok 30 routers are under 16 KiB
ok 32 routers state global-before-local precedence
ok 34 service-spoke uses only the documented placeholders
ok 36 every service-spoke file is declared in tier-layout.yaml
ok 37 spoke template's skill copy matches skills/implement-sdd-issue
ok 38 cli-gates extraction prints only the commands
```
exit: 0 (39 of 39 tests passed, 2026-12-16)

### $ shellcheck -x scripts/*.sh scripts/lib/*.sh templates/*/scripts/*.sh tests/helpers/*.sh
```
exit: 0
```
