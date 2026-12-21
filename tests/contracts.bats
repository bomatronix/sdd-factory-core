#!/usr/bin/env bats
# SF-008: scripts/verify-contracts.sh (contract lint + lock). Redocly is stubbed; real lint runs in CI.

setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  T="$BATS_TEST_TMPDIR"
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=t@example.com
  export GIT_CONFIG_GLOBAL="$T/gitconfig"
  : > "$GIT_CONFIG_GLOBAL"
  unset GITHUB_ACTIONS
  HUB="$T/hub"
  mkdir -p "$HUB/specs/_template/contracts" "$HUB/specs/001-ping/contracts"
  touch "$HUB/specs/_template/contracts/.gitkeep"
  spec_status draft
  cat > "$HUB/specs/001-ping/contracts/ping.openapi.yaml" <<'EOF'
openapi: 3.1.0
info: {title: ping, version: 1.0.0}
paths: {}
EOF
  git -C "$HUB" init -q -b main
  git -C "$HUB" add -A && git -C "$HUB" commit -q -m init
  # Stub redocly: logs its args, fails when a file contains BROKEN.
  mkdir -p "$T/bin"
  cat > "$T/bin/redocly" <<EOF
#!/usr/bin/env bash
echo "\$@" >> "$T/redocly.log"
for a in "\$@"; do [[ -f "\$a" ]] && grep -q BROKEN "\$a" && exit 1; done
exit 0
EOF
  chmod +x "$T/bin/redocly"
  export REDOCLY_CMD="$T/bin/redocly lint"
}

spec_status() {
  printf -- '---\nfeature_id: 001-ping\nstatus: %s\naffected_repos: [ping-service]\ndepends_on: []\nmax_agent_minutes: 30\nmax_ci_retries: 2\n---\n# Ping\n' "$1" \
    > "$HUB/specs/001-ping/spec.md"
}

commit() { git -C "$HUB" add -A && git -C "$HUB" commit -q -m "$1"; }

@test "hub with no contracts passes and says there is nothing to lint" {
  rm -rf "$HUB/specs/001-ping/contracts"
  run "$CORE/scripts/verify-contracts.sh" "$HUB"
  [ "$status" -eq 0 ]
  [[ "$output" == *"nothing to lint"* ]]
}

@test "valid OpenAPI contract passes and skips the template folder" {
  run "$CORE/scripts/verify-contracts.sh" "$HUB"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS openapi 1 file(s)"* ]]
  grep -q "specs/001-ping/contracts/ping.openapi.yaml" "$T/redocly.log"
  ! grep -q "_template" "$T/redocly.log"
}

@test "redocly errors fail the run" {
  echo "# BROKEN" >> "$HUB/specs/001-ping/contracts/ping.openapi.yaml"
  run "$CORE/scripts/verify-contracts.sh" "$HUB"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL openapi"* ]]
}

@test "JSON Schema files are meta-validated" {
  cat > "$HUB/specs/001-ping/contracts/event.schema.json" <<'EOF'
{"$schema": "https://json-schema.org/draft/2020-12/schema", "type": "object"}
EOF
  run "$CORE/scripts/verify-contracts.sh" "$HUB"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS jsonschema specs/001-ping/contracts/event.schema.json"* ]]
  cat > "$HUB/specs/001-ping/contracts/event.schema.json" <<'EOF'
{"$schema": "https://json-schema.org/draft/2020-12/schema", "type": "objekt"}
EOF
  run "$CORE/scripts/verify-contracts.sh" "$HUB"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL specs/001-ping/contracts/event.schema.json: invalid JSON Schema"* ]]
}

@test "an unrecognised contract file fails" {
  echo "hello" > "$HUB/specs/001-ping/contracts/notes.txt"
  run "$CORE/scripts/verify-contracts.sh" "$HUB"
  [ "$status" -eq 1 ]
  [[ "$output" == *"notes.txt: not a recognised contract"* ]]
}

@test "editing a locked contract without moving the spec to draft fails" {
  spec_status ready-for-issues; commit lock
  base="$(git -C "$HUB" rev-parse HEAD)"
  echo "# edit" >> "$HUB/specs/001-ping/contracts/ping.openapi.yaml"; commit edit
  run "$CORE/scripts/verify-contracts.sh" "$HUB" --base "$base"
  [ "$status" -eq 1 ]
  [[ "$output" == *"contract locked"* ]]
}

@test "editing a locked contract passes when the same change moves the spec back to draft" {
  spec_status in-progress; commit lock
  base="$(git -C "$HUB" rev-parse HEAD)"
  echo "# edit" >> "$HUB/specs/001-ping/contracts/ping.openapi.yaml"; spec_status draft; commit reopen
  run "$CORE/scripts/verify-contracts.sh" "$HUB" --base "$base"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS lock specs/001-ping/contracts/ping.openapi.yaml"* ]]
}

@test "draft and verified contracts can change freely" {
  spec_status verified; commit verified
  base="$(git -C "$HUB" rev-parse HEAD)"
  echo "# edit" >> "$HUB/specs/001-ping/contracts/ping.openapi.yaml"; commit edit
  run "$CORE/scripts/verify-contracts.sh" "$HUB" --base "$base"
  [ "$status" -eq 0 ]
}

@test "inside GitHub Actions failures are file annotations" {
  spec_status implemented; commit lock
  base="$(git -C "$HUB" rev-parse HEAD)"
  echo "# edit" >> "$HUB/specs/001-ping/contracts/ping.openapi.yaml"; commit edit
  GITHUB_ACTIONS=true run "$CORE/scripts/verify-contracts.sh" "$HUB" --base "$base"
  [ "$status" -eq 1 ]
  [[ "$output" == *"::error file=specs/001-ping/contracts/ping.openapi.yaml,title=verify-contracts::contract locked"* ]]
}

@test "unknown base ref is a usage error" {
  run "$CORE/scripts/verify-contracts.sh" "$HUB" --base deadbeef
  [ "$status" -eq 2 ]
  [[ "$output" == *"base ref deadbeef not found"* ]]
}

@test "hub template calls the reusable workflow at the pinned version and passes factory_repo" {
  f="$CORE/templates/product-home/.github/workflows/verify-contracts.yml"
  grep -q 'uses: {{ORG}}/sdd-factory-core/.github/workflows/verify-contracts.yml@{{FACTORY_VERSION}}' "$f"
  grep -q 'factory_repo: {{ORG}}/sdd-factory-core' "$f"
}
