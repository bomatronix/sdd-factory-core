---
feature_id: SF-005-spec-authoring-skills
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-001-factory-conventions]
max_acu_budget: 20
max_agent_minutes: 60
max_ci_retries: 3
milestone: M2
---
# SF-005 Spec authoring skills

## Intent
Two vendor-neutral skills turn an idea into a locked hub spec, then into dependency-aware spoke issues.

## Scope
In:
- `skills/draft-cross-repo-spec/SKILL.md`: reads `README.md`, `ROADMAP.md`, `docs/architecture.md`, `constitution.md`; writes `specs/<feature-id>/spec.md` (SF-001 frontmatter, status `draft`), `plan.md` (cross-service rollout order), `validation.md` (cross-service smoke scenarios), `contracts/` (OpenAPI 3.1 / Protobuf / JSON Schema). Asks the human for missing intent instead of inventing it. Ends by running the compliance linter.
- `skills/decompose-to-issues/SKILL.md`: refuses unless status is `verified` or `ready-for-issues`; captures `HUB_SPEC_SHA=$(git rev-parse HEAD)` after confirming a clean, pushed tree; for each `affected_repos` entry creates one issue with `gh issue create` using the agent-task template; labels `agent-ready` when all `depends_on` are `implemented`, else `blocked-dependency`; sets spec status to `in-progress`; is idempotent (searches for an open issue with the same Feature-ID first).
- Both use only POSIX shell, git, `gh`, Markdown; each has YAML frontmatter `name` + `description` so Claude Code, Codex and OpenCode all load it.
Out: implementation in spokes (SF-006).

## Acceptance criteria
1. On a sample hub, `draft-cross-repo-spec` for "add GET /v1/factory-ping" produces 3 files + one OpenAPI file that pass the linter and `redocly lint`.
2. `decompose-to-issues` on a spec with 2 affected repos and an unmet dependency creates 2 issues labelled `blocked-dependency`, each body containing both trailers, the spec URL at the SHA, and the contracts URL at the SHA.
3. Running `decompose-to-issues` twice creates no duplicates.
4. It refuses on a dirty or unpushed hub tree with a clear message.

## Decisions
- The mechanical part lives in scripts next to each skill (`new-spec.sh`, `decompose.sh`) so results are
  deterministic and testable; the SKILL.md tells the agent when to run them and what to check.
- No hub-side epic issue yet (open question parked): the spec's `status` plus the spoke issues are enough until
  SF-012 status sync exists. Revisit with SF-012.
- `decompose.sh` fast-forwards to upstream and refuses dirty or unpushed trees, so `Hub-Spec-SHA` is always fetchable.
- `redocly lint` runs from the skill when `npx` is available; CI contract linting is SF-008.

## Open questions
None.
