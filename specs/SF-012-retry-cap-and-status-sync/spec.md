---
feature_id: SF-012-retry-cap-and-status-sync
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-005-spec-authoring-skills, SF-010-pr-gates-a-to-c]
max_acu_budget: 25
max_agent_minutes: 60
max_ci_retries: 3
milestone: M4
---
# SF-012 Retry cap and bidirectional status sync (Gate E)

## Intent
Stop agents from looping on red CI, and keep the hub's view of every feature current without anyone updating it by hand.

## Scope
In:
- Gate E in `verify-spoke-pr.yml`: count failed runs of this workflow for the PR head branch (`gh api .../actions/runs?branch=`), compare with `max_ci_retries` from the pinned hub spec; above it, add `needs-human`, comment, and dispatch `spoke-escalated`.
- Event emission from spokes via `repository_dispatch` to the hub with `CROSS_REPO_DISPATCH_TOKEN`: `spoke-pr-opened` (PR opened), `spoke-pr-merged` (PR merged), `spoke-escalated`. Payload per SF-001 schema (feature_id, repo, pr_url, hub_spec_sha).
- Hub `sync-spoke-status.yml` (template + reusable): on events, update `specs/<feature-id>/spec.md` with a per-repo status table; set feature `status: implemented` when every affected repo has merged; `needs-human` on escalation; commit with a bot identity.
- Dependency promotion: when a feature becomes `implemented`, find open spoke issues labelled `blocked-dependency` whose features now have all dependencies implemented, swap to `agent-ready` (which triggers SF-009).
- Concurrency: one sync job at a time per hub, to avoid commit races.
Out: notifications outside GitHub.

## Acceptance criteria
1. Merging the smoke-test PR sets the hub spec's `000-factory-smoke-test` status to `implemented` within 5 minutes.
2. A PR failing CI `max_ci_retries + 1` times gets `needs-human` and the hub spec shows `needs-human`.
3. With feature B depending on A, merging A's last spoke PR relabels B's issues `agent-ready`.
4. Two events arriving together produce two commits, no lost update.

## Open questions
- Should status live in frontmatter only, or also in a generated `STATUS.md` index at the hub root?
