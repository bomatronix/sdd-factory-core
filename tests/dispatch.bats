#!/usr/bin/env bats
# SF-009 / SF-010 Gate A: scripts/gates/traceability.sh and scripts/agent-handover.sh, plus workflow wiring.

load helpers/workspace

SHA=0123456789abcdef0123456789abcdef01234567
FID=000-factory-smoke-test

setup() {
  common_setup
  fake_gh
  # gh pr create prints a URL and keeps the body; gh pr list prints $GH_OPEN_PR.
  cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >> "$GH_LOG"
case "$1 $2" in
  "pr list") echo "${GH_OPEN_PR:-}"; exit 0 ;;
  "pr create") while (($#)); do [[ "$1" == --body-file ]] && cp "$2" "$GH_BODIES"; shift; done
    echo "https://github.com/acme/ping-service/pull/7"; exit 0 ;;
  "issue comment") while (($#)); do [[ "$1" == --body-file ]] && cp "$2" "$GH_BODIES"; shift; done; exit 0 ;;
esac
exit 0
EOF
  chmod +x "$T/bin/gh"
  make_spoke ping-service
  S="$T/work-ping-service"
}

body() {  # body FILE [extra lines...]
  printf 'Feature-ID: %s\nHub-Spec-SHA: %s\nSpec: https://github.com/acme/product-demo-home/blob/%s/specs/%s/spec.md\n' \
    "$FID" "$SHA" "$SHA" "$FID" > "$1"
}

# agent_commit RESULT: what a CI-mode agent leaves behind on feat/<id>. RESULT is pass, fail or blocked.
agent_commit() {
  git -C "$S" checkout -q -b "feat/$FID"
  (cd "$S" && .agents/skills/implement-sdd-issue/scripts/start-feature.sh "$FID" "$SHA" >/dev/null)
  local d="$S/.specify/specs/$FID"
  echo "x = 1" > "$S/feature.py"
  printf '\n### $ pytest -q\n```\n1 passed\n```\nexit: 0\n' >> "$d/validation.md"
  case "$1" in
    pass) printf '| 1 | `pytest -q` | 1 of 1 gates failed |\n| 2 | none | all 1 gates passed |\n' >> "$d/tasks.md" ;;
    fail) printf '| 1 | `pytest -q` | 1 of 1 gates failed |\n' >> "$d/tasks.md" ;;
    blocked) printf '## Blocked: %s\nFeature-ID: %s\nHub-Spec-SHA: %s\n**Question for a human:** which port?\n' \
      "$FID" "$FID" "$SHA" > "$d/BLOCKED.md" ;;
  esac
  git -C "$S" add -A && git -C "$S" commit -q -m "add feature"
}

handover() { (cd "$S" && "$CORE/scripts/agent-handover.sh" "$FID" "$SHA" 12 acme/product-demo-home "$@"); }

@test "Gate A accepts a traceable issue body and prints the outputs" {
  body "$T/b.md"
  run "$CORE/scripts/gates/traceability.sh" issue "$T/b.md"
  [ "$status" -eq 0 ]
  [[ "$output" == *"feature_id=$FID"* && "$output" == *"hub_sha=$SHA"* ]]
}

@test "Gate A names the missing or malformed trailer, also with CRLF bodies" {
  printf 'Feature-ID: %s\r\nHub-Spec-SHA: abc123\r\n' "$FID" > "$T/b.md"
  run "$CORE/scripts/gates/traceability.sh" issue "$T/b.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"malformed Hub-Spec-SHA"* ]]
  printf 'Feature-ID: %s\n' "$FID" > "$T/b.md"
  GITHUB_ACTIONS=true run "$CORE/scripts/gates/traceability.sh" issue "$T/b.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"::error title=Gate A traceability::missing 'Hub-Spec-SHA"* ]]
}

@test "Gate A on a PR checks the branch name and the .specify files" {
  body "$T/b.md"
  run "$CORE/scripts/gates/traceability.sh" pr "$T/b.md" main "$S"
  [ "$status" -eq 1 ]
  [[ "$output" == *"expected 'feat/$FID'"* && "$output" == *"missing .specify/specs/$FID/plan.md"* ]]
  agent_commit pass
  run "$CORE/scripts/gates/traceability.sh" pr "$T/b.md" "feat/$FID" "$S"
  [ "$status" -eq 0 ]
}

@test "handover opens a PR with trailers, spec link, Closes and the gate table" {
  agent_commit pass
  git -C "$S" checkout -q main
  run handover --base main
  [ "$status" -eq 0 ]
  [[ "$output" == *"result=pr"* && "$output" == *"pr_url=https://github.com/acme/ping-service/pull/7"* ]]
  git --git-dir="$T/remotes/ping-service.git" rev-parse -q --verify "refs/heads/feat/$FID"
  grep -q "^Feature-ID: $FID$" "$GH_BODIES"
  grep -q "^Hub-Spec-SHA: $SHA$" "$GH_BODIES"
  grep -q "^Closes #12$" "$GH_BODIES"
  grep -q "blob/$SHA/specs/$FID/spec.md" "$GH_BODIES"
  grep -q '| `pytest -q` | 0 |' "$GH_BODIES"
}

@test "handover reuses an open PR instead of opening a second one" {
  agent_commit pass
  export GH_OPEN_PR=https://github.com/acme/ping-service/pull/3
  run handover --base main
  [ "$status" -eq 0 ]
  [[ "$output" == *"pr_url=https://github.com/acme/ping-service/pull/3"* ]]
  ! grep -q "pr create" "$GH_LOG"
}

@test "handover posts BLOCKED.md and labels needs-human, without a PR" {
  agent_commit blocked
  run handover --base main
  [ "$status" -eq 0 ]
  [[ "$output" == *"result=blocked"* ]]
  grep -q "which port" "$GH_BODIES"
  grep -q "issue edit 12 --add-label needs-human" "$GH_LOG"
  ! grep -q "pr create" "$GH_LOG"
}

@test "handover refuses a PR when the last gate attempt failed" {
  agent_commit fail
  run handover --base main
  [ "$status" -eq 1 ]
  [[ "$output" == *"result=gates-red"* ]]
  grep -q "needs-human" "$GH_LOG"
  ! grep -q "pr create" "$GH_LOG"
}

@test "handover flags a run that left no commit" {
  run handover --base main
  [ "$status" -eq 1 ]
  [[ "$output" == *"result=no-commit"* ]]
  grep -q "needs-human" "$GH_LOG"
}

@test "spoke template passes setup command and factory repo; dispatch guards runner and dedupes" {
  f="$CORE/templates/service-spoke/.github/workflows/agent-dispatch.yml"
  grep -q 'setup_command: ${{ vars.FACTORY_SETUP_COMMAND }}' "$f"
  grep -q 'factory_repo: {{ORG}}/sdd-factory-core' "$f"
  w="$CORE/.github/workflows/dispatch-agent.yml"
  grep -q "unsupported runner" "$w"
  grep -q "group: dispatch-agent-" "$w"
  grep -q "scripts/gates/traceability.sh issue" "$w"
  grep -q "scripts/agent-handover.sh" "$w"
}
