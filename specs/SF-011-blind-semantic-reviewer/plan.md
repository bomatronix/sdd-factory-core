# Plan: SF-011

## Steps
1. `scripts/gates/assemble-review-input.sh` (pure, testable).
2. Prompt + JSON schema.
3. Small caller (Python or Node) that calls the API, validates output, posts the review via `gh api`.
4. Seed three test PRs on the pilot spoke (clean, extra endpoint, PII log).

## Files touched
`prompts/blind-review.md`, `schemas/review-output.schema.json`, `scripts/gates/blind-review.*`, `.github/workflows/verify-spoke-pr.yml`

## Risks
Cost per PR; cap tokens and skip on docs-only diffs.
