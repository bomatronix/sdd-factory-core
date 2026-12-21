---
feature_id: SF-018-adopt-existing-sdd-repos
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-003-service-spoke-template, SF-004-compliance-linter, SF-005-spec-authoring-skills, SF-007-workspace-and-local-runner]
max_agent_minutes: 90
max_ci_retries: 3
milestone: M5
---
# SF-018 Adopt existing repos and their specs into a product

## Intent
Bring an existing product, made of several service repos that already have specs in many shapes and places, into
the factory without losing anything. The repos are looked at **together**, because one repo alone does not show the
whole product: a feature often spans services, and its spec may be split across repos, folders and formats. The
result is a hub whose specs describe the product as it is, every service onboarded as a spoke, and no code changed.
Asked for by Rakesh (2026-12-16: "migration from different pattern to this pattern like pure sdd to factory";
2026-12-21: "multiple repos that may need to be looked at at once ... spec might be in different shapes and all
over the place"). Added to M5 on 2026-12-21. Separate from SF-013, which moves factory repos between factory
versions.

## Scope
In:
- **1. Inventory (script, deterministic).** `scripts/adopt-inventory.sh --hub HUB_DIR` reads the service repos from
  the hub's `workspace.yaml` (cloned under `repos/` by `sync-workspace.sh`) and lists every spec-like source in all
  of them: Spec Kit folders, `specs/` or `docs/` Markdown, ADRs, design docs, README sections, API definitions
  (OpenAPI, protobuf, JSON Schema, GraphQL) and test names that read as acceptance criteria. Output:
  `adoption/inventory.yaml` in the hub (repo, path, commit, kind, title, size) plus a readable summary. Shape is a
  hint, not a requirement: anything Markdown under a spec-ish path is listed with kind `unknown` rather than skipped.
- **2. Synthesis (skill, AI).** `skills/adopt-sdd-repos/SKILL.md` reads the inventory across all repos at once and
  writes `adoption/proposal.md` in the hub: the product's features, each with the sources it came from (any repo,
  any format), the services it touches (`affected_repos`), the API definitions that become its contracts, and the
  conflicts it found (two sources disagreeing, a contract used by one service but owned by another, duplicate
  specs) and the **drift** between specs and code: endpoints, fields or behaviour a spec describes that the code
  or API definition does not have, and the reverse. It also proposes **hub feature IDs**: it reads each repo's own
  numbering, which may be missing, duplicated or inconsistent, groups the pieces of one feature across repos, and
  proposes one fresh hub ID per feature with a mapping table (original repo, path, original ID → hub ID) so nothing
  is lost and the original IDs stay searchable. It also proposes the global constitution content it can see (shared API and auth rules) and each
  spoke's local constitution (stack, CLI gates found in CI config). Nothing is written to the hub specs yet; every
  uncertainty is an open question in the proposal.
- **3. Human review.** The human edits or approves `adoption/proposal.md`. Merging, splitting and renaming
  features happens here.
- **4. Apply (script + skill).** From the approved proposal: hub `specs/<feature-id>/` folders with factory
  frontmatter, the source text kept and a `Source:` line per source (repo, path, commit); contracts copied from the
  services' API definitions into `contracts/`; each service onboarded as a spoke with merge-safe rules (files it
  already has are kept, factory sections are appended, never replaced). Every adopted spec starts as `status:
  draft`, with its drift findings and the ID mapping recorded in the spec. Finishes only when the compliance linter
  passes on the hub and every spoke.
- Works for repos with no specs at all: their features are inferred from code, API definitions and tests, marked as
  inferred, and always left as open questions for a human.
- **After adoption**: each adopted draft goes through the normal factory flow (verify, decompose to issues,
  implement, gates). The implementer reconciles code with spec, and the spec reaches `implemented` only when the
  gates pass and a human is satisfied. Adoption itself never marks a spec implemented.
- README section and a migration-guide note.
Out: sources outside git such as Confluence, Notion or Jira (v1 keeps it simple: export them into a repo folder
first); changing service code or tests during adoption; importing open issues or PRs; adopting more than one product at a time.

## Acceptance criteria
1. On a deliberately chaotic demo product of three repos (one Spec Kit, one with ad hoc `docs/` specs, one with only
   an OpenAPI file and code; mixed, duplicated and missing feature numbers; some code out of sync with its spec), the inventory lists every spec-like source in all three, with repo, path and commit.
2. A feature whose spec text lives in one repo and whose API definition lives in another comes out of synthesis as
   one proposed feature with `affected_repos` naming both, and its contract taken from the API definition.
3. A deliberate conflict in the fixture (two repos describing the same endpoint differently) is reported in the
   proposal, not silently resolved.
4. After apply, every pre-existing file in every service repo is unchanged apart from appended factory sections, the
   hub specs carry `Source:` lines for every source used, and the linter passes on the hub and all spokes.
5. Every planted spec-vs-code drift in the demo (an endpoint in a spec but not in code, a field in code but not in
   the spec, a status code that differs) is reported in the proposal and recorded in the adopted spec.
6. Feature IDs: every adopted feature gets one hub ID; the mapping table covers every original ID found, including
   duplicates and features that had none, and two repos' "001" that are different features get different hub IDs.
7. Every adopted spec has `status: draft`; none is `implemented`.
8. Running inventory and apply twice on an unchanged product is a no-op.

## Decisions (Rakesh, 2026-12-21)
- Pilot: build chaotic demo products ourselves (code out of sync with specs, random numbering) and see how adoption
  adapts and what drift it catches. A real product can come later.
- Adopted specs start as `draft`; each then goes through implementation and closes when the result is satisfactory.
- Numbering is decided intelligently by synthesis (the original numbering may be random), with a mapping table.
- No sources outside git in v1.

## Open questions
- None blocking. The demo products' exact contents are a plan detail.
