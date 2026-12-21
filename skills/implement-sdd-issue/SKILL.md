---
name: implement-sdd-issue
description: Implement one hub feature inside a service spoke, from a GitHub issue or a local run. Reads both constitutions and the locked contracts, writes .specify plan/tasks/validation, runs the cli-gates with recorded evidence, and escalates instead of opening a broken PR. Use when given a Feature-ID and Hub-Spec-SHA.
---
# implement-sdd-issue

You are implementing one feature in this service repository (a "spoke"). Work only in this repository.
Follow the steps in order. Do not skip a step, and do not summarize output that a step says to paste.

## Inputs

Find these in the issue body or the prompt. If any is missing, stop and ask (step 5 format).

- `Feature-ID:` e.g. `001-user-billing-flow`
- `Hub-Spec-SHA:` 40 hex characters
- The hub spec folder at that SHA: `spec.md`, `plan.md`, `validation.md`, `contracts/`
  (a local path in local mode, GitHub links in remote mode)
- `max_ci_retries` (from the spec frontmatter; default 3)
- Mode: `FACTORY_MODE=local`, `ci` or `remote` (default `local`)
  - `local`: a human's machine (`run-local-factory.sh`). Commit, never push.
  - `ci`: a factory workflow (`dispatch-agent.yml`). Same as local: commit or write BLOCKED.md, never push,
    comment or open a PR. The workflow pushes and opens the PR, or posts your blocker, after you stop.
  - `remote`: an agent with its own GitHub access and no handover step. You push and open the PR yourself.

Helper scripts live next to this file in `scripts/`. Run them from the repository root, for example
`.agents/skills/implement-sdd-issue/scripts/run-gates.sh <feature-id>`.

## Step 1. Read the rules

1. The global constitution (`constitution.md` of the product hub, at `Hub-Spec-SHA`).
2. `.specify/memory/constitution.md` (local). The global one wins on any conflict.
3. The hub `spec.md`, every file in `contracts/`, then the hub `plan.md` and `validation.md`.

Contracts are locked. If the work cannot be done without changing a contract, stop and escalate (step 5).

## Step 2. Plan in the spoke

Run `scripts/start-feature.sh <feature-id> <hub-spec-sha> [<hub spec link>]`. It creates
`.specify/specs/<feature-id>/plan.md`, `tasks.md` and `validation.md` from the templates (existing files are kept).

- `plan.md`: the design for this service, the files to change, and an "Authorized test changes" section.
  Leave that section as "None" unless the hub plan or a human explicitly authorizes a test change.
- `tasks.md`: small numbered tasks with checkboxes. Tick them as you finish them.
- `validation.md`: copy the hub scenarios that this service owns into the scenario table.

## Step 3. Implement

- Write code and tests that match `contracts/` exactly: paths, methods, fields, types, status codes.
- Follow both constitutions: tech stack, approved libraries, forbidden patterns.
- Test-tampering rule: never delete, skip or weaken an existing assertion or test, and never lower a
  coverage threshold, unless `plan.md` "Authorized test changes" names that test. New tests are always fine.
- Do not add dependencies outside "Approved Libraries" without a human decision recorded in `plan.md`.

## Step 4. Verify with evidence

1. Run `scripts/run-gates.sh <feature-id>`. It runs every command in the `cli-gates` block, writes the exact
   output and exit codes under `## Agent Execution Evidence` in `validation.md`, and logs the attempt in
   `tasks.md`. Do not edit that section by hand.
2. Run each scenario in the `validation.md` table and fill its Result column with what actually happened
   (command and observed output, not "works").
3. If a gate fails: fix the cause (not the test), then run `run-gates.sh` again. Each run is one attempt.
4. Stop retrying when the attempt count in `tasks.md` reaches `max_ci_retries` with gates still failing.
   Go to step 5.

## Step 5. Escalate when blocked

Escalate when gates still fail after `max_ci_retries` attempts, when a contract or constitution would have to
change, or when an input is missing or contradictory. Do not open a pull request. Write this blocker:

```markdown
## Blocked: <feature-id>
Feature-ID: <feature-id>
Hub-Spec-SHA: <sha>
**What failed:** <gate command or decision that blocks you>
**Last output (tail):**
<last 30 lines of the failing output, in a code block>
**What I tried:** <one line per attempt>
**Question for a human:** <the single decision or fix you need>
```

- Local or CI mode: save it as `.specify/specs/<feature-id>/BLOCKED.md`, commit everything (step 6, without
  the PR), and stop.
- Remote mode: post it as a comment on the issue and add the label:
  `gh issue comment <issue> --body-file <file>` then `gh issue edit <issue> --add-label needs-human`.
  Then stop.

## Step 6. Commit and hand over

1. Work on branch `feat/<feature-id>` (create it if you are not on it).
2. Commit the code, tests and the three `.specify/specs/<feature-id>/` files. End every commit message with:

   ```text
   Feature-ID: <feature-id>
   Hub-Spec-SHA: <sha>
   ```

3. Local or CI mode: stop after the commit. Do not push.
4. Remote mode, only when every gate passed in the last attempt: push the branch and open a pull request with
   `gh pr create --base <default branch> --head feat/<feature-id>`. The body must contain, each on its own line,
   `Feature-ID: <feature-id>` and `Hub-Spec-SHA: <sha>`, then a link to the hub spec at the SHA, a link to the
   issue (`Closes #<n>`), and a short validation summary: each gate with its exit code, each scenario with its
   result.

## Never

- Never claim a gate passed without its `exit: 0` line in the evidence.
- Never edit files outside this repository, including the hub.
- Never change `contracts/`, either constitution, or CI configuration to make a gate pass.
