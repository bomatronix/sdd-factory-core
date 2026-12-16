# sdd-factory-core

Versioned, agent-agnostic, 3-tier Spec-Driven Development (SDD) software factory.

- **Tier 1 – `sdd-factory-core` (this repo):** vendor-neutral skills, templates, reusable GitHub workflows, platform scripts, migrations.
- **Tier 2 – `product-<name>-home`:** one hub per product; cross-repo specs, locked contracts, global constitution.
- **Tier 3 – service spokes:** one repo per service; local constitution, `.specify/specs/<feature-id>/` plan/tasks/validation, code.

## Status

Pre-v1.0.0. This repo currently holds the **implementation specs** for the factory itself (`specs/SF-*`),
written in the same `spec.md` format the factory enforces. Build order and milestones:

| Milestone | Specs | Exit gate |
| --- | --- | --- |
| M1 Foundations | SF-001, SF-002, SF-003, SF-004 | Linter passes good fixtures and fails bad ones |
| M2 Local loop | SF-005, SF-006, SF-007, SF-015 (thin), SF-016 phases 1–3 | Spec → branch with evidence, run locally end to end |
| M3 Cloud dispatch | SF-008, SF-009, SF-010 | An `agent-ready` issue yields a PR that passes gates A–C |
| M4 Governance + v1.0.0 | SF-011, SF-012, SF-014, SF-015, SF-016 phase 4 | `v1.0.0` tagged; merged spoke PR updates hub spec status |
| M5 Fleet upgrades | SF-013, SF-016 phase 5 | RC upgrade dry run leaves product-owned files untouched |

A spec is **ready** when its acceptance criteria are testable, every `depends_on` entry is `implemented`,
and its Open questions section is empty.
