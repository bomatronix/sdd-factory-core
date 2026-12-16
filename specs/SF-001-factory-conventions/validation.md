# Validation: SF-001

## CLI gates
- `npx ajv-cli validate -s schemas/spec-frontmatter.schema.json -d "tests/fixtures/frontmatter/valid/*.json"`
- `npx ajv-cli validate ... -d "tests/fixtures/frontmatter/invalid/*.json"` exits non-zero for every file
- `yq '.' schemas/tier-layout.yaml` parses

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | Valid frontmatter | passes | |
| 2 | `status: done` | fails, enum error | |
| 3 | Missing `depends_on` | fails, required error | |
| 4 | Trailer regex on sample PR body | matches both trailers | |

## Agent Execution Evidence

### $ bats tests/  (filtered to SF-001-factory-conventions)
```
ok 12 invalid spec frontmatter fails spec-frontmatter
ok 23 valid frontmatter fixtures pass
ok 24 every invalid frontmatter fixture fails on its own
ok 25 the factory's own specs validate against the schema
ok 27 dispatch event schema accepts a sample and rejects a bad event type
ok 28 trailer regexes match a sample PR body
ok 29 patterns.env FEATURE_ID_RE matches the JSON Schema pattern
```
exit: 0 (39 of 39 tests passed, 2026-12-16)

### $ shellcheck -x scripts/*.sh scripts/lib/*.sh templates/*/scripts/*.sh tests/helpers/*.sh
```
exit: 0
```
