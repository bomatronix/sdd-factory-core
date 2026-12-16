# AGENTS.md: {{SERVICE_NAME}} (service spoke)

This repository is a **Tier-3 service spoke** of {{PRODUCT_NAME}}, built on `sdd-factory-core@{{FACTORY_VERSION}}`.
Its product hub is `{{ORG}}/product-{{PRODUCT_NAME}}-home`. Every AI agent working here follows this file.

## 1. Order of authority

Read in this order. When two sources disagree, the earlier one wins. Local rules may add to global rules,
never relax them.

1. **Global constitution** of the product hub:
   - inside a hub workspace (this repo at `repos/{{SERVICE_NAME}}/`): `../../constitution.md`
   - standalone (CI, cloud agent): `constitution.md` of `{{ORG}}/product-{{PRODUCT_NAME}}-home`
     at the `Hub-Spec-SHA` named in the issue, read-only
2. **Local constitution**: `.specify/memory/constitution.md` (stack, libraries, forbidden patterns, CLI gates)
3. The hub spec and locked contracts: `specs/<feature-id>/spec.md` and `contracts/` at `Hub-Spec-SHA`
4. This repo's `.specify/specs/<feature-id>/plan.md`, `tasks.md`, `validation.md`

Never edit either constitution unless a human asked for that change in this session.

## 2. Where things live

| Path | Contents | Owner |
| --- | --- | --- |
| `.specify/memory/constitution.md` | Local rules and the `cli-gates` block | service team |
| `.specify/specs/<feature-id>/` | Service plan, tasks, validation with evidence | agent and service team |
| `.specify/specs/_template/` | Starting point for the above | factory |
| `.agents/skills/` | Factory skills (mirrored to `.claude/skills/`) | factory |
| `src/`, `tests/` (or stack equivalent) | Code and tests | service team |

## 3. How work arrives

- A GitHub issue labelled `agent-ready`, carrying `Feature-ID` and `Hub-Spec-SHA`, or
- a local run of the hub's `scripts/run-local-factory.sh <feature-id> {{SERVICE_NAME}} <agent>`.

Either way, follow the `implement-sdd-issue` skill step by step.

## 4. Hard rules

- Implement exactly the locked contracts. Do not add, rename or remove fields or endpoints.
- Do not weaken, skip or delete existing tests or assertions unless `plan.md` has an
  "Authorized test changes" section naming them.
- Run every command in the `cli-gates` block. Paste exact output and exit codes under
  `## Agent Execution Evidence` in `validation.md`.
- After `max_ci_retries` failed attempts, stop, open no PR, and post a blocker for a human.
- Branch `feat/<feature-id>`. PR body includes `Feature-ID: <id>` and `Hub-Spec-SHA: <sha>` lines.
- Keep this file under 16 KiB.
