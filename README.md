# sdd-factory-core

Versioned, agent-agnostic, 3-tier Spec-Driven Development (SDD) software factory.

- **Tier 1 – `sdd-factory-core` (this repo):** vendor-neutral skills, templates, reusable GitHub workflows, platform scripts, migrations.
- **Tier 2 – `product-<name>-home`:** one hub per product; cross-repo specs, locked contracts, global constitution.
- **Tier 3 – service spokes:** one repo per service; local constitution, `.specify/specs/<feature-id>/` plan/tasks/validation, code.

## How a feature flows

1. **Specify (hub).** An agent with the `draft-cross-repo-spec` skill turns an idea into `specs/<id>/` (spec, plan,
   validation, locked contracts). A human approves it by setting `status: ready-for-issues`; contracts are now locked.
2. **Decompose (hub).** `decompose-to-issues` opens one issue per affected spoke with `Feature-ID` and
   `Hub-Spec-SHA`, labelled `agent-ready`, or `blocked-dependency` while a `depends_on` feature is unfinished.
3. **Build (spoke).** The `agent-ready` label starts `dispatch-agent.yml`: Claude Code or Codex implements the issue
   with the `implement-sdd-issue` skill against the hub snapshot at `Hub-Spec-SHA`, then the factory App opens a PR
   or posts a blocker. The same skill runs locally through the hub's `run-local-factory.sh`.
4. **Check (spoke PR).** `verify-spoke-pr.yml` runs Gate A traceability, B test tampering, C contract conformance,
   the CLI gates, D blind AI review and E retry cap (`needs-human` past `max_ci_retries`).
5. **Merge and sync (hub).** A human merges. The spoke tells the hub, `sync-spoke-status.yml` records it in the spec,
   sets `implemented` when every affected repo has merged, and promotes unblocked `blocked-dependency` issues.

```mermaid
sequenceDiagram
  actor H as Human
  participant Hub as Hub repo
  participant Sp as Spoke repo
  participant Ag as Coding agent
  participant G as PR gates A-E
  H->>Hub: approve spec (ready-for-issues)
  Hub->>Sp: issue with Feature-ID + Hub-Spec-SHA, label agent-ready
  Sp->>Ag: dispatch-agent runs implement-sdd-issue
  Ag-->>Sp: factory App opens PR (or posts a blocker)
  Sp->>G: pr-quality-gate
  G-->>Hub: spoke-pr-opened / spoke-escalated
  H->>Sp: review and merge
  Sp-->>Hub: spoke-pr-merged, spec becomes implemented
```

## Quickstart

Needs bash 4+, git, python3 with `pip install pyyaml jsonschema`, and `gh` (signed in) for decomposing.

```bash
git clone https://github.com/<org>/sdd-factory-core && cd sdd-factory-core && git checkout v1.0.0
scripts/init-product.sh demo --org <org> --version v1.0.0 --dest ../product-demo-home   # the hub
scripts/onboard-service.sh ../ping-service --product demo --org <org> --version v1.0.0  # each spoke
scripts/check-factory-compliance.sh ../product-demo-home     # exit 0 = compliant
cd ../product-demo-home
# edit workspace.yaml (spoke URLs), constitution.md and docs/architecture.md; push the hub and each spoke
./scripts/sync-workspace.sh            # clones the spokes into repos/ and installs the skills
# ask your agent: "use draft-cross-repo-spec for <idea>"; review; set status: ready-for-issues; push
.agents/skills/decompose-to-issues/scripts/decompose.sh <feature-id>         # cloud: one issue per spoke
./scripts/run-local-factory.sh <feature-id> <service> claude|codex|opencode  # or build locally
```

`--from-worktree` stamps from an untagged checkout (factory development only).

### Supported runners

| Where | Runners |
| --- | --- |
| Cloud (`dispatch-agent.yml`) | Claude Code (default), Codex (`AGENT_RUNNER=codex`) |
| Local (`run-local-factory.sh`) | `claude`, `codex`, `opencode`; Cursor and Copilot read `AGENTS.md` and the skills |
| Gate D reviewer | Claude (`REVIEWER_MODEL`, default `claude-sonnet-5-5`) |

Devin is not wired yet; `max_acu_budget` in spec frontmatter is reserved for it.

## Cloud setup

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

## Checking a repo

```bash
pip install pyyaml jsonschema          # linter dependencies (bash 4+ and python3 also required)
scripts/check-factory-compliance.sh path/to/product-x-home      # or a service spoke; --json for CI
```

- Conventions (IDs, lifecycle, labels, trailers, events, versioning): [docs/conventions.md](docs/conventions.md)
- Schemas: [schemas/](schemas/) · Cross-repo auth: [ADR 002](docs/decisions/002-cross-repo-auth.md) (GitHub App)
- Templates: [templates/product-home](templates/product-home), [templates/service-spoke](templates/service-spoke)

## Development and releases

This repo's own build is specified in `specs/SF-*` in the same format the factory enforces. Releases are annotated
`vX.Y.Z` tags; see [CHANGELOG.md](CHANGELOG.md) and [migrations/MIGRATION_GUIDE.md](migrations/MIGRATION_GUIDE.md).

```bash
sudo apt-get install bats shellcheck   # macOS: brew install bats-core shellcheck bash
bats tests/
shellcheck -x $(git ls-files '*.sh')
```
