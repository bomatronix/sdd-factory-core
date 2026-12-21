# Factory conventions

The single reference for names, formats and lifecycles shared by every tier. Machine-checkable versions live in
`schemas/`; when this page and a schema disagree, the schema wins and this page is a bug.

## Tiers

| Tier | Repo | Holds |
| --- | --- | --- |
| 1 | `sdd-factory-core` | Skills, templates, reusable workflows, platform scripts, migrations |
| 2 | `product-<name>-home` | Global constitution, cross-repo specs and locked contracts, workspace of spokes |
| 3 | service spoke | Local constitution, `.specify/specs/<feature-id>/` plan/tasks/validation, code |

Directory contract per tier, with `factory` vs `product` ownership: [`schemas/tier-layout.yaml`](../schemas/tier-layout.yaml).
Upgrades replace `factory` paths only and never touch `product` paths.

## Feature IDs

- Product features: `NNN-kebab-slug`, e.g. `001-user-billing-flow`. `000-*` is reserved for factory smoke tests.
- Factory-internal specs: `PREFIX-NNN-kebab-slug`, e.g. `SF-004-compliance-linter`.
- Regex: `FEATURE_ID_RE` in [`schemas/patterns.env`](../schemas/patterns.env).
- The same ID names the hub folder `specs/<id>/`, the spoke folder `.specify/specs/<id>/` and the branch `feat/<id>`.

## spec.md frontmatter

Schema: [`schemas/spec-frontmatter.schema.json`](../schemas/spec-frontmatter.schema.json).

| Field | Required | Meaning |
| --- | --- | --- |
| `feature_id` | yes | Matches the folder name |
| `status` | yes | See lifecycle below |
| `affected_repos` | yes | Spoke repo names that receive issues |
| `depends_on` | yes (may be `[]`) | Feature IDs that must be `implemented` first |
| `max_agent_minutes` | yes | Wall-clock cap per agent run, any runner |
| `max_ci_retries` | yes | Failed gate or CI attempts before escalation |
| `max_acu_budget` | no | Devin-only ACU cap; other runners ignore it |
| `milestone`, `owner` | no | Planning metadata |

## Status lifecycle

| From | To | Who or what |
| --- | --- | --- |
| (new) | `draft` | `draft-cross-repo-spec` skill or a human |
| `draft` | `verified` | Human review; contracts pass `verify-contracts.yml` |
| `verified` | `ready-for-issues` | Human approval; contracts are now **locked** |
| `ready-for-issues` | `in-progress` | `decompose-to-issues` after creating spoke issues |
| `in-progress` | `implemented` | `sync-spoke-status.yml` when every affected repo has a merged PR |
| any | `needs-human` | Escalation (agent blocker or retry cap exceeded) |
| `needs-human` | `in-progress` | Human, after resolving the blocker |
| `verified` or later | `draft` | Human, to re-open and change a locked contract |

## Labels

| Label | Where | Meaning |
| --- | --- | --- |
| `agent-ready` | spoke issues, hub upgrade PRs | Triggers `agent-dispatch.yml` |
| `blocked-dependency` | spoke issues | A `depends_on` feature is not `implemented`; promoted automatically later |
| `needs-human` | spoke issues and PRs | Agent stopped or retry cap exceeded |
| `allow-test-edit` | spoke PRs | Bypasses Gate B; plan.md must list the authorized test changes |

## Traceability trailers

Every spoke issue and PR body carries, each on its own line:

```text
Feature-ID: 001-user-billing-flow
Hub-Spec-SHA: 0123456789abcdef0123456789abcdef01234567
```

`Hub-Spec-SHA` is `git rev-parse HEAD` of the hub at the moment issues were created, from a clean, pushed tree.
Regexes: `FEATURE_ID_TRAILER_RE` and `HUB_SHA_TRAILER_RE` in `schemas/patterns.env`; Gate A uses them verbatim.

## Branches

| Branch | Repo | Purpose |
| --- | --- | --- |
| `feat/<feature-id>` | spoke | Agent or human implementation |
| `chore/upgrade-sdd-factory-<version>` | hub | Upgrade PR from `broadcast-upgrade.yml` |
| `chore/sync-factory-<version>` | spoke | Cascade from hub `sync-workspace.sh` |

## Cross-repo events

Spokes notify their hub with `repository_dispatch`. Schema:
[`schemas/dispatch-event.schema.json`](../schemas/dispatch-event.schema.json).

