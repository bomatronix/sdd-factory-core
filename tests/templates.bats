#!/usr/bin/env bats
# SF-002 and SF-003: template invariants.

setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  LINT_PY="$CORE/scripts/lib/factory_lint.py"
  LAYOUT="$CORE/schemas/tier-layout.yaml"
}

@test "routers are under 16 KiB" {
  for t in product-home service-spoke; do
    [ "$(wc -c < "$CORE/templates/$t/AGENTS.md")" -lt 16384 ]
  done
}

@test "pointer files are under 512 bytes and point at AGENTS.md" {
  for f in "$CORE"/templates/*/CLAUDE.md "$CORE"/templates/*/.github/copilot-instructions.md; do
    [ "$(wc -c < "$f")" -lt 512 ]
    grep -q 'AGENTS.md' "$f"
  done
  grep -qx '@AGENTS.md' "$CORE/templates/product-home/CLAUDE.md"
}

@test "routers state global-before-local precedence" {
  grep -q 'constitution.md' "$CORE/templates/product-home/AGENTS.md"
  grep -q 'Global constitution' "$CORE/templates/service-spoke/AGENTS.md"
  grep -q 'Local constitution' "$CORE/templates/service-spoke/AGENTS.md"
}

@test "product-home uses only the documented placeholders" {
  run bash -c "grep -rhoE '\{\{[A-Z_]+\}\}' '$CORE/templates/product-home' | sort -u | tr '\n' ' '"
  [ "$output" = "{{FACTORY_VERSION}} {{ORG}} {{PRODUCT_NAME}} " ]
}

@test "service-spoke uses only the documented placeholders" {
  run bash -c "grep -rhoE '\{\{[A-Z_]+\}\}' '$CORE/templates/service-spoke' | sort -u | tr '\n' ' '"
  [ "$output" = "{{FACTORY_VERSION}} {{ORG}} {{PRODUCT_NAME}} {{SERVICE_NAME}} " ]
}

@test "every product-home file is declared in tier-layout.yaml" {
  run python3 -I "$LINT_PY" coverage "$LAYOUT" hub "$CORE/templates/product-home"
  [ "$status" -eq 0 ] || { echo "$output" | grep FAIL; false; }
}

@test "every service-spoke file is declared in tier-layout.yaml" {
  run python3 -I "$LINT_PY" coverage "$LAYOUT" spoke "$CORE/templates/service-spoke"
  [ "$status" -eq 0 ] || { echo "$output" | grep FAIL; false; }
}

@test "stamped spoke gets the whole implement-sdd-issue skill in both skill folders" {
  d="$BATS_TEST_TMPDIR/spoke"
  "$CORE/tests/helpers/stamp.sh" spoke "$d" demo acme v1.0.0 ping-service
  diff -r "$CORE/skills/implement-sdd-issue" "$d/.agents/skills/implement-sdd-issue"
  diff -r "$CORE/skills/implement-sdd-issue" "$d/.claude/skills/implement-sdd-issue"
}

@test "cli-gates extraction prints only the commands" {
  f="$BATS_TEST_TMPDIR/c.md"
  printf '# x\n```cli-gates\nruff check .\n\npytest -q\n```\nafter\n' > "$f"
  run "$CORE/scripts/lib/extract-cli-gates.sh" "$f"
  [ "$status" -eq 0 ]
  [ "$output" = $'ruff check .\npytest -q' ]
}

@test "all shell scripts are executable" {
  while IFS= read -r f; do
    [ -x "$f" ] || { echo "not executable: $f"; false; }
  done < <(find "$CORE/scripts" "$CORE/templates" "$CORE/tests/helpers" -name '*.sh')
}
