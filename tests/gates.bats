#!/usr/bin/env bats
# SF-010: Gate B (test-tamper.sh), Gate C (contract-conformance.sh) and the CLI gates re-run.

FID=000-factory-smoke-test

setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  T="$BATS_TEST_TMPDIR"
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=t@example.com
  export GIT_CONFIG_GLOBAL="$T/gitconfig"
  : > "$GIT_CONFIG_GLOBAL"
  unset GITHUB_ACTIONS
  R="$T/spoke"
  mkdir -p "$R/tests" "$R/.specify/memory" "$R/.specify/specs/$FID"
  cat > "$R/tests/test_app.py" <<'EOF'
def test_one():
    assert 1 == 1
    assert 2 == 2
EOF
  printf '[tool.coverage.report]\nfail_under = 85\n' > "$R/pyproject.toml"
  printf '# Plan\n\n## Authorized test changes\n_None. List any existing test a human has approved changing, with the reason._\n\n## Risks\n' \
    > "$R/.specify/specs/$FID/plan.md"
  git -C "$R" init -q -b main && git -C "$R" add -A && git -C "$R" commit -q -m base
  BASE="$(git -C "$R" rev-parse HEAD)"
}

change() { git -C "$R" add -A && git -C "$R" commit -q -m change; HEAD="$(git -C "$R" rev-parse HEAD)"; }
tamper() { "$CORE/scripts/gates/test-tamper.sh" "$BASE" "$HEAD" --repo "$R" --feature-id "$FID" "$@"; }

@test "Gate B passes new tests and stronger tests" {
  printf 'def test_two():\n    assert True\n' > "$R/tests/test_new.py"
  printf '    assert 3 == 3\n' >> "$R/tests/test_app.py"
  change
  run tamper
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS Gate B"* ]]
}

@test "Gate B fails on a dropped assertion, a skip marker, a deleted test and a lowered threshold" {
  printf 'import pytest\n\n@pytest.mark.skip\ndef test_one():\n    assert 1 == 1\n' > "$R/tests/test_app.py"
  change
  run tamper
  [ "$status" -eq 1 ]
  [[ "$output" == *"assertions dropped from 2 to 1"* && "$output" == *"skip/only markers rose from 0 to 1"* ]]
  git -C "$R" rm -q tests/test_app.py; sed -i 's/85/70/' "$R/pyproject.toml"; change
  run tamper
  [ "$status" -eq 1 ]
  [[ "$output" == *"existing test file deleted"* && "$output" == *"coverage threshold lowered from 85 to 70"* ]]
}

@test "Gate B catches TypeScript .only and fewer expect calls" {
  printf 'it("a", () => { expect(1).toBe(1); expect(2).toBe(2); });\n' > "$R/tests/app.test.ts"; change; BASE="$HEAD"
  printf 'it.only("a", () => { expect(1).toBe(1); });\n' > "$R/tests/app.test.ts"; change
  run tamper
  [ "$status" -eq 1 ]
  [[ "$output" == *"app.test.ts: assertions dropped from 2 to 1"* && "$output" == *"markers rose from 0 to 1"* ]]
}

@test "Gate B bypass needs both the label and a real plan.md entry" {
  sed -i '/assert 2 == 2/d' "$R/tests/test_app.py"; change
  run tamper --allow-label
  [ "$status" -eq 1 ]
  sed -i 's/^_None.*/- tests\/test_app.py: drop duplicate assertion (approved in review)/' "$R/.specify/specs/$FID/plan.md"; change
  run tamper
  [ "$status" -eq 1 ]
  run tamper --allow-label
  [ "$status" -eq 0 ]
  [[ "$output" == *"NOTE tests/test_app.py"* && "$output" == *"authorized"* ]]
}

