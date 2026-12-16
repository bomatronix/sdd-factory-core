# Validation: SF-014

## CLI gates
- Core CI green
- `git ls-files -s '*.sh' | awk '$1 != "100755"'` prints nothing

## Scenarios
| # | Scenario | Expected | Result |
| --- | --- | --- | --- |
| 1 | README quickstart, clean machine | hub passes linter | |
| 2 | Smoke phases 1–4 on rc tag | all pass | |

## Agent Execution Evidence
