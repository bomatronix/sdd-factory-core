#!/usr/bin/env bats
# SF-011: Gate D blind review (scripts/gates/blind-review.sh, post-review.sh, scripts/lib/review.py).

FID=000-factory-smoke-test

setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  T="$BATS_TEST_TMPDIR"
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=t@example.com
  export GIT_CONFIG_GLOBAL="$T/gitconfig"
  : > "$GIT_CONFIG_GLOBAL"
  unset GITHUB_ACTIONS REVIEWER_CMD REVIEWER_MAX_BYTES
  H="$T/hub"
  mkdir -p "$H/specs/$FID/contracts"
  echo "GLOBAL-RULE: redact email in logs" > "$H/constitution.md"
  printf -- '---\nfeature_id: %s\n---\n## Acceptance criteria\n1. GET /v1/factory-ping returns ok\n' "$FID" > "$H/specs/$FID/spec.md"
  echo "openapi: 3.1.0 # CONTRACT-MARK" > "$H/specs/$FID/contracts/factory-ping.openapi.yaml"
  S="$T/spoke"
  mkdir -p "$S/.specify/memory" "$S/.specify/specs/$FID"
  echo "LOCAL-RULE: FastAPI only" > "$S/.specify/memory/constitution.md"
  echo "PLAN-MARK" > "$S/.specify/specs/$FID/plan.md"
  echo "VALIDATION-MARK" > "$S/.specify/specs/$FID/validation.md"
  echo "x = 1" > "$S/app.py"
  git -C "$S" init -q -b main && git -C "$S" add -A && git -C "$S" commit -q -m base
  BASE="$(git -C "$S" rev-parse HEAD)"
  echo "y = 2  # DIFF-MARK" >> "$S/app.py"
  # Things the reviewer must never see: agent prompt, transcript, issue/PR conversation.
  echo "AGENT-PROMPT-SECRET" > "$S/.factory-prompt.md"
  mkdir -p "$S/.claude" && echo "TRANSCRIPT-SECRET" > "$S/.claude/transcript.jsonl"
  git -C "$S" add app.py && git -C "$S" commit -q -m change
  HEAD="$(git -C "$S" rev-parse HEAD)"
  O="$T/out"
}

gate() { "$CORE/scripts/gates/blind-review.sh" "$FID" "$H" "$S" "$BASE" "$HEAD" --out "$O"; }
# reviewer RESULT_JSON: a fake `claude -p --output-format json` that returns RESULT_JSON as structured_output.
reviewer() {
  printf '%s' "$1" > "$T/result.json"
  export REVIEWER_CMD="cat > $T/seen.md; jq -n --slurpfile r $T/result.json '{type: \"result\", result: \"\", structured_output: \$r[0]}'"
}
APPROVE='{"verdict":"approve","summary":"Implements the ping endpoint.","findings":[],"coverage":[{"criterion":"GET /v1/factory-ping returns ok","met":true,"evidence":"app.py"}]}'
BLOCK='{"verdict":"request_changes","summary":"Adds an undocumented endpoint.","findings":[{"file":"app.py","line":2,"severity":"blocker","rule":"contracts/factory-ping.openapi.yaml","explanation":"GET /debug is not in the contract"}],"coverage":[{"criterion":"GET /v1/factory-ping returns ok","met":true,"evidence":"app.py"}]}'

@test "the assembled input has every source of truth and nothing from the agent run or the conversation" {
  reviewer "$APPROVE"
  run gate
  [ "$status" -eq 0 ]
  for m in GLOBAL-RULE LOCAL-RULE "GET /v1/factory-ping" CONTRACT-MARK PLAN-MARK VALIDATION-MARK DIFF-MARK "You are a code reviewer"; do
    grep -q "$m" "$O/input.md" || { echo "missing $m"; false; }
  done
  ! grep -q -e AGENT-PROMPT-SECRET -e TRANSCRIPT-SECRET "$O/input.md"
  cmp -s "$O/input.md" "$T/seen.md"
}

@test "a clean PR passes and the review shows criteria coverage" {
  reviewer "$APPROVE"
  run gate
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS Gate D"* ]]
  [ "$(cat "$O/outcome")" = pass ]
  grep -q '| GET /v1/factory-ping returns ok | yes | app.py |' "$O/review.md"
  [ "$(jq length "$O/comments.json")" -eq 0 ]
}

