---
name: decompose-to-issues
description: Turn an approved hub spec (status verified or ready-for-issues) into one GitHub issue per affected spoke, each carrying Feature-ID and Hub-Spec-SHA and labelled agent-ready or blocked-dependency. Use when a human says a spec is approved and ready to build.
---
# decompose-to-issues

You are turning one approved spec in a product hub into work items for the service spokes. A script does the
mechanical part so the result is the same every time. Your job is to check the inputs, run it, and report.

## Step 1. Confirm the spec is approved

Open `specs/<feature-id>/spec.md`. Continue only if `status` is `verified` or `ready-for-issues`. A human sets
that status; if it is still `draft`, stop and say so. Do not change the status yourself to get past this.

Check that every `affected_repos` entry appears in `workspace.yaml` with a GitHub URL, and that
`contracts/` holds at least one contract when the spec defines an interface.

## Step 2. Preview

From the hub root:

```bash
.agents/skills/decompose-to-issues/scripts/decompose.sh <feature-id> --dry-run
```

The preview shows the Hub-Spec-SHA, the label (`agent-ready`, or `blocked-dependency` with the unmet
dependencies), and each issue body. Show the human the preview if they asked to review before creating.

The script refuses when the working tree is dirty or has unpushed commits, because the SHA in the issues must
be one that every spoke and reviewer can fetch. Fix that (commit and push the spec) rather than working around it.

## Step 3. Create the issues

```bash
.agents/skills/decompose-to-issues/scripts/decompose.sh <feature-id>
```

It is safe to re-run: a repo that already has an open issue with the same `Feature-ID:` line is skipped.
When every issue exists, it sets the spec `status: in-progress`, commits with the trailers, and pushes.
Use `--no-push` if the human wants to push the status change themselves.

## Step 4. Report

Tell the human: the Hub-Spec-SHA, each issue URL (or "already existed"), the label used and why, and the next
step. With `agent-ready`, cloud agents start on their own (once SF-009 is installed); locally, run
`./scripts/run-local-factory.sh <feature-id> <service> [claude|codex|opencode]`.

## Never

- Never edit `contracts/` or the spec body while decomposing.
- Never create issues by hand with a different body format; Gate A depends on the exact trailer lines.
