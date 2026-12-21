---
name: draft-cross-repo-spec
description: Turn a feature idea into a hub spec folder (spec.md, plan.md, validation.md, contracts/) in a product-*-home repository, asking the human for missing intent instead of inventing it. Use when someone wants to specify a new cross-service feature.
---
# draft-cross-repo-spec

You are drafting one feature spec in a product hub (`product-<name>-home`). You write files under
`specs/<feature-id>/` only. You never write service code and you never change `constitution.md`.

Helper scripts live next to this file in `scripts/`. Run them from the hub root.

## Step 1. Read the context

Read, in this order: `constitution.md`, `docs/architecture.md`, `README.md`, `ROADMAP.md` (context only, it
authorizes nothing), `workspace.yaml` (the services that exist), and any `specs/*/spec.md` the idea touches.

## Step 2. Interview before writing

Collect every open question first, then ask them in one batch. Ask only what the files do not already answer.
Cover at least:

- Who needs this and what changes for them (business intent).
- Which services change, and which service owns each new endpoint, event or field.
- Exact interface shape: paths, methods, request and response fields with types, status codes, errors.
- Acceptance criteria a test can check across services.
- Dependencies on other features (their feature IDs), and what is explicitly out of scope.

If the human says to proceed with questions open, choose the most careful reading and record each choice
under "Open questions" in `spec.md` as an assumption. Never invent business facts, numbers or fields.

## Step 3. Create the folder

Pick the next free number (`ls specs/`; `000-` is reserved for factory smoke tests unless the human asks for
it), then run:

```bash
.agents/skills/draft-cross-repo-spec/scripts/new-spec.sh <NNN-kebab-slug> "<Feature title>"
```

## Step 4. Write the four parts

- `spec.md`: keep the frontmatter keys. Set `affected_repos` to service names from `workspace.yaml`,
  `depends_on` to prerequisite feature IDs (or `[]`), and leave `status: draft`. Fill every section:
  business intent, numbered Given/When/Then acceptance criteria, affected services table, contracts list,
  out of scope, open questions.
- `contracts/`: one file per interface, following the contract standards in `constitution.md`.
  HTTP APIs as OpenAPI 3.1 YAML (`<name>.openapi.yaml`), events and payloads as JSON Schema
  (`<name>.schema.json`), RPC as Protobuf (`<name>.proto`). Every field has a type; every operation lists its
  error responses. Delete `contracts/.gitkeep` once a contract exists.
  OpenAPI files need a `servers` entry; use a relative URL (`- url: /`) rather than localhost or example.com,
  which `redocly lint` flags.
- `plan.md`: the rollout sequence table, one row per service change, in an order where nothing calls an
  interface before it exists; compatibility during rollout; rollback per step.
- `validation.md`: cross-service smoke scenarios that prove the acceptance criteria after deployment.

## Step 5. Check

Run the factory linter if a core checkout is available, and a contract linter for OpenAPI files if one is
installed. Report any command you could not run instead of skipping it silently.

```bash
"${SDD_FACTORY_CORE:-../sdd-factory-core}/scripts/check-factory-compliance.sh" .
npx --yes @redocly/cli lint specs/<feature-id>/contracts/*.openapi.yaml   # when OpenAPI files exist
```

Fix every failure, then show the human a short summary: files written, open questions, and the request to
review. A human moves `status` to `verified` and then `ready-for-issues`; you do not.

## Never

- Never set `status` beyond `draft`.
- Never edit an existing spec whose status is `ready-for-issues` or later (its contracts are locked).
- Never write outside `specs/<feature-id>/`.
