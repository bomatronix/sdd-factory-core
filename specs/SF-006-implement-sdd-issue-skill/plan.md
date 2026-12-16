# Plan: SF-006

## Steps
1. Write the skill as numbered steps with explicit shell snippets (gate extraction, evidence formatting, trailer lines).
2. Define the blocker comment template and the evidence block format in `docs/conventions.md`.
3. Test with Claude Code and Codex locally against the pilot spoke (via SF-007).

## Files touched
`skills/implement-sdd-issue/SKILL.md`, `docs/conventions.md`

## Risks
Agents may paraphrase output instead of pasting it; evidence format includes the exit code line so CI can cross-check (SF-010).
