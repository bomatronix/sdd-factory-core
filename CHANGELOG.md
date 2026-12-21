# Changelog

All notable changes to `sdd-factory-core`. Versions are git tags; hubs and spokes pin them in `.factory-version`
and in their workflow `uses:` refs. Upgrade notes per version are in [migrations/MIGRATION_GUIDE.md](migrations/MIGRATION_GUIDE.md).

## v1.0.0

First stable release: the full loop from hub spec to merged spoke PR, with hub status kept in sync.

- README: how a feature flows, quickstart, cloud setup, supported runners.
- `CHANGELOG.md` and the v1.0.0 baseline in `migrations/MIGRATION_GUIDE.md`.
- Core CI checks that every `.sh` is executable and pins its actions by commit SHA.

## v0.5.1

- Gate D: the review schema is passed to `claude --json-schema` without the draft 2020-12 `$schema` key, which
  Claude Code 2.1.353 rejected (every review came back "reviewer output invalid").
- Gate D: an invalid reviewer reply now shows diagnostics in the PR review; an empty diff is skipped.

## v0.5.0 (SF-011)

- Gate D blind semantic reviewer in `verify-spoke-pr.yml`: a fresh `claude -p` with no tools reviews only the diff,
  the pinned spec and contracts, both constitutions and the spoke plan and validation; any blocker fails the gate.
- Spoke caller passes `vars.REVIEWER_MODEL`.

## v0.4.0 (SF-012)

- Gate E retry cap: past `max_ci_retries` failed runs, the PR gets `needs-human` and the hub is told.
- Spokes send `spoke-pr-opened`, `spoke-pr-merged` and `spoke-escalated`; the hub's `sync-spoke-status.yml` updates
  the spec status and its "Spoke status" table and promotes unblocked `blocked-dependency` issues.
- The hub caller has no concurrency group (it would drop events); `sync-status.sh` retries pushes instead.

## v0.3.1

- `dispatch-agent.yml`: `pull-requests: read` for the open-PR check; failures are posted on the issue.

## v0.3.0 (SF-008 to SF-010)

- Reusable workflows `verify-contracts.yml`, `dispatch-agent.yml` and `verify-spoke-pr.yml` (Gates A to C and the
  CLI gates re-run), the factory GitHub App handover, and the spoke ```` ```contract-export ```` block.

## v0.2.0 (SF-005 to SF-007)

- Skills `draft-cross-repo-spec`, `decompose-to-issues`, `implement-sdd-issue`; `sync-workspace.sh` and
  `run-local-factory.sh` for the local loop.

## v0.1.0 (SF-001 to SF-004, untagged)

- Conventions, schemas, hub and spoke templates, `init-product.sh`, `onboard-service.sh` and the compliance linter.
