#!/usr/bin/env bats
# SF-007: init-product.sh, onboard-service.sh, sync-workspace.sh and run-local-factory.sh.

load helpers/workspace

setup() { common_setup; }

@test "init-product stamps a compliant hub into an empty git clone" {
  git init -q "$T/clone"
  run "$CORE/scripts/init-product.sh" demo --org acme --from-worktree --dest "$T/clone"
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(cat "$T/clone/.factory-version")" = v0.0.0-dev ]
  [ -x "$T/clone/scripts/sync-workspace.sh" ]
  [ -x "$T/clone/.agents/skills/decompose-to-issues/scripts/decompose.sh" ]
  diff -r "$T/clone/.agents/skills" "$T/clone/.claude/skills"
  ! grep -rqE '\{\{[A-Z_]+\}\}' "$T/clone" --exclude-dir=.git
}

@test "init-product refuses a non-empty destination and bad names" {
  mkdir -p "$T/busy" && touch "$T/busy/file"
  run "$CORE/scripts/init-product.sh" demo --from-worktree --dest "$T/busy"
  [ "$status" -eq 2 ] && [[ "$output" == *"not empty"* ]]
  run "$CORE/scripts/init-product.sh" Demo_X --from-worktree --dest "$T/x"
  [ "$status" -eq 2 ]
}

@test "init-product stamps from a git tag with git archive" {
  git clone -q "$CORE" "$T/core"
  git -C "$T/core" tag v9.9.9
  run "$T/core/scripts/init-product.sh" demo --org acme --version v9.9.9 --dest "$T/tagged"
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(cat "$T/tagged/.factory-version")" = v9.9.9 ]
  grep -q '@v9.9.9' "$T/tagged/.github/workflows/verify-contracts.yml"
  run "$T/core/scripts/init-product.sh" demo --version v8.0.0 --dest "$T/missing"
  [ "$status" -eq 2 ] && [[ "$output" == *"not found"* ]]
}

@test "onboard-service keeps existing code and refuses to overwrite template files" {
  mkdir -p "$T/svc" && echo code > "$T/svc/app.py"
  run "$CORE/scripts/onboard-service.sh" "$T/svc" --product demo --org acme --from-worktree
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(cat "$T/svc/app.py")" = code ]
  grep -q 'product-demo-home' "$T/svc/.specify/memory/constitution.md"
  mkdir -p "$T/svc2" && echo mine > "$T/svc2/AGENTS.md"
  run "$CORE/scripts/onboard-service.sh" "$T/svc2" --product demo --from-worktree
  [ "$status" -eq 2 ] && [[ "$output" == *"AGENTS.md"* ]]
  [ "$(cat "$T/svc2/AGENTS.md")" = mine ]
}

@test "sync-workspace clones every service, installs skills, and is a no-op the second time" {
  make_spoke ping-service; make_spoke pong-service; make_hub
  run "$HUB/scripts/sync-workspace.sh"
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  for s in ping-service pong-service; do
    [ -f "$HUB/repos/$s/app.py" ]
    diff -r "$HUB/.agents/skills/implement-sdd-issue" "$HUB/repos/$s/.agents/skills/implement-sdd-issue"
    diff -r "$HUB/.agents/skills/implement-sdd-issue" "$HUB/repos/$s/.claude/skills/implement-sdd-issue"
  done
  run "$HUB/scripts/sync-workspace.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"skills current"* ]] && [[ "$output" != *"cloned"* ]]
  [ -z "$(git -C "$HUB/repos/ping-service" status --porcelain)" ]
  [ -z "$(git -C "$HUB" status --porcelain)" ]   # repos/ is git-ignored
}

@test "sync-workspace skips a spoke with local changes and reports version drift" {
  make_spoke ping-service; make_spoke pong-service; make_hub
  "$HUB/scripts/sync-workspace.sh" >/dev/null
  echo "wip" >> "$HUB/repos/ping-service/app.py"
  echo v0.0.1 > "$HUB/repos/pong-service/.factory-version"
  git -C "$HUB/repos/pong-service" commit -q -am "pin"
  run "$HUB/scripts/sync-workspace.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SKIPPED: uncommitted changes"* ]]
  [[ "$output" == *"DRIFT: spoke pins v0.0.1"* ]]
  grep -q wip "$HUB/repos/ping-service/app.py"
}

