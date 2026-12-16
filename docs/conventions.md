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

## Versioning

`sdd-factory-core` uses semver tags (`vX.Y.Z`), pinned in three places: the git tag, the hub's `.factory-version`,
and `@vX.Y.Z` on every reusable-workflow `uses:` line. All three must agree (`workflow-pin` check).

| Change | Bump | Migration |
| --- | --- | --- |
| Removes or renames a required path, field or label | major | required, may need the AI migration skill |
| Adds a required path, heading or field | minor | required (deterministic script, plus backfill skill if content is needed) |
| Fixes, wording, new optional items | patch | none |
