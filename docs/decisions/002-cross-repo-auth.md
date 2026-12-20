# ADR 002: Cross-repo authentication uses a GitHub App

- Status: accepted (2026-12-16)
- Deciders: rakesh

## Context

Workflows get a `GITHUB_TOKEN` scoped to their own repository. The factory crosses repositories in three places:

1. Gate C reads the hub's `specs/<id>/contracts/` at `Hub-Spec-SHA` from a spoke PR check.
2. Gate E and PR events send `repository_dispatch` from a spoke to its hub.
3. Hub status sync commits spec status and relabels spoke issues (`blocked-dependency` → `agent-ready`).

Options were fine-grained personal access tokens (PATs) or a GitHub App.

## Decision

Use one GitHub App, `sdd-factory-bot`, installed on the core repo, every product hub and every spoke.
Workflows mint short-lived installation tokens with `actions/create-github-app-token`.

Permissions (repository): Contents read and write, Issues read and write, Pull requests read and write,
Metadata read, Actions read. Contents write is needed only for hub status commits and upgrade branches.

## Secrets and variables

| Name | Kind | Where | Used by |
| --- | --- | --- | --- |
| `FACTORY_APP_ID` | variable | org or each repo | all cross-repo steps |
| `FACTORY_APP_PRIVATE_KEY` | secret | org or each repo | all cross-repo steps |
| `HUB_REPO` | variable | each spoke | Gate C, event dispatch (`owner/name`) |

The course names `HUB_READ_TOKEN` and `CROSS_REPO_DISPATCH_TOKEN` are not used; both are App installation tokens
minted per job.

## Consequences

- Tokens expire after one hour and are never stored.
- Actions appear as the bot, not as a person.
- The App can be added to branch-protection bypass lists for status commits only.
- Setup is a one-time step (about 10 minutes) before milestone M3.
