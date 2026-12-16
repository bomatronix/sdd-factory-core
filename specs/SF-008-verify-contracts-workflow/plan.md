# Plan: SF-008

## Steps
1. Write the reusable workflow with pinned action versions (SHA-pinned).
2. Add the contract-lock check as a script `scripts/check-contract-lock.sh` (testable locally).
3. Test from a scratch caller repo.

## Files touched
`.github/workflows/verify-contracts.yml`, `scripts/check-contract-lock.sh`, `templates/product-home/.github/workflows/verify-contracts.yml`

## Risks
Private-repo reusable workflow access must be enabled before the pilot.
