# Plan: SF-004

## Steps
1. Write bats fixtures first (good hub, good spoke, 8+ bad variants).
2. Implement checks as small functions, one per rule, each reading `tier-layout.yaml`.
3. Add `--json` output.
4. Wire into this repo's own CI (lint + bats).

## Files touched
`scripts/check-factory-compliance.sh`, `tests/compliance/*.bats`, `tests/fixtures/{hub,spoke}-*`

## Risks
macOS ships bash 3.2; require bash 4+ and say so in the error.
