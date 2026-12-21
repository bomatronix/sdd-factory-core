#!/usr/bin/env bats
# SF-005 and SF-006: the skills' helper scripts and the skill files themselves.

load helpers/workspace

setup() { common_setup; }

@test "new-spec creates a draft spec folder that passes the linter" {
  make_hub
  run bash -c "cd '$HUB' && .agents/skills/draft-cross-repo-spec/scripts/new-spec.sh 001-user-billing-flow 'User billing flow'"
  [ "$status" -eq 0 ]
  grep -q '^feature_id: 001-user-billing-flow$' "$HUB/specs/001-user-billing-flow/spec.md"
  grep -q '^# 001 User billing flow$' "$HUB/specs/001-user-billing-flow/spec.md"
  [ -d "$HUB/specs/001-user-billing-flow/contracts" ]
  run "$CORE/scripts/check-factory-compliance.sh" "$HUB"
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  run bash -c "cd '$HUB' && .agents/skills/draft-cross-repo-spec/scripts/new-spec.sh 001-user-billing-flow 'Again'"
  [ "$status" -eq 2 ]
}

@test "decompose refuses a draft spec, a dirty tree and unpushed commits" {
  make_hub; fake_gh
  add_spec 001-ping draft "ping-service" ""
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 001-ping"
  [ "$status" -eq 2 ] && [[ "$output" == *"status is 'draft'"* ]]
  sed -i 's/^status: draft/status: ready-for-issues/' "$HUB/specs/001-ping/spec.md"
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 001-ping"
  [ "$status" -eq 2 ] && [[ "$output" == *"dirty"* ]]
  git -C "$HUB" commit -q -am approve
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 001-ping"
  [ "$status" -eq 2 ] && [[ "$output" == *"not pushed"* ]]
  [ ! -s "$GH_BODIES" ]
}

@test "decompose with an unmet dependency opens blocked-dependency issues with both trailers and SHA links" {
  make_hub; fake_gh
  add_spec 001-base implemented "ping-service" ""
  add_spec 002-other ready-for-issues "ping-service" ""
  add_spec 003-ping ready-for-issues "ping-service, pong-service" "001-base, 002-other"
  sha="$(git -C "$HUB" rev-parse HEAD)"
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 003-ping"
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(grep -c '^Feature-ID: 003-ping$' "$GH_BODIES")" -eq 2 ]
  [ "$(grep -c "^Hub-Spec-SHA: $sha\$" "$GH_BODIES")" -eq 2 ]
  grep -q "blob/$sha/specs/003-ping/spec.md" "$GH_BODIES"
  grep -q "tree/$sha/specs/003-ping/contracts" "$GH_BODIES"
  grep -q '002-other(ready-for-issues)' "$GH_BODIES"
  [ "$(grep -c -- '--label blocked-dependency' "$GH_LOG")" -eq 2 ]
  grep -q -- '-R acme/ping-service' "$GH_LOG" && grep -q -- '-R acme/pong-service' "$GH_LOG"
  grep -q '^status: in-progress$' "$HUB/specs/003-ping/spec.md"
  [ "$(git -C "$HUB" rev-parse HEAD)" = "$(git -C "$HUB" rev-parse '@{u}')" ]   # status change pushed
}

@test "decompose labels agent-ready when dependencies are implemented, and never duplicates" {
  make_hub; fake_gh
  add_spec 001-base implemented "ping-service" ""
  add_spec 002-ping ready-for-issues "ping-service" "001-base"
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 002-ping"
  [ "$status" -eq 0 ]
  grep -q -- '--label agent-ready' "$GH_LOG"
  # Second run (status now in-progress is refused, so simulate a re-run on a re-approved spec).
  sed -i 's/^status: in-progress/status: ready-for-issues/' "$HUB/specs/002-ping/spec.md"
  git -C "$HUB" commit -q -am reapprove && git -C "$HUB" push -q
  : > "$GH_BODIES"; export GH_EXISTING=17
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 002-ping"
  [ "$status" -eq 0 ] && [[ "$output" == *"#17 already exists"* ]]
  [ ! -s "$GH_BODIES" ]
}

@test "decompose --dry-run prints the plan and changes nothing" {
  make_hub; fake_gh
  add_spec 001-ping verified "ping-service" ""
  before="$(git -C "$HUB" rev-parse HEAD)"
  run bash -c "cd '$HUB' && .agents/skills/decompose-to-issues/scripts/decompose.sh 001-ping --dry-run"
  [ "$status" -eq 0 ] && [[ "$output" == *"Feature-ID: 001-ping"* ]]
  [ ! -s "$GH_LOG" ]
  [ "$(git -C "$HUB" rev-parse HEAD)" = "$before" ]
}

@test "start-feature and run-gates record exact evidence, exit codes and attempts" {
  make_spoke ping-service
  w="$T/work-ping-service"
  cat >> "$w/.specify/memory/constitution.md" <<'EOF'
EOF
  python3 - "$w/.specify/memory/constitution.md" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
s = re.sub(r"```cli-gates\n.*?```", "```cli-gates\necho gate-one-ok\nsh -c 'echo boom >&2; exit 3'\n```", s, flags=re.S)
open(p, "w").write(s)
PY
  sha=0123456789abcdef0123456789abcdef01234567
  run bash -c "cd '$w' && .agents/skills/implement-sdd-issue/scripts/start-feature.sh 000-factory-smoke-test $sha"
  [ "$status" -eq 0 ]
  grep -q "^Hub-Spec-SHA: $sha$" "$w/.specify/specs/000-factory-smoke-test/plan.md"
  run bash -c "cd '$w' && .agents/skills/implement-sdd-issue/scripts/run-gates.sh 000-factory-smoke-test"
  [ "$status" -eq 1 ] && [[ "$output" == *"attempt=1 failed=1 total=2"* ]]
  v="$w/.specify/specs/000-factory-smoke-test/validation.md"
  grep -q '^### \$ echo gate-one-ok$' "$v" && grep -q '^gate-one-ok$' "$v" && grep -q '^exit: 0$' "$v"
  grep -q '^boom$' "$v" && grep -q '^exit: 3$' "$v"
  run bash -c "cd '$w' && .agents/skills/implement-sdd-issue/scripts/run-gates.sh 000-factory-smoke-test"
  [[ "$output" == *"attempt=2"* ]]
  [ "$(grep -c '^## Agent Execution Evidence' "$v")" -eq 1 ]   # replaced, not appended
  [ "$(grep -cE '^\| [0-9]+ \|' "$w/.specify/specs/000-factory-smoke-test/tasks.md")" -eq 2 ]
}

@test "skills are vendor-neutral, have frontmatter, and implement-sdd-issue stays under 8 KiB" {
  for f in "$CORE"/skills/*/SKILL.md; do
    head -1 "$f" | grep -q '^---$'
    grep -q '^name: ' "$f" && grep -q '^description: ' "$f"
    ! grep -nE 'Claude Code|Codex|OpenCode|Cursor|Devin|Bash tool|Edit tool|Read tool|Write tool' "$f" || { echo "$f"; false; }
  done
  [ "$(wc -c < "$CORE/skills/implement-sdd-issue/SKILL.md")" -lt 8192 ]
}
