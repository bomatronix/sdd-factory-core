#!/usr/bin/env bats
# SF-001: schemas, fixtures and the factory's own specs.

setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  LINT_PY="$CORE/scripts/lib/factory_lint.py"
  SCHEMA="$CORE/schemas/spec-frontmatter.schema.json"
}

@test "valid frontmatter fixtures pass" {
  run python3 -I "$LINT_PY" frontmatter "$SCHEMA" "$CORE"/tests/fixtures/frontmatter/valid/*/spec.md
  [ "$status" -eq 0 ]
}

@test "every invalid frontmatter fixture fails on its own" {
  for f in "$CORE"/tests/fixtures/frontmatter/invalid/*/spec.md; do
    run python3 -I "$LINT_PY" frontmatter "$SCHEMA" "$f"
    [ "$status" -eq 1 ] || { echo "unexpected pass: $f"; false; }
  done
}

@test "the factory's own specs validate against the schema" {
  run python3 -I "$LINT_PY" frontmatter "$SCHEMA" "$CORE"/specs/*/spec.md
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "hub template's spec template validates" {
  run python3 -I "$LINT_PY" frontmatter "$SCHEMA" "$CORE/templates/product-home/specs/_template/spec.md"
  [ "$status" -eq 0 ]
}

@test "dispatch event schema accepts a sample and rejects a bad event type" {
  run python3 -I - "$CORE/schemas/dispatch-event.schema.json" <<'PY'
import json, sys, jsonschema
v = jsonschema.Draft202012Validator(json.load(open(sys.argv[1])))
ok = {"event_type": "spoke-pr-merged", "client_payload": {"feature_id": "001-user-billing-flow",
      "repo": "acme/billing-service", "pr_number": 7, "pr_url": "https://github.com/acme/billing-service/pull/7",
      "hub_spec_sha": "0123456789abcdef0123456789abcdef01234567"}}
assert not list(v.iter_errors(ok))
bad = dict(ok, event_type="spoke-pr-closed")
assert list(v.iter_errors(bad))
PY
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "trailer regexes match a sample PR body" {
  source "$CORE/schemas/patterns.env"
  body=$'Some text\nFeature-ID: 001-user-billing-flow\nHub-Spec-SHA: 0123456789abcdef0123456789abcdef01234567\n'
  grep -qE "$FEATURE_ID_TRAILER_RE" <<<"$body"
  grep -qE "$HUB_SHA_TRAILER_RE" <<<"$body"
  ! grep -qE "$HUB_SHA_TRAILER_RE" <<<"Hub-Spec-SHA: abc123"
}

@test "patterns.env FEATURE_ID_RE matches the JSON Schema pattern" {
  source "$CORE/schemas/patterns.env"
  schema_re="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["properties"]["feature_id"]["pattern"])' "$SCHEMA")"
  [ "$schema_re" = "^${FEATURE_ID_RE}\$" ]
}
