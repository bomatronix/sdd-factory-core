---
feature_id: SF-002-product-home-template
status: in-progress
affected_repos: [sdd-factory-core]
depends_on: [SF-001-factory-conventions]
max_acu_budget: 20
max_agent_minutes: 60
max_ci_retries: 3
milestone: M1
---
# SF-002 Product-home template

## Intent
`templates/product-home/` is what `init-product.sh` stamps out as a new Tier-2 hub. It must be complete enough
that a fresh hub passes the compliance linter with no hand edits beyond filling placeholders.

## Scope
In:
- `.factory-version` (`v1.0.0`), `.gitignore` (`repos/`, `.env`, OS temp files).
- `AGENTS.md` router, under 16 KiB, enforcing Global → Local constitution precedence and pointing at skills.
- Thin pointers: `CLAUDE.md` (`@AGENTS.md` import plus "Read and follow AGENTS.md strictly."), `.github/copilot-instructions.md`.
- `README.md` (mission + setup), `ROADMAP.md` (marked non-binding).
- `constitution.template.md`: service boundaries, API/event standards, auth, PII log redaction, NFR invariants, contract-first gates.
- `docs/architecture.md`, `docs/decisions/001-sdd-architecture.md`.
- `specs/_template/{spec,plan,validation}.md` with the SF-001 frontmatter.
- `.github/ISSUE_TEMPLATE/feature-epic.md`.
- Workflow stubs `verify-contracts.yml` and `sync-spoke-status.yml` referencing `<ORG>/sdd-factory-core/...@v1.0.0` (bodies in SF-008, SF-012).
- Script placeholders for `scripts/sync-workspace.sh` and `scripts/run-local-factory.sh` (bodies in SF-007).
- `workspace.yaml`: list of service repos (name, git URL, default branch) read by `sync-workspace.sh`.
- Skill delivery for every runner: `.agents/skills/` is canonical; `.claude/skills/` is a generated mirror for Claude Code.
Out: script and workflow logic.

## Interfaces
Placeholders use `{{PRODUCT_NAME}}`, `{{ORG}}`, `{{FACTORY_VERSION}}` and are replaced by `init-product.sh`.

## Acceptance criteria
1. `AGENTS.md` is under 16 KiB and names, in order: global constitution, local constitution (in spokes), skills index, spec lifecycle.
2. `CLAUDE.md` and `copilot-instructions.md` each contain only the pointer (plus `@AGENTS.md` import in CLAUDE.md), under 512 bytes.
3. Every path in the template appears in SF-001 `tier-layout.yaml` with the correct ownership tag.
4. `specs/_template/spec.md` frontmatter validates against the SF-001 schema once placeholders are filled.
5. No file contains a placeholder other than the three documented ones.

## Decisions
- `.claude/skills/` is a copy of `.agents/skills/`, not a symlink (works on Windows and in CI).
- `constitution.template.md` ships in the template; stamping copies it to product-owned `constitution.md`.

## Open questions
None.
