# Plan: SF-012

## Steps
1. Event schema + emitter step in the spoke workflow.
2. Hub sync script `scripts/sync-status.sh` (edit frontmatter with `yq`, commit).
3. Promotion script using `gh issue list --label blocked-dependency` across repos in `workspace.yaml`.
4. Gate E counter.

## Files touched
`.github/workflows/verify-spoke-pr.yml`, `.github/workflows/sync-spoke-status.yml`, `templates/product-home/.github/workflows/sync-spoke-status.yml`, `scripts/sync-status.sh`

## Risks
Bot commits to `main` may conflict with branch protection; use a GitHub App with a bypass or a PR-based update.
