# AGENTS.md: {{PRODUCT_NAME}} product hub

This repository is the **Tier-2 product hub** for {{PRODUCT_NAME}}, built on `sdd-factory-core@{{FACTORY_VERSION}}`.
It holds the product's global rules, cross-repo feature specs and locked interface contracts.
Service code lives in separate spoke repositories, checked out under `repos/` by `scripts/sync-workspace.sh`.

Every AI agent working here (Claude Code, Codex, OpenCode, Cursor, Copilot, Devin) follows this file.

## 1. Order of authority

Read in this order. When two sources disagree, the earlier one wins.

1. `constitution.md` (global, product-wide rules)
2. A spoke's `.specify/memory/constitution.md` (local rules, only when working inside `repos/<service>/`)
3. `specs/<feature-id>/spec.md` and `specs/<feature-id>/contracts/`
4. `specs/<feature-id>/plan.md`, then `validation.md`
5. `ROADMAP.md` is context only. It never authorizes work.

Never edit `constitution.md` unless a human asked for that change in this session.

## 2. Where things live

| Path | Contents | Owner |
| --- | --- | --- |
| `constitution.md` | Service boundaries, contract standards, security, PII, NFRs, workflow gates | product |
| `docs/architecture.md`, `docs/decisions/` | Topology, ownership map, ADRs | product |
| `specs/<feature-id>/` | `spec.md`, `plan.md`, `validation.md`, `contracts/` | product |
| `specs/_template/` | Starting point for new specs | factory |
| `workspace.yaml` | Service repositories in this product | product |
| `.agents/skills/` | Factory skills (mirrored to `.claude/skills/`) | factory |
| `scripts/` | `sync-workspace.sh`, `run-local-factory.sh` | factory |
| `repos/` | Git-ignored local checkouts of service spokes | n/a |

Files marked **factory** are replaced on upgrade. Change them in `sdd-factory-core`, not here.

## 3. Skills

| Skill | Use it to |
| --- | --- |
| `draft-cross-repo-spec` | Turn an idea into `specs/<feature-id>/` with spec, plan, validation and contracts |
| `decompose-to-issues` | Turn an approved spec into one GitHub issue per affected spoke |
| `implement-sdd-issue` | Implement one spoke issue (runs inside `repos/<service>/`) |
| `migrate-factory-structure` | Adapt product-owned files after a factory upgrade |

## 4. Spec lifecycle

`draft` → `verified` → `ready-for-issues` → `in-progress` → `implemented`, or `needs-human` from any state.

- Contracts under `specs/<feature-id>/contracts/` are **locked** from `ready-for-issues` onward.
  To change one, a human moves the spec back to `draft`.
- Every spoke issue and PR carries `Feature-ID: <id>` and `Hub-Spec-SHA: <40-hex sha>` lines.

## 5. Hard rules

- Do not invent requirements, metrics or contract fields. Ask the human, or record an open question in the spec.
- Do not weaken, skip or delete existing tests or assertions unless `plan.md` authorizes it.
- Evidence means exact pasted command output with its exit code, never a summary.
- If blocked, or gates still fail after `max_ci_retries`, stop and escalate. Do not open a broken PR.
- Keep this file under 16 KiB. Detailed rules belong in `constitution.md`.
