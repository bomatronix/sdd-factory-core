---
feature_id: SF-001-factory-conventions
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: []
max_acu_budget: 15
max_agent_minutes: 60
max_ci_retries: 3
milestone: M1
---
# SF-001 Factory contracts and conventions

## Intent
Every other part of the factory (skills, linter, workflows, sync) reads the same small set of conventions.
Define them once, as machine-checkable schemas plus one human-readable reference, so no later spec invents its own.

## Scope
In:
- JSON Schema for hub `spec.md` frontmatter: `feature_id`, `status`, `affected_repos`, `depends_on`, `max_acu_budget`, `max_ci_retries`.
- Status lifecycle and allowed transitions: `draft → verified → ready-for-issues → in-progress → implemented`, any → `needs-human`, `needs-human → in-progress`.
- Feature ID format: `NNN-kebab-slug` (hub features) and the reserved `000-factory-smoke-test`.
- Label set and meaning: `agent-ready`, `blocked-dependency`, `needs-human`, `allow-test-edit`.
- Traceability trailers in issue and PR bodies: `Feature-ID: <id>` and `Hub-Spec-SHA: <40-hex>`, one per line.
- Branch names: `feat/<feature-id>`, `chore/upgrade-sdd-factory-<version>`, `chore/sync-factory-<version>`.
- `repository_dispatch` event names and payload schema: `spoke-pr-opened`, `spoke-pr-merged`, `spoke-escalated`.
- Directory contract per tier (required / optional / product-owned paths), as a YAML manifest the linter reads.
- Versioning policy: semver; what counts as a breaking (major), structural (minor, needs migration) or patch change.
- Decision record for cross-repo auth (GitHub App vs fine-grained PAT) and secret names.
Out: the templates themselves (SF-002, SF-003), the linter (SF-004).

## Interfaces
- `schemas/spec-frontmatter.schema.json`
- `schemas/dispatch-event.schema.json`
- `schemas/tier-layout.yaml` (hub and spoke path manifests, each path tagged `factory-owned` or `product-owned`)
- `docs/conventions.md` (reference; every rule links to its schema)
- `docs/decisions/002-cross-repo-auth.md`

## Acceptance criteria
1. Given a valid frontmatter sample, when validated against the schema with `ajv`, then it passes; each of 6 invalid samples (missing field, bad status, bad id, non-list `depends_on`, negative budget, unknown key) fails with a clear message.
2. Given `tier-layout.yaml`, every path in the SF-002 and SF-003 templates appears in it exactly once with an ownership tag.
3. The status lifecycle is documented as a state table with every allowed transition and who/what performs it.
4. The trailer format has a reference regex, and the same regex is reused verbatim by SF-010 Gate A.
5. ADR 002 records the chosen auth model and the exact secret names used by SF-009, SF-010, SF-012.

## Decisions
- Cross-repo auth: GitHub App (ADR 002, accepted 2026-12-16 by rakesh).
- Budget: runner-neutral `max_agent_minutes` is required; `max_acu_budget` stays as an optional Devin-only field (decided 2026-12-16).
- Feature IDs: `NNN-slug` for products, `PREFIX-NNN-slug` for factory-internal specs.

## Open questions
None.
