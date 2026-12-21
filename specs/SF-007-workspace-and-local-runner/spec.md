---
feature_id: SF-007-workspace-and-local-runner
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-002-product-home-template, SF-003-service-spoke-template, SF-006-implement-sdd-issue-skill]
max_acu_budget: 25
max_agent_minutes: 60
max_ci_retries: 3
milestone: M2
---
# SF-007 Workspace and local runner scripts

## Intent
Three scripts make the factory usable from a laptop with no CI: stamp a hub, sync its spokes, run an agent on a feature.

## Scope
In:
- `scripts/init-product.sh <name> [--org ORG] [--version vX.Y.Z] [--dest DIR]`: copies `templates/product-home/` at the given core tag, copies `skills/` into `.agents/skills/` and mirrors to `.claude/skills/`, replaces placeholders, writes `.factory-version`, runs the linter, `git init`.
- `templates/product-home/scripts/sync-workspace.sh`: reads `workspace.yaml`; clones or fast-forwards each service into `repos/<name>`; copies hub `.agents/skills/` into each spoke (and `.claude/skills/` mirror); compares each spoke's `.factory-version` with the hub's and reports drift (auto-sync on a branch comes in SF-013); never touches a spoke with uncommitted changes.
- `templates/product-home/scripts/run-local-factory.sh <feature-id> <service> [claude|codex|opencode]`: checks the spec exists and is not `draft`; creates `feat/<feature-id>` in `repos/<service>`; starts the agent headless with `FACTORY_MODE=local` and a prompt that names the skill, the spec path and `HUB_SPEC_SHA`; prints the evidence section at the end.
- Agent adapters as small functions: `claude -p`, `codex exec`, `opencode run` (exact flags verified at build time).
Out: cloud dispatch (SF-009), upgrade logic (SF-013).

## Acceptance criteria
1. `init-product.sh demo` produces `product-demo-home/` that passes the linter.
2. `sync-workspace.sh` with two services clones both, places skills in each, and is a no-op on a second run.
3. A spoke with local changes is skipped with a warning, not overwritten.
4. `run-local-factory.sh 000-factory-smoke-test ping-service claude` ends with a commit on `feat/000-factory-smoke-test` (proven in SF-016 phase 3).
5. Unknown agent name → exit 2 with the list of supported agents.
6. All scripts `shellcheck` clean and support `--help`.

## Decisions
- Cursor: open the spoke and run the skill by hand (no headless adapter). Any other CLI works through
  `FACTORY_AGENT_CMD`.
- Adapters checked against current docs (2026-12-20): `claude -p --permission-mode acceptEdits --allowedTools Bash
  --add-dir <hub>`, `codex exec --sandbox workspace-write --cd <spoke>` (`--full-auto` is retired),
  `opencode run --auto`.
- `workspace.yaml` is read with PyYAML (already a linter dependency) instead of `yq`.
- Added `scripts/onboard-service.sh` (Prompt 3 part A) and shared `scripts/lib/stamp.sh`; spokes no longer carry a
  copy of the skill in `templates/`, it is copied from `skills/` at stamp time.
- `max_agent_minutes` is enforced with `timeout`/`gtimeout` when present.

## Open questions
None.
