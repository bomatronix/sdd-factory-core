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

### $ bats tests/  (filtered to SF-002-product-home-template)
```
ok 1 freshly stamped hub is compliant
ok 3 hub with a valid feature spec is compliant
ok 4 AGENTS.md over 16 KiB fails router-size
ok 6 fat CLAUDE.md fails pointer-thin
ok 7 pointer that does not mention AGENTS.md fails pointer-thin
ok 16 non-executable hub script fails scripts-exec
ok 18 leftover placeholder fails placeholders
ok 22 runs in under 10 seconds on a hub with 50 specs
ok 26 hub template's spec template validates
ok 30 routers are under 16 KiB
ok 31 pointer files are under 512 bytes and point at AGENTS.md
ok 32 routers state global-before-local precedence
ok 33 product-home uses only the documented placeholders
ok 34 service-spoke uses only the documented placeholders
ok 35 every product-home file is declared in tier-layout.yaml
```
exit: 0 (39 of 39 tests passed, 2026-12-16)

### $ shellcheck -x scripts/*.sh scripts/lib/*.sh templates/*/scripts/*.sh tests/helpers/*.sh
```
exit: 0
```
