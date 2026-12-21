---
feature_id: SF-008-verify-contracts-workflow
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-004-compliance-linter]
max_acu_budget: 15
max_agent_minutes: 60
max_ci_retries: 3
milestone: M3
---
# SF-008 Contract verification workflow

## Intent
Hubs call one reusable workflow on every push and PR so a broken contract or non-compliant structure never lands.

## Scope
In:
- `.github/workflows/verify-contracts.yml` (`on: workflow_call`, input `factory_version`).
- Jobs: OpenAPI lint (`@redocly/cli lint`), Protobuf lint + breaking check (`buf lint`, `buf breaking` against the base branch), JSON Schema meta-validation, compliance linter.
- Only files under `specs/*/contracts/` are linted; skips cleanly when none exist.
- Contract immutability: once a spec is `ready-for-issues` or later, any change to its `contracts/` fails unless the PR also bumps the spec back to `draft` (re-locking).
- Hub template's `verify-contracts.yml` caller wired with `@{{FACTORY_VERSION}}`.
- Docs: org setting needed for private reusable workflows ("Accessible from repositories in the organization").
Out: spoke PR gates (SF-010).

## Acceptance criteria
1. Pilot hub with a valid `factory-ping.openapi.yaml` → workflow green.
2. Introduce an invalid OpenAPI file → workflow red with an annotation on the file.
3. Edit a contract of a `ready-for-issues` spec without status change → red with "contract locked" message.
4. Called from a separate repo via `uses: <ORG>/sdd-factory-core/.github/workflows/verify-contracts.yml@<tag>` and resolves.

## Decisions
- Redocly (`@redocly/cli@2.97.0`, recommended rules), no Spectral. In Actions it writes file annotations itself.
- All checks live in `scripts/verify-contracts.sh` (testable locally, `--base REF` for the lock and `buf breaking`);
  the workflow only installs tools and picks the base (PR base SHA, or `github.event.before` on push).
- Two jobs, "Factory compliance" and "Contracts lint and lock", instead of one per file type; the script prints a
  PASS/FAIL line per file so the failing check is still obvious.
- `buf breaking` runs only for `.proto` files that already existed at the base. Locked specs cannot change contracts
  at all, so it mainly protects `verified` specs.
- A file in `contracts/` that is not OpenAPI, JSON Schema (`$schema` key) or `.proto` fails: contracts must be
  machine-checkable.
- Factory scripts run from a checkout of the core repo at `factory_version`; new optional input `factory_repo`
  (default `<caller owner>/sdd-factory-core`). sdd-factory-core is public, so no cross-repo token is needed here.
  A private core repo needs "Accessible from repositories owned by the user/org" under Settings → Actions.
- Actions are pinned to commit SHAs (checkout v7.0.1, setup-python v7.1.0, setup-node v7.2.0).

## Open questions
None.
