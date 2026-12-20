# ADR 001: Adopt three-tier spec-driven development

- Status: accepted
- Factory version: {{FACTORY_VERSION}}

## Decision

{{PRODUCT_NAME}} uses `sdd-factory-core`: a Tier-1 factory repo, this Tier-2 product hub, and Tier-3 service spokes.
Cross-repo specs and contracts live here; service-specific plans and code live in each spoke.

## Consequences

- One source of truth per feature (`specs/<feature-id>/`), traced into every spoke by `Feature-ID` and `Hub-Spec-SHA`.
- Factory-owned files are upgraded centrally; product-owned files are never overwritten.
