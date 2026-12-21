# Migration guide

How to move a hub and its spokes from one `sdd-factory-core` version to the next. Automated upgrades
(`upgrade-factory.sh`, `broadcast-upgrade.yml`, `migrate-factory-structure`) arrive with SF-013 in v1.1.0; until
then, upgrade by hand as below.

Every upgrade, in each hub and spoke:

1. Set `.factory-version` to the new tag.
2. Update the tag in every `uses: <org>/sdd-factory-core/...@vX.Y.Z` line and in `AGENTS.md`, or re-stamp the
   factory-owned callers from `templates/` at the new tag.
3. Run `scripts/check-factory-compliance.sh .` from the new tag and fix what it reports.
4. Do the version-specific steps below, oldest first.

Product-owned files (`constitution.md`, `README.md`, `ROADMAP.md`, `specs/<id>/`, `docs/`, `workspace.yaml`, the
spoke constitution) are never replaced by an upgrade.

## v1.0.0 (baseline)

The baseline every later migration starts from. From v0.5.x: no file changes beyond the version pin.
Coming from older pre-releases:

| From | Also do |
| --- | --- |
| v0.4.x | Nothing more. Gate D needs `CLAUDE_CODE_OAUTH_TOKEN` or `ANTHROPIC_API_KEY` in each spoke; optional variable `REVIEWER_MODEL`. Re-stamp `pr-quality-gate.yml` to pass `reviewer_model`. |
| v0.3.x | Add the factory App secrets to the hub. Re-stamp the hub `sync-spoke-status.yml` (passes `factory_repo`, no concurrency group) and the spoke `pr-quality-gate.yml` (`actions: read`, `closed` trigger). |
| v0.2.x | Do the one-time cloud setup in the README: factory GitHub App and secrets, the agent secret, `FACTORY_SETUP_COMMAND`, and a ```` ```contract-export ```` block in each spoke constitution. |
