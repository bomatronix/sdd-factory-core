---
feature_id: SF-018-adopt-existing-sdd-repos
status: draft
affected_repos: [sdd-factory-core]
depends_on: [SF-003-service-spoke-template, SF-004-compliance-linter, SF-005-spec-authoring-skills]
max_agent_minutes: 60
max_ci_retries: 3
milestone: M5
---
# SF-018 Adopt existing SDD and Spec Kit repos

## Intent
Bring a service repo that already does spec-driven development (GitHub Spec Kit, or hand-written specs) into a
product without losing its history: it becomes a spoke, its feature specs become hub specs, and its code is left
alone. Today `onboard-service.sh` refuses such repos because the template would overwrite files they already have.
Asked for by Rakesh (2026-12-16: "migration from different pattern to this pattern like pure sdd to factory");
added to M5 on 2026-12-21. Separate from SF-013, which moves factory repos between factory versions.

## Scope
In:
- `scripts/adopt-service.sh <service-dir> --product NAME --hub HUB_DIR [--org ORG] [--version vX.Y.Z] [--dry-run]`:
  detects the repo's layout, adds the spoke files the repo lacks, and merges where it has its own: an existing
  `.specify/memory/constitution.md` keeps its text and gains the factory sections (inheritance header, `cli-gates`
  and `contract-export` blocks) as empty placeholders; existing `AGENTS.md` / `CLAUDE.md` content is kept below the
  factory router. Prints every file it adds, merges or leaves alone; `--dry-run` changes nothing.
- Spec lift: each feature spec found in the repo is copied into `HUB_DIR/specs/<feature-id>/` as a hub spec with the
  factory frontmatter, `affected_repos: [<service>]`, the original text kept, and a `Source:` line pointing at the
  original file and commit. Contracts found next to a spec go to its `contracts/`. The original files stay in the
  spoke.
- `skills/adopt-sdd-repo/SKILL.md`: the AI half. Maps each lifted spec's sections onto the hub template headings
  without deleting content, fills the spoke constitution placeholders by asking the human (stack, CLI gates, how to
  export the OpenAPI), and records anything it cannot map as an open question in that spec. Finishes only when the
  compliance linter passes on the hub and the spoke.
- Detection for at least: Spec Kit layout (`.specify/` plus feature folders with `spec.md`, `plan.md`, `tasks.md`) and
  a plain `specs/` or `docs/specs/` folder of Markdown specs.
- README section and a migration-guide note.
Out: rewriting or moving the service's code; converting tests; multi-service specs split across several adopted
repos (each repo is adopted on its own); importing open issues or PRs.

## Acceptance criteria
1. Adopting a fixture Spec Kit repo leaves every pre-existing file's content intact (`git diff` shows only
   additions and the merged sections), and the spoke passes `check-factory-compliance.sh` once the skill has filled
   the placeholders.
2. Each fixture feature spec appears in the hub as `specs/<feature-id>/spec.md` with valid factory frontmatter, the
   original text, and a `Source:` line naming the file and commit; the hub passes the linter.
3. `--dry-run` prints the full change list and leaves both repos unchanged.
4. Running the adoption twice is a no-op.
5. A repo with no recognisable specs is onboarded as a plain spoke with a message saying no specs were found.

## Open questions
- Which real repo should be the pilot for adoption? A fixture is enough for the tests, but a real Spec Kit or
  hand-written-spec repo would show what the detection misses.
- What `status` should a lifted spec get when its code already exists: `implemented`, or `draft` until a human
  confirms the code matches the spec?
- Feature IDs: keep the repo's own numbering (Spec Kit uses `NNN-name`, which already fits the factory pattern) or
  renumber to avoid clashes with existing hub specs?
- Spec Kit's current folder layout must be checked against its latest release when this is built (it has changed
  between versions).
