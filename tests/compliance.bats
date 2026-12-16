#!/usr/bin/env bats
# SF-004: check-factory-compliance.sh against good and deliberately broken hubs and spokes.

setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  LINT="$CORE/scripts/check-factory-compliance.sh"
  HUB="$BATS_TEST_TMPDIR/hub"
  SPOKE="$BATS_TEST_TMPDIR/spoke"
  "$CORE/tests/helpers/stamp.sh" hub "$HUB" demo acme v1.0.0
  "$CORE/tests/helpers/stamp.sh" spoke "$SPOKE" demo acme v1.0.0 ping-service
}

# Assert the linter exits 1 and names the failing check.
expect_fail() {
  run "$LINT" "$1"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL $2"* ]] || { echo "$output"; false; }
}

@test "freshly stamped hub is compliant" {
  run "$LINT" "$HUB"
  [ "$status" -eq 0 ]
  [[ "$output" == *"OK: compliant"* ]]
}

@test "freshly stamped spoke is compliant" {
  run "$LINT" "$SPOKE"
  [ "$status" -eq 0 ]
}

@test "hub with a valid feature spec is compliant" {
  cp -r "$CORE/tests/fixtures/frontmatter/valid/001-user-billing-flow" "$HUB/specs/"
  run "$LINT" "$HUB"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS spec-frontmatter"*"specs/001-user-billing-flow/spec.md"* ]]
}

@test "AGENTS.md over 16 KiB fails router-size" {
  head -c 17000 /dev/zero | tr '\0' 'x' >> "$HUB/AGENTS.md"
  expect_fail "$HUB" router-size
}

@test "missing CLAUDE.md fails layout" {
  rm "$HUB/CLAUDE.md"
  expect_fail "$HUB" "layout"
}

@test "fat CLAUDE.md fails pointer-thin" {
  head -c 600 /dev/zero | tr '\0' 'x' >> "$SPOKE/CLAUDE.md"
  expect_fail "$SPOKE" pointer-thin
}

@test "pointer that does not mention AGENTS.md fails pointer-thin" {
  echo "Be helpful." > "$HUB/.github/copilot-instructions.md"
  expect_fail "$HUB" pointer-thin
}

@test "missing .factory-version fails layout" {
  rm "$SPOKE/.factory-version"
  expect_fail "$SPOKE" layout
}

@test "malformed .factory-version fails factory-version" {
  echo "1.0" > "$HUB/.factory-version"
  expect_fail "$HUB" factory-version
}

@test "workflow ref drifting from .factory-version fails workflow-pin" {
  echo "v1.1.0" > "$HUB/.factory-version"
  expect_fail "$HUB" workflow-pin
}

@test "--factory-version mismatch fails factory-version" {
  run "$LINT" "$HUB" --factory-version v2.0.0
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL factory-version"*"expected v2.0.0"* ]]
}

@test "invalid spec frontmatter fails spec-frontmatter" {
  cp -r "$CORE/tests/fixtures/frontmatter/invalid/902-bad-status" "$HUB/specs/"
  expect_fail "$HUB" spec-frontmatter
}

@test "missing global constitution heading fails constitution-headings" {
  sed -i.bak '/^## PII and Logging$/d' "$HUB/constitution.md"
  expect_fail "$HUB" constitution-headings
}

@test "missing local constitution heading fails constitution-headings" {
  sed -i.bak '/^## Forbidden Patterns$/d' "$SPOKE/.specify/memory/constitution.md"
  expect_fail "$SPOKE" constitution-headings
}

@test "missing required directory fails layout" {
  rm -r "$HUB/docs/decisions"
  expect_fail "$HUB" layout
}

@test "non-executable hub script fails scripts-exec" {
  chmod -x "$HUB/scripts/sync-workspace.sh"
  expect_fail "$HUB" scripts-exec
}

@test "empty cli-gates block fails cli-gates-block" {
  python3 -I - "$SPOKE/.specify/memory/constitution.md" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
open(p, "w").write(re.sub(r"```cli-gates\n.*?\n```", "```cli-gates\n```", s, flags=re.S))
PY
  expect_fail "$SPOKE" cli-gates-block
}

@test "leftover placeholder fails placeholders" {
  echo "Owner: {{TEAM_NAME}}" >> "$HUB/README.md"
  expect_fail "$HUB" placeholders
}

@test "--json reports failures as JSON" {
  rm "$HUB/CLAUDE.md"
  run "$LINT" "$HUB" --json
  [ "$status" -eq 1 ]
  echo "$output" | python3 -I -c 'import json,sys; d=json.load(sys.stdin); assert d["tier"]=="hub" and d["failures"]>=1'
}

@test "undetectable tier exits 2" {
  run "$LINT" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 2 ]
}

@test "unknown option exits 2" {
  run "$LINT" "$HUB" --bogus
  [ "$status" -eq 2 ]
}

@test "runs in under 10 seconds on a hub with 50 specs" {
  for i in $(seq -w 100 149); do
    d="$HUB/specs/$i-feature-$i"; mkdir -p "$d"
    sed "s/001-user-billing-flow/$i-feature-$i/" \
      "$CORE/tests/fixtures/frontmatter/valid/001-user-billing-flow/spec.md" > "$d/spec.md"
  done
  start=$SECONDS
  run "$LINT" "$HUB"
  [ "$status" -eq 0 ]
  [ $((SECONDS - start)) -lt 10 ]
}
