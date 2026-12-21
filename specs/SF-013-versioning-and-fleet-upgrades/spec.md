---
feature_id: SF-013-versioning-and-fleet-upgrades
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-004-compliance-linter, SF-007-workspace-and-local-runner]
max_acu_budget: 30
max_agent_minutes: 60
max_ci_retries: 3
milestone: M5
---
# SF-013 Versioning and fleet upgrades

## Intent
Improve the factory once and roll it to every product safely, using the three-point pin (git tag, `.factory-version`,
`@vX.Y.Z` workflow refs) and never touching product-owned files.

## Scope
In:
- `scripts/upgrade-factory.sh <target-version> [hub-path]`: reads current `.factory-version`; runs `migrations/vA-to-vB.sh` scripts in order up to target; replaces factory-owned paths only (per `tier-layout.yaml`): `.agents/skills/`, `.claude/skills/`, `scripts/`, `specs/_template/`; bumps `@vX.Y.Z` in `.github/workflows/*.yml`; writes `.factory-version`; runs the linter. Dry-run flag prints the change list.
- `migrations/MIGRATION_GUIDE.md`: per version, "Deterministic changes" (bash) vs "Semantic content changes" (AI).
- `migrations/_template-migration.sh` with helpers: `move_dir`, `inject_file_into_specs`, `bump_factory_version`, all idempotent.
- `skills/migrate-factory-structure/SKILL.md`: read old version and guide, adapt product-owned files (split constitution sections, backfill spec sections) without deleting business content, finish only when the linter exits 0.
- Spoke cascade in `sync-workspace.sh`: if a spoke's `.factory-version` is behind the hub, create `chore/sync-factory-<version>` in the spoke, sync templates and skills, run spoke migrations, run the linter.
- `registry.yaml` in core (Rakesh, 2026-12-21: registry, not topic discovery). One entry per **product group**: a
  hub and, through the hub's own `workspace.yaml`, its spokes. Fields per entry: `name`, `hub` (owner/repo),
  `group` (free label such as `pilot`, `payments`, `team-a`), `ring` (`canary` or `stable`) and optional `hold_at`
  (a version the product must not go past). Validated by `schemas/registry.schema.json` in core CI.
- `broadcast-upgrade.yml` opens `chore/upgrade-sdd-factory-<version>` PRs on the selected hubs only, applying
  `agent-ready` (or calling the runner) when the guide marks semantic changes. Selection:
  - on a `v*` tag push: only `ring: canary` entries (the pilot first);
  - by hand (`workflow_dispatch`): inputs `version` plus one of `group`, `products` (comma list) or `ring`, with a
    `dry_run` input that lists the hubs it would touch and opens nothing.
  Entries with `hold_at` below the target are skipped and listed in the run summary. Spokes are never targeted
  directly: each hub's upgrade PR, once merged, cascades to that hub's own spokes through `sync-workspace.sh`, so a
  rollout never crosses into another group's spokes.
Out: automatic merging of upgrade PRs.

## Acceptance criteria
1. Upgrading the pilot hub from v1.0.0 to a test v1.0.1-rc1 changes only factory-owned paths; `git diff --stat` shows no change in `constitution.md`, `README.md`, `ROADMAP.md`, `specs/0*`, `docs/`.
2. Running the upgrade twice is a no-op.
3. A migration that adds a required `## Rollback Plan` heading to the spoke plan template is applied to the template and backfilled by the skill in existing spoke plans.
4. Pushing tag `v1.0.1-rc1` opens an upgrade PR only on `canary` entries; a manual run with `group: pilot` opens PRs
   only on that group's hubs, and `dry_run` opens none.
6. A registry with two groups (fixture) proves a rollout to one group changes no hub or spoke of the other, and an
   entry with `hold_at` below the target is skipped and reported.
5. Downgrades are refused with a clear message.

## Open questions
- None. Decided 2026-12-21: registry in core, grouped, canary ring first.
