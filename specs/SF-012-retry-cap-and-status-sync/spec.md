---
feature_id: SF-012-retry-cap-and-status-sync
status: in-progress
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
- _Resolved 2026-12-21:_ frontmatter only, plus the generated "Spoke status" table in each spec. No `STATUS.md`
  (a second copy of status would drift; the hub can grep frontmatter).

## Decisions
- Kept as written (Rakesh, 2026-12-21): the agent fix loop from the benchmark stays parked, not folded in here.
- Events and hub reads use the factory GitHub App token (`FACTORY_APP_ID` / `FACTORY_APP_PRIVATE_KEY`, chosen in
  M3), not a separate `CROSS_REPO_DISPATCH_TOKEN`.
- Gate E runs after Gates A to C and the CLI re-run, so the current run counts: failures = earlier failed runs of
  this workflow on the branch + 1 if this run is red. It escalates only when that exceeds `max_ci_retries`
  (acceptance 2: the run that is `max_ci_retries + 1` gets `needs-human`). A green run always passes Gate E.
  Already labelled `needs-human`: fail without a second comment or event.
- Events are sent only for PRs carrying both trailers and a hub (Spec: link or `FACTORY_HUB_REPO`):
  `spoke-pr-opened` on opened/reopened, `spoke-pr-merged` on closed+merged, `spoke-escalated` from Gate E.
- Status rules (`scripts/lib/sync_status.py`): opened moves verified / ready-for-issues / in-progress to
  in-progress; implemented once every `affected_repos` entry has a merged row; escalated sets needs-human. A late
  "opened" never undoes "merged", and a re-delivered event changes nothing (no commit).
- Concurrency (acceptance 4): no workflow concurrency group, because GitHub keeps only one pending run per group and
  drops the others. `scripts/sync-status.sh` re-applies the event on the newest main when its push is rejected
  (4 attempts).
- Promotion matches open `blocked-dependency` issues by their `Feature-ID:` line across the spokes in
  `workspace.yaml`, and swaps the label to `agent-ready` (which triggers SF-009 dispatch).