@test "a blocker finding fails the gate and becomes an inline comment citing the contract" {
  reviewer "$BLOCK"
  run gate
  [ "$status" -eq 1 ]
  [ "$(cat "$O/outcome")" = fail ]
  jq -e '.[0].path == "app.py" and .[0].line == 2 and (.[0].body | contains("contracts/factory-ping.openapi.yaml"))' "$O/comments.json"
  grep -q '| blocker | `app.py:2` |' "$O/review.md"
}

@test "invalid output is retried once" {
  printf '%s' "$APPROVE" > "$T/good.json"
  export REVIEWER_CMD="if [ -f $T/once ]; then cat $T/good.json; else touch $T/once; echo 'Sure! Here is my review.'; fi"
  run gate
  [ "$status" -eq 0 ]
  [ -f "$O/raw-1.json" ] && [ -f "$O/raw-2.json" ]
}

@test "invalid output twice fails with reviewer output invalid" {
  export REVIEWER_CMD="echo '{\"verdict\": \"maybe\"}'"
  run gate
  [ "$status" -eq 4 ]
  [[ "$output" == *"reviewer output invalid"* ]]
  [ "$(cat "$O/outcome")" = invalid ]
  grep -q 'Diagnostics (last attempt)' "$O/review.md"
  grep -q "'maybe' is not one of" "$O/review.md"
}

@test "an input over the size limit is not sent and asks for a human review" {
  export REVIEWER_MAX_BYTES=100 REVIEWER_CMD="touch $T/called"
  run gate
  [ "$status" -eq 0 ]
  [[ "$output" == *"too large for review"* ]]
  [ "$(cat "$O/outcome")" = too-large ]
  [ ! -f "$T/called" ] && [ ! -f "$O/input.md" ]
}

@test "an empty diff passes without calling the reviewer" {
  export REVIEWER_CMD="touch $T/called"
  run "$CORE/scripts/gates/blind-review.sh" "$FID" "$H" "$S" "$HEAD" "$HEAD" --out "$O"
  [ "$status" -eq 0 ]
  [ "$(cat "$O/outcome")" = empty ]
  [ ! -f "$T/called" ]
}

@test "the schema handed to claude has no draft 2020-12 meta-schema key" {
  grep -q "del(.\"\$schema\", .\"\$id\")" "$CORE/scripts/gates/blind-review.sh"
}

@test "parse explains a claude error envelope" {
  echo '{"type":"result","subtype":"error_max_turns","is_error":true,"result":"","num_turns":1}' > "$T/raw.json"
  run python3 -I "$CORE/scripts/lib/review.py" parse "$T/raw.json" "$T/review.json"
  [ "$status" -eq 1 ]
  [[ "$output" == *"subtype=error_max_turns"* && "$output" == *"is_error=True"* ]]
}

@test "parse accepts a fenced JSON block inside the result text" {
  jq -n --arg r "Here it is:
\`\`\`json
$APPROVE
\`\`\`" '{type: "result", result: $r}' > "$T/raw.json"
  run python3 -I "$CORE/scripts/lib/review.py" parse "$T/raw.json" "$T/review.json"
  [ "$status" -eq 0 ]
  jq -e '.verdict == "approve"' "$T/review.json"
}

@test "post-review falls back to the summary alone when GitHub refuses the inline comments" {
  reviewer "$BLOCK"
  gate || true
  mkdir -p "$T/bin"
  cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
in="$(cat)"; jq -c . <<<"$in" >> "$T/posted.jsonl"
[[ "$(jq '.comments | length' <<<"$in")" -eq 0 ]] || { echo "Line could not be resolved" >&2; exit 1; }
EOF
  chmod +x "$T/bin/gh"
  PATH="$T/bin:$PATH" T="$T" run "$CORE/scripts/gates/post-review.sh" acme/ping-service 2 "$HEAD" "$O"
  [ "$status" -eq 0 ]
  [[ "$output" == *"without inline comments"* ]]
  [ "$(wc -l < "$T/posted.jsonl")" -eq 2 ]
  tail -n1 "$T/posted.jsonl" | jq -e '.event == "COMMENT" and (.body | contains("Gate D blind review"))'
}

@test "verify-spoke-pr runs Gate D after A to C and Gate E counts it" {
  w="$CORE/.github/workflows/verify-spoke-pr.yml"
  grep -q 'name: Gate D blind review' "$w"
  grep -q 'needs: \[context, gate-a, gate-b, gate-c\]' "$w"
  grep -q 'needs: \[context, gate-a, gate-b, gate-c, gate-d, cli-gates\]' "$w"
  grep -q 'reviewer_model: ${{ vars.REVIEWER_MODEL }}' "$CORE/templates/service-spoke/.github/workflows/pr-quality-gate.yml"
}