# Gate C fixtures: a hub contract and a fake service whose OpenAPI the export command prints.
hub_contract() {
  H="$T/hub"
  mkdir -p "$H/specs/$FID/contracts"
  cat > "$H/specs/$FID/contracts/ping.openapi.yaml" <<'EOF'
openapi: 3.1.0
info: {title: ping, version: 1.0.0}
paths:
  /v1/factory-ping:
    get:
      responses:
        "200":
          description: up
          content:
            application/json:
              schema: {$ref: "#/components/schemas/FactoryPing"}
        "405": {description: Method not allowed}
components:
  schemas:
    FactoryPing:
      type: object
      additionalProperties: false
      required: [status, service]
      properties:
        status: {type: string, const: ok}
        service: {type: string, const: ping-service}
EOF
}
service_openapi() {  # service_openapi EXTRA_PROPERTY_JSON
  cat > "$R/openapi.json" <<EOF
{"openapi": "3.1.0", "paths": {"/v1/factory-ping": {"get": {"responses": {"200": {"description": "ok",
 "content": {"application/json": {"schema": {"\$ref": "#/components/schemas/FactoryPing"}}}}}}},
 "/health": {"get": {"responses": {"200": {"description": "ok"}}}}},
 "components": {"schemas": {"FactoryPing": {"type": "object", "title": "FactoryPing", "required": ["status", "service"],
 "properties": {"status": {"type": "string", "const": "ok", "title": "Status"},
 "service": {"type": "string", "const": "ping-service", "title": "Service"}$1}}}}}
EOF
  printf '# c\n\n```contract-export\ncat openapi.json\n```\n' > "$R/.specify/memory/constitution.md"
}

@test "Gate C passes a conforming service and warns on an undocumented 405" {
  hub_contract; service_openapi ""
  run "$CORE/scripts/gates/contract-conformance.sh" "$FID" "$T/hub" "$R"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN GET /v1/factory-ping 405"* && "$output" == *"PASS Gate C"* ]]
}

@test "Gate C fails when the service returns a field that is not in the contract" {
  hub_contract; service_openapi ', "uptime": {"type": "integer"}'
  run "$CORE/scripts/gates/contract-conformance.sh" "$FID" "$T/hub" "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"GET /v1/factory-ping 200.uptime: field not in the contract"* ]]
}

@test "Gate C fails on a missing path and on a missing export command" {
  hub_contract; service_openapi ""
  sed -i 's#/v1/factory-ping#/v1/other#' "$R/openapi.json"
  run "$CORE/scripts/gates/contract-conformance.sh" "$FID" "$T/hub" "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"/v1/factory-ping: path missing from the service"* ]]
  printf '# c\n' > "$R/.specify/memory/constitution.md"
  run "$CORE/scripts/gates/contract-conformance.sh" "$FID" "$T/hub" "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"no contract-export command"* ]]
}

evidence() {  # evidence EXIT_FOR_SECOND_GATE
  printf '```cli-gates\ntrue\ntest -f pyproject.toml\n```\n' > "$R/.specify/memory/constitution.md"
  printf '## Agent Execution Evidence\n\n### $ true\n```\n```\nexit: 0\n\n### $ test -f pyproject.toml\n```\n```\nexit: %s\n' "$1" \
    > "$R/.specify/specs/$FID/validation.md"
}

@test "CLI gates re-run passes when CI and evidence agree" {
  evidence 0
  run "$CORE/scripts/gates/rerun-cli-gates.sh" "$FID" "$R"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS all 2 cli-gates"* ]]
}

@test "CLI gates re-run fails on a red gate, stale evidence or missing evidence" {
  evidence 0; rm "$R/pyproject.toml"
  run "$CORE/scripts/gates/rerun-cli-gates.sh" "$FID" "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"test -f pyproject.toml: exit 1 in CI"* ]]
  touch "$R/pyproject.toml"; evidence 1
  run "$CORE/scripts/gates/rerun-cli-gates.sh" "$FID" "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"evidence shows exit 1"* ]]
  rm "$R/.specify/specs/$FID/validation.md"
  run "$CORE/scripts/gates/rerun-cli-gates.sh" "$FID" "$R"
  [ "$status" -eq 1 ]
  [[ "$output" == *"no evidence in validation.md"* ]]
}

@test "spoke PR gate caller passes the setup command; each gate is its own job" {
  grep -q 'setup_command: ${{ vars.FACTORY_SETUP_COMMAND }}' "$CORE/templates/service-spoke/.github/workflows/pr-quality-gate.yml"
  w="$CORE/.github/workflows/verify-spoke-pr.yml"
  for j in gate-a gate-b gate-c cli-gates; do grep -q "^  $j:" "$w"; done
}
