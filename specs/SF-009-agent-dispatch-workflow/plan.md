# Plan: SF-009

## Steps
1. Guard job (trailer check, dedupe, concurrency).
2. Adapter jobs with `if: inputs.runner == ...`.
3. Comment-back step shared by all adapters.
4. Test on the pilot spoke with claude-code; add codex; add devin last.

## Files touched
`.github/workflows/dispatch-agent.yml`, `templates/service-spoke/.github/workflows/agent-dispatch.yml`

## Risks
Runner APIs change; pin action versions and check docs at build time.
