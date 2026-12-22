---
feature_id: SF-020-local-parallel-runs
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-006-implement-sdd-issue-skill, SF-007-workspace-and-local-runner, SF-010-pr-gates-a-to-c]
max_agent_minutes: 90
max_ci_retries: 3
milestone: parked (design only, not scheduled)
---
# SF-020 Parallel local runs in worktrees

> **Design only.** Rakesh, 2026-12-22: "we don't need to implement yet, this needs to be thought through." Nothing
> here is scheduled. The goal of this draft is to list the gotchas and settle the open questions first.

## Intent
On a developer's machine, run several **independent features in the same spoke at once**, each with its own agent
in its own git worktree, with the same safety the cloud gives: isolated checkouts, gates on every run, no
collisions, and a clean merge story. Today `run-local-factory.sh` switches `repos/<service>` in place, so a spoke can
run only one feature at a time. The cloud already runs in parallel (one fresh VM per issue), so this is about local runs.

## Proposed flow
`./scripts/run-local-parallel.sh <service> <feature-id>... [--max N] [--agent claude|codex|opencode]`

1. **Preflight (no agent yet).** For every feature: the spec is committed and not a draft; its `depends_on` are
   `implemented` or on this list *and* ordered (features that depend on another in the batch are refused, not run
   together); no open PR or remote `feat/<id>` branch exists (or a cloud run would duplicate it); and no two features
   lock the same contract file or endpoint. Any failure stops that feature, and the rest go on.
2. **Worktrees.** `git worktree add repos/.worktrees/<service>/<feature-id> -b feat/<feature-id> origin/main`, one per
   feature. Git already refuses to check out one branch in two worktrees, and that refusal is part of the safety.
3. **Plan in parallel, then check overlap.** Each agent writes only `.specify/specs/<id>/plan.md` and `tasks.md`
   first (this step is cheap). The runner compares the "Files touched" lists. Features that overlap are queued one
   after another instead of side by side, and the runner says which files caused it.
4. **Implement in parallel** with up to `--max` agents at once (default 2), each confined to its own worktree, with
   its own time cap (`max_agent_minutes`).
5. **Gates per worktree.** The spoke's `cli-gates` plus local versions of Gates A, B and C (the same scripts the cloud
   uses), run inside each worktree against `origin/main`. Gate D is optional locally (it needs auth).
6. **Integration check.** In a throwaway worktree, merge every branch that passed onto `origin/main`, in order, and
   run the gates once more. This catches features that are independent but break each other (shared router file,
   lockfile, generated OpenAPI export). A branch that fails here is marked "needs rebase after <other feature>".
7. **Handover.** Nothing is pushed by default (same as today's local runner). A status table lists each feature with
   its branch, gates, integration result and next step. `--push` opens PRs one at a time, in the integration order.
8. **Cleanup.** `--cleanup` removes worktrees whose branch is merged; crashed runs keep theirs for inspection and
   resume.

## Start small, then evolve (Rakesh, 2026-12-22)
Build it in slices and let real runs show which gotchas matter. Each slice ends with a short "gotchas seen" note in
`validation.md` that decides what the next slice takes from the table below.

- **v1, smallest useful.** `--worktree` on the existing `run-local-factory.sh` plus a thin
  `run-local-parallel.sh` that starts up to 2 of them. It covers preflight steps for duplicates, `depends_on` and
  open PRs (step 1), worktrees (2), parallel implementation (4), gates per worktree (5), no push (7) and manual
  cleanup (8). Isolation is limited to `FACTORY_RUN_ID`, its own `TMPDIR` and `FACTORY_PORT_BASE` (gotchas 2, 5, 7,
  11, 14). Everything else is only logged. Pilot: two tiny independent endpoints in ping-service.
- **v2, after v1's gotchas are known.** Adds the plan-overlap check (3) and the integration check (6), plus whichever
  table rows v1 showed are real (likely 4, 6, 9, 12).
- **v3.** Opens PRs one at a time with `--push`, refreshes branches after each merge, resumes runs and cleans up
  merged worktrees on its own.

## Gotchas and how each is handled
| # | Gotcha | Handling |
| --- | --- | --- |
| 1 | "Independent" features aren't independent (same file, same contract, depends_on) | Preflight (contracts, depends_on) + plan-overlap check before coding + integration check after |
| 2 | Two worktrees on one branch | Git refuses it; runner also refuses a feature listed twice |
| 3 | Shared `.git` between worktrees: gc, fetch, packed-refs contention | One `git fetch` before starting; `gc.auto=0` for the run; branch and ref writes only from the runner, not in parallel |
| 4 | Dependencies per worktree (venv, node_modules) and disk use | `FACTORY_SETUP_COMMAND` runs in each worktree; shared download caches; runner prints disk used and warns over a limit |
| 5 | Tests that bind fixed ports, share a database, temp paths or a docker-compose project | Each run gets `FACTORY_RUN_ID`, `FACTORY_PORT_BASE`, its own `TMPDIR` and `COMPOSE_PROJECT_NAME`. The spoke constitution declares `parallel_safe_gates: true/false`; if false, gates run one at a time under a lock while coding stays parallel |
| 6 | Generated files that every feature changes (OpenAPI export, lockfiles, CHANGELOG) | Listed in the spoke constitution as `regenerate_on_merge`; the integration check regenerates them instead of merging them |
| 7 | Hub changes mid-run | Each run reads the hub at its own `Hub-Spec-SHA` (snapshot via `git show`/archive), never the hub working copy |
| 8 | Agent strays outside its worktree | Agent starts with its worktree as the working directory and permission rules limited to it; the runner checks after each run that sibling worktrees and the main checkout are unchanged |
| 9 | Untracked local files (`.env`, local config) missing in new worktrees | Spoke constitution lists `worktree_copy_files`; only those are copied, never secrets folders |
| 10 | Model rate limits and cost with N agents | `--max` default 2; runner backs off on rate-limit errors; per-run time cap |
| 11 | Same feature running locally and in the cloud | Preflight checks for an open PR, remote branch or running dispatch; local runs never add the `agent-ready` label |
| 12 | Merge order: first merge makes the others stale | Integration order from step 6; after each merge the runner can refresh the remaining branches (merge `origin/main`, re-run gates) |
| 13 | Too many PRs to review at once | `--push` opens them one at a time; the status table is the review queue |
| 14 | Crashes, Ctrl-C, half-finished worktrees | Trap stops every agent; each worktree keeps `BLOCKED.md` or a `RUN-STATE` file; re-running the same command resumes |
| 15 | Mac specifics (open-file limits, Spotlight indexing `repos/.worktrees`) | Runner checks `ulimit -n`; docs suggest excluding the folder from Spotlight |

## Acceptance criteria (for when it is scheduled)
1. Two independent fixture features in one spoke run at the same time and both pass gates; the main checkout and each
   other's worktrees are unchanged.
2. Two features whose plans touch the same file are run one after another, and the runner names the file.
3. A feature that depends on another in the batch is refused with a clear message.
4. Two features that each pass alone but break when merged together are caught by the integration check.
5. Port and temp-dir isolation: two runs whose tests start a server on the "same" port both pass.
6. Ctrl-C stops all agents; re-running resumes; `--cleanup` removes only merged worktrees.

## Defaults for v1 (revisit after the pilot)
- One spoke per batch.
- `--max` defaults to 2, and a spoke may lower it in its constitution.
- Integration check: none in v1; it arrives in v2, as a warning first.
- Gate D locally: optional (runs only when a token is present).
- Plan overlap: none in v1; it arrives in v2 as a warning that lets the human decide.
