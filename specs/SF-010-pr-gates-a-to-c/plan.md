# Plan: SF-010

## Steps
1. Gate A as `scripts/gates/traceability.sh`.
2. Gate B as `scripts/gates/test-tamper.sh` with per-language rule files.
3. Gate C as `scripts/gates/contract-conformance.sh` using `oasdiff` / `buf`.
4. Wrap each in a job in `verify-spoke-pr.yml`; all scripts runnable locally.

## Files touched
`.github/workflows/verify-spoke-pr.yml`, `scripts/gates/*`, `templates/service-spoke/.github/workflows/pr-quality-gate.yml`

## Risks
Gate B heuristics can be gamed (e.g. assertions moved to helpers); Gate D covers semantic weakening.