@test "run-local-factory rejects unknown agents, drafts and unrelated services" {
  make_spoke ping-service; make_spoke pong-service; make_hub
  "$HUB/scripts/sync-workspace.sh" >/dev/null
  add_spec 000-factory-smoke-test draft ping-service ""
  run "$HUB/scripts/run-local-factory.sh" 000-factory-smoke-test ping-service cursor
  [ "$status" -eq 2 ] && [[ "$output" == *"Supported: claude codex opencode"* ]]
  run "$HUB/scripts/run-local-factory.sh" 000-factory-smoke-test ping-service claude
  [ "$status" -eq 2 ] && [[ "$output" == *"draft"* ]]
  sed -i 's/^status: draft/status: verified/' "$HUB/specs/000-factory-smoke-test/spec.md"
  git -C "$HUB" commit -q -am verify
  run "$HUB/scripts/run-local-factory.sh" 000-factory-smoke-test pong-service claude
  [ "$status" -eq 2 ] && [[ "$output" == *"not in affected_repos"* ]]
}

@test "run-local-factory runs the agent on feat/<id> and reports its commit and evidence" {
  make_spoke ping-service; make_spoke pong-service; make_hub
  "$HUB/scripts/sync-workspace.sh" >/dev/null
  add_spec 000-factory-smoke-test verified ping-service ""
  cat > "$T/fake-agent" <<'EOF'
#!/usr/bin/env bash
# Pretend agent: follows the skill's helper scripts, then commits.
set -e
[ "$FACTORY_MODE" = local ]
printf '\n```cli-gates\ntrue\n```\n' >> .specify/memory/constitution.md
.agents/skills/implement-sdd-issue/scripts/start-feature.sh "$FEATURE_ID" "$HUB_SPEC_SHA" >/dev/null
.agents/skills/implement-sdd-issue/scripts/run-gates.sh "$FEATURE_ID" >/dev/null
git add -A && git commit -q -m "feat: ping" -m "Feature-ID: $FEATURE_ID" -m "Hub-Spec-SHA: $HUB_SPEC_SHA"
EOF
  chmod +x "$T/fake-agent"
  FACTORY_AGENT_CMD="$T/fake-agent" run "$HUB/scripts/run-local-factory.sh" 000-factory-smoke-test ping-service
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(git -C "$HUB/repos/ping-service" branch --show-current)" = feat/000-factory-smoke-test ]
  [[ "$output" == *"Agent Execution Evidence"* ]] && [[ "$output" == *"exit: 0"* ]]
  [[ "$output" == *"1 new commit(s)"* ]]
}

@test "run-local-factory fails when the agent leaves no commit" {
  make_spoke ping-service; make_spoke pong-service; make_hub
  "$HUB/scripts/sync-workspace.sh" >/dev/null
  add_spec 000-factory-smoke-test verified ping-service ""
  FACTORY_AGENT_CMD=true run "$HUB/scripts/run-local-factory.sh" 000-factory-smoke-test ping-service
  [ "$status" -eq 1 ] && [[ "$output" == *"0 new commit(s)"* ]]
}

@test "every M2 script answers --help with exit 0" {
  make_hub
  for s in "$CORE/scripts/init-product.sh" "$CORE/scripts/onboard-service.sh" \
           "$HUB/scripts/sync-workspace.sh" "$HUB/scripts/run-local-factory.sh" \
           "$HUB/.agents/skills/decompose-to-issues/scripts/decompose.sh"; do
    run "$s" --help
    [ "$status" -eq 0 ] && [[ "$output" == *Usage* ]] || { echo "$s: $output"; false; }
  done
}

@test "run-local-factory --dry-run puts the claude prompt right after -p and creates no branch" {
  make_spoke ping-service; make_spoke pong-service; make_hub
  "$HUB/scripts/sync-workspace.sh" >/dev/null
  add_spec 000-factory-smoke-test verified ping-service ""
  mkdir -p "$T/bin" && printf '#!/bin/sh\nexit 0\n' > "$T/bin/claude" && chmod +x "$T/bin/claude"
  PATH="$T/bin:$PATH" run "$HUB/scripts/run-local-factory.sh" 000-factory-smoke-test ping-service claude --dry-run
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [[ "$output" == *"claude -p \<prompt\> --permission-mode acceptEdits"* ]] || { echo "$output"; false; }
  [[ "$output" == *"Would create branch"* ]]
  [ "$(git -C "$HUB/repos/ping-service" branch --show-current)" = main ]
}
