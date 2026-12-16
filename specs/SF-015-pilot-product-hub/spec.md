---
feature_id: SF-015-pilot-product-hub
status: draft
affected_repos: [sdd-factory-core, "product-{{PILOT}}-home"]
depends_on: [SF-007-workspace-and-local-runner]
max_acu_budget: 20
max_agent_minutes: 60
max_ci_retries: 3
milestone: M2
---
# SF-015 Pilot product hub (course Prompt 2)

## Intent
Prove Tier 2 on a real repo: bootstrap one product hub with the factory and keep it as the reference hub.

## Scope
In:
- Run `init-product.sh <pilot>`; fill `workspace.yaml` with the pilot service(s).
- Write `constitution.md` for the pilot: service boundaries, API/event standards, auth, PII log redaction, contract-first gates.
- Write `docs/architecture.md` with topology and ownership map.
- If the pilot already has specs elsewhere (screenshot-only step): move cross-repo specs and contracts into `specs/<feature-id>/`, system-wide rules into `constitution.md`, diagrams into `docs/architecture.md`; list service-specific details in a migration summary table for SF-016; delete nothing in the source repo.
- M2: thin version (no workflows active). M4: workflows wired to `@v1.0.0`, linter exit 0, pushed.
Out: spoke onboarding (SF-016).

## Acceptance criteria
1. Linter exit 0 on the hub.
2. `sync-workspace.sh` clones the pilot service(s) into `repos/`.
3. In M4, `verify-contracts.yml` runs green on push to `main`.
4. If migration applied: summary table lists every moved file and every service-specific item left for spokes.

## Open questions
- Pilot is a real product or a throwaway demo (`demo` + FastAPI `ping-service`)? Recommended: demo first.
