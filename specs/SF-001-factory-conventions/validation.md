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
