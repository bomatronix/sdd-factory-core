---
feature_id: SF-003-service-spoke-template
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-001-factory-conventions]
max_acu_budget: 20
max_agent_minutes: 60
max_ci_retries: 3
milestone: M1
---
# SF-003 Service-spoke template

## Intent
`templates/service-spoke/` is copied into each Tier-3 service repo. It wires the spoke to its hub's
constitution and gives agents a fixed place to write plan, tasks and evidence.

## Scope
In:
- `AGENTS.md` router under 16 KiB: read `../../constitution.md` (when checked out under a hub's `repos/`) or the hub URL, then `.specify/memory/constitution.md`; local rules never override global ones.
- `CLAUDE.md`, `.github/copilot-instructions.md` pointers.
- `.factory-version` (missing from the course template; needed for drift detection).
- `.specify/memory/constitution.template.md`: inheritance header, tech stack, approved libraries, forbidden patterns, exact CLI gate commands in a fenced `cli-gates` block the skill and CI can extract.
- `.specify/specs/_template/{plan,tasks,validation}.md`; validation has CLI gates, contract conformance, scenario table, `## Agent Execution Evidence`.
- `.github/ISSUE_TEMPLATE/agent-task.md` requiring Feature-ID, Hub-Spec-SHA, spec link, contracts link.
- Workflow stubs `agent-dispatch.yml` (on `issues: labeled` = `agent-ready`) and `pr-quality-gate.yml` calling core `@v1.0.0`.
- `.agents/skills/implement-sdd-issue/` placeholder plus `.claude/skills/` mirror.
Out: workflow logic (SF-009, SF-010), skill body (SF-006).

## Acceptance criteria
1. `AGENTS.md` under 16 KiB; states precedence Global → Local explicitly.
2. The constitution template's `cli-gates` block can be extracted with one documented `awk`/`sed` command, used by SF-006 and SF-010.
3. The agent-task issue template has the four required fields, and an issue body missing any of them fails the SF-010 Gate A regex.
4. Every template path is listed in `tier-layout.yaml` (spoke section).

## Decisions
- Standalone spokes read the global constitution from `{{ORG}}/product-{{PRODUCT_NAME}}-home` at `Hub-Spec-SHA`, read-only (stated in the spoke router).
- Spoke placeholders: `{{PRODUCT_NAME}}`, `{{ORG}}`, `{{FACTORY_VERSION}}`, `{{SERVICE_NAME}}`.

## Open questions
None.