| Event | Sent when |
| --- | --- |
| `spoke-pr-opened` | A `feat/*` PR opens in a spoke |
| `spoke-pr-merged` | That PR merges |
| `spoke-escalated` | Retry cap exceeded or agent posted a blocker |

Authentication: GitHub App, see [ADR 002](decisions/002-cross-repo-auth.md).

## CLI gates block

A spoke's `.specify/memory/constitution.md` lists its verification commands in one fenced block tagged `cli-gates`,
one command per line. Skills and CI extract it with:

```bash
scripts/lib/extract-cli-gates.sh .specify/memory/constitution.md
```

## Evidence format

Under `## Agent Execution Evidence` in `validation.md`, each gate is recorded as:

````text
### $ <command>
```
<exact stdout and stderr>
```
exit: <code>
````

Evidence is written by `implement-sdd-issue/scripts/run-gates.sh`, never by hand. Each run replaces the section
and adds a row to the `## Gate attempts` table in `tasks.md`; that row count is the attempt number checked
against `max_ci_retries`.

## Blocker format

When an agent stops (gates still failing after `max_ci_retries`, a contract or constitution would have to
change, or an input is missing), it writes this and opens no pull request:

```markdown
## Blocked: <feature-id>
Feature-ID: <feature-id>
Hub-Spec-SHA: <sha>
**What failed:** <gate command or decision that blocks it>
**Last output (tail):** <last 30 lines, in a code block>
**What I tried:** <one line per attempt>
**Question for a human:** <the single decision or fix needed>
```

| Mode | Where it goes |
| --- | --- |
| `FACTORY_MODE=local` | `.specify/specs/<feature-id>/BLOCKED.md`, committed on `feat/<feature-id>` |
| `FACTORY_MODE=remote` | Comment on the spoke issue, plus the `needs-human` label |

## Platform scripts

| Script | Where | Does |
| --- | --- | --- |
| `init-product.sh` | core | Stamps a hub from a core tag (`git archive`), runs the linter |
| `verify-contracts.sh` | core (run by `verify-contracts.yml`) | Lints `specs/*/contracts/` (Redocly, JSON Schema, buf) and enforces the contract lock against a base commit |
| `agent-handover.sh` | core (run by `dispatch-agent.yml`) | Turns a finished CI agent run into one outcome: PR, posted blocker, or `needs-human` |
| `gates/traceability.sh` | core | Gate A: trailers on an issue or PR, branch name, `.specify` files and evidence |
| `gates/test-tamper.sh`, `gates/contract-conformance.sh`, `gates/rerun-cli-gates.sh` | core (run by `verify-spoke-pr.yml`) | Gate B, Gate C, and the CLI gates re-run against the evidence |
| `gates/blind-review.sh`, `gates/post-review.sh` | core (run by `verify-spoke-pr.yml`) | Gate D: blind review of the diff against the pinned sources only (`prompts/blind-review.md`, `schemas/blind-review.schema.json`), posted as a PR review |
| `sync-status.sh` | core (run by `sync-spoke-status.yml`) | Applies one spoke event to the hub spec, commits and pushes (re-applies on a race), promotes unblocked issues |
| `onboard-service.sh` | core | Adds the spoke layout to a service repo without overwriting its files |
| `sync-workspace.sh` | hub | Clones/fast-forwards spokes into `repos/`, installs skills, reports version drift |
| `run-local-factory.sh` | hub | Runs `claude -p`, `codex exec` or `opencode run` on one feature in one spoke |
| `new-spec.sh`, `decompose.sh` | hub skills | Create a spec folder; open spoke issues for an approved spec |
| `start-feature.sh`, `run-gates.sh` | spoke skill | Create `.specify/specs/<id>/`; run gates and record evidence |

Hub and skill scripts need bash 4+, git and python3 with PyYAML (macOS: `brew install bash`).

## Versioning

`sdd-factory-core` uses semver tags (`vX.Y.Z`), pinned in three places: the git tag, the hub's `.factory-version`,
and `@vX.Y.Z` on every reusable-workflow `uses:` line. All three must agree (`workflow-pin` check).

| Change | Bump | Migration |
| --- | --- | --- |
| Removes or renames a required path, field or label | major | required, may need the AI migration skill |
| Adds a required path, heading or field | minor | required (deterministic script, plus backfill skill if content is needed) |
| Fixes, wording, new optional items | patch | none |
