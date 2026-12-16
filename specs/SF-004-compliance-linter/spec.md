---
feature_id: SF-004-compliance-linter
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-002-product-home-template, SF-003-service-spoke-template]
max_acu_budget: 20
max_agent_minutes: 60
max_ci_retries: 3
milestone: M1
---
# SF-004 Compliance linter

## Intent
`scripts/check-factory-compliance.sh` is the single structural truth check for hubs and spokes. Templates,
upgrades, migrations and CI all lean on it, so it is built early and tested against fixtures.

## Scope
In:
- Auto-detect tier (hub if `constitution.md` + `specs/` at root; spoke if `.specify/`), or `--tier hub|spoke`.
- Checks: required paths from `tier-layout.yaml`; `AGENTS.md` < 16 KiB; pointer files are thin; `.factory-version` present and semver; workflow `uses:` refs match `.factory-version`; every `specs/*/spec.md` frontmatter validates (SF-001 schema); required constitution headings present.
- Output: one line per check, `PASS`/`FAIL` + reason; `--json` for CI annotations.
- Exit codes: 0 compliant, 1 violations, 2 usage or environment error.
- bats-core test suite with good and bad fixture repos for both tiers.
Out: fixing anything (that is the migration skill, SF-013).

## Interfaces
`check-factory-compliance.sh [path] [--tier hub|spoke] [--json] [--factory-version vX.Y.Z]`
Dependencies: bash 4+, git, `yq`, `ajv-cli` (via `npx`) or `check-jsonschema`.

## Acceptance criteria
1. Freshly stamped SF-002 and SF-003 templates → exit 0.
2. Each of at least 8 bad fixtures (oversized AGENTS.md, missing pointer, fat pointer, missing `.factory-version`, `@v1.0.0` ref with `.factory-version` v1.1.0, invalid frontmatter, missing constitution heading, missing required dir) → exit 1 with the named check failing.
3. Runs in under 10 seconds on a hub with 50 specs.
4. `shellcheck` clean.

## Decisions
- Validator: Python `jsonschema` + `PyYAML` via `scripts/lib/factory_lint.py` (no Node needed in spokes).
- Extra checks beyond the spec: `scripts-exec`, `cli-gates-block`, `placeholders`.

## Open questions
None.
