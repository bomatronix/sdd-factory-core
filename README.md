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

## Using it today (M2: local loop)

```bash
pip install pyyaml jsonschema          # bash 4+, git and python3 also required; gh for decompose
scripts/init-product.sh demo --org my-org --version vX.Y.Z      # stamps product-demo-home/
scripts/onboard-service.sh path/to/ping-service --product demo --org my-org --version vX.Y.Z
cd product-demo-home
./scripts/sync-workspace.sh            # clones workspace.yaml services into repos/, installs skills
# ask your agent: "use draft-cross-repo-spec for <idea>", review, set status: ready-for-issues, then
.agents/skills/decompose-to-issues/scripts/decompose.sh <feature-id>        # one issue per spoke
./scripts/run-local-factory.sh <feature-id> <service> claude|codex|opencode # agent implements locally
```

`--from-worktree` stamps from an untagged checkout (development only).

## Cloud loop (M3)

Reusable workflows that hubs and spokes call at their pinned tag (the stamped callers already do):

| Workflow | Called from | Does |
| --- | --- | --- |
| `verify-contracts.yml` | hub, every push and PR | Compliance linter, contract lint (Redocly, JSON Schema, buf), contract lock |
| `dispatch-agent.yml` | spoke, issue labelled `agent-ready` | Gate A on the issue, one Claude Code or Codex run in CI mode, then a PR or a posted blocker |
| `verify-spoke-pr.yml` | spoke, every PR | Gate A traceability, Gate B test tampering, Gate C contract conformance, CLI gates re-run, Gate D blind AI review, Gate E retry cap; tells the hub when a PR opens, merges or is escalated |
| `sync-spoke-status.yml` | hub, `repository_dispatch` from spokes | Updates the spec's status and "Spoke status" table; when a feature is implemented, promotes unblocked `blocked-dependency` issues to `agent-ready` |

One-time setup per product:

1. Create a GitHub App (Contents, Issues, Pull requests: read and write; no webhook) and install it on the hub and
   every spoke. Add secrets `FACTORY_APP_ID` and `FACTORY_APP_PRIVATE_KEY` to each spoke (and the hub).
2. In each spoke add `CLAUDE_CODE_OAUTH_TOKEN` (`claude setup-token`) or `ANTHROPIC_API_KEY`, or `OPENAI_API_KEY`
   with repository variable `AGENT_RUNNER=codex`. Gate D's blind reviewer always uses the Claude secret (optional
   variable `REVIEWER_MODEL`, default `claude-sonnet-5-5`).
3. In each spoke set repository variable `FACTORY_SETUP_COMMAND` (e.g. `pip install -e '.[dev]'`) and add a
   ```` ```contract-export ```` block to `.specify/memory/constitution.md` that prints the service's OpenAPI.
4. Add the same App secrets to the hub, so `sync-spoke-status.yml` can push status commits and relabel spoke issues.
5. If `sdd-factory-core` is private, allow access under its Settings → Actions → General → Access.

## Checking a repo (M1)

```bash
pip install pyyaml jsonschema          # linter dependencies (bash 4+ and python3 also required)
scripts/check-factory-compliance.sh path/to/product-x-home      # or a service spoke; --json for CI
```

- Conventions (IDs, lifecycle, labels, trailers, events, versioning): [docs/conventions.md](docs/conventions.md)
- Schemas: [schemas/](schemas/) · Cross-repo auth: [ADR 002](docs/decisions/002-cross-repo-auth.md) (GitHub App)
- Templates: [templates/product-home](templates/product-home), [templates/service-spoke](templates/service-spoke)

## Development

```bash
sudo apt-get install bats shellcheck   # macOS: brew install bats-core shellcheck bash
bats tests/
shellcheck -x $(git ls-files '*.sh')
```
