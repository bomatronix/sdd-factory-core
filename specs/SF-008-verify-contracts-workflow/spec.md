---
feature_id: SF-008-verify-contracts-workflow
status: draft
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

## Open questions
- Redocly or Spectral for OpenAPI? (Redocly default; Spectral if custom rules are wanted.)
