#!/usr/bin/env bats
# SF-012: hub status sync (scripts/sync-status.sh, scripts/lib/sync_status.py) and the Gate E / hub-event wiring.

load helpers/workspace

SHA=0123456789abcdef0123456789abcdef01234567
FID=000-factory-ping
DEP=001-ping-consumer

setup() {
  common_setup
  fake_gh
  # gh api: the open blocked-dependency issue list comes from $GH_ISSUES_<repo> (tab-separated number, feature).
  cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >> "$GH_LOG"
if [[ "$1" == api && "$2" == *"issues?state=open&labels=blocked-dependency"* ]]; then
  repo="${2#repos/}"; repo="${repo%%/issues*}"; var="GH_ISSUES_${repo#*/}"; var="${var//-/_}"
  printf '%b' "${!var:-}"
fi
exit 0
EOF
  chmod +x "$T/bin/gh"
  make_hub
  add_spec "$FID" ready-for-issues "ping-service, pong-service" ""
}

payload() {  # payload REPO PR [reason]
  local extra=""
  [[ -n "${3:-}" ]] && extra=", \"reason\": \"$3\""
  printf '{"feature_id": "%s", "repo": "acme/%s", "pr_number": %s, "pr_url": "https://github.com/acme/%s/pull/%s", "hub_spec_sha": "%s"%s}\n' \
    "$FID" "$1" "$2" "$1" "$2" "$SHA" "$extra" > "$T/payload.json"
}
sync() { "$CORE/scripts/sync-status.sh" "$HUB" "$1" "$T/payload.json" "${@:2}"; }
spec_status() { sed -n 's/^status: //p' "$HUB/specs/$FID/spec.md"; }
remote_spec() { git -C "$T/remotes/product-demo-home.git" show "main:specs/$FID/spec.md"; }

@test "opened moves the spec to in-progress, writes the spoke table and pushes a traceable commit" {
  payload ping-service 7
  run sync spoke-pr-opened
  [ "$status" -eq 0 ]
  [[ "$output" == *"status=in-progress"* ]]
  [ "$(spec_status)" = in-progress ]
  remote_spec | grep -q '^| ping-service | pr-opened | \[#7\](https://github.com/acme/ping-service/pull/7) |'
  msg="$(git -C "$T/remotes/product-demo-home.git" log -1 --format=%B main)"
  [[ "$msg" == *"Feature-ID: $FID"* && "$msg" == *"Hub-Spec-SHA: $SHA"* ]]
  [ "$(git -C "$T/remotes/product-demo-home.git" log -1 --format=%an main)" = "sdd-factory[bot]" ]
}

@test "a re-delivered event changes nothing and makes no commit" {
  payload ping-service 7
  sync spoke-pr-opened >/dev/null
  before="$(git -C "$HUB" rev-parse HEAD)"
  run sync spoke-pr-opened
  [ "$status" -eq 0 ]
  [[ "$output" == *"changed=false"* && "$output" == *"No change"* ]]
  [ "$(git -C "$HUB" rev-parse HEAD)" = "$before" ]
}

@test "the spec is implemented only once every affected repo has merged, and a late opened never undoes a merge" {
  payload ping-service 7
  sync spoke-pr-merged --no-promote >/dev/null
  [ "$(spec_status)" = in-progress ]
  sync spoke-pr-opened --no-promote >/dev/null
  grep -q '^| ping-service | merged |' "$HUB/specs/$FID/spec.md"
  payload pong-service 3
  run sync spoke-pr-merged --no-promote
  [ "$status" -eq 0 ]
  [[ "$output" == *"status=implemented"* && "$output" == *"implemented=true"* ]]
  remote_spec | grep -q '^status: implemented'
  [ "$(grep -c 'factory:spoke-status:start' "$HUB/specs/$FID/spec.md")" -eq 1 ]
}

@test "escalated sets needs-human" {
  payload ping-service 7 "3 failed pr-quality-gate runs (max_ci_retries 3)"
  run sync spoke-escalated
  [ "$status" -eq 0 ]
  [ "$(spec_status)" = needs-human ]
  grep -q '^| ping-service | escalated |' "$HUB/specs/$FID/spec.md"
}

@test "a bad payload or an unknown feature is rejected without a commit" {
  before="$(git -C "$HUB" rev-parse HEAD)"
  printf '{"feature_id": "%s", "repo": "acme/ping-service", "pr_number": 0, "pr_url": "x", "hub_spec_sha": "abc"}\n' "$FID" > "$T/payload.json"
  run sync spoke-pr-opened
  [ "$status" -eq 2 ]
  [[ "$output" == *"invalid event"* ]]
  payload ping-service 7
  sed -i "s/$FID/999-missing/" "$T/payload.json"
  run sync spoke-pr-opened
  [ "$status" -eq 2 ]
  [[ "$output" == *"no spec for 999-missing"* ]]
  [ "$(git -C "$HUB" rev-parse HEAD)" = "$before" ]
}

@test "a rejected push is retried on the newest main" {
  other="$T/other"
  git clone -q "https://github.com/acme/product-demo-home.git" "$other"
  echo "# note" >> "$other/README.md"
  git -C "$other" commit -qam "someone else" && git -C "$other" push -q
  payload ping-service 7
  run sync spoke-pr-opened
  [ "$status" -eq 0 ]
  [[ "$output" == *"Push rejected (attempt 1)"* ]]
  remote_spec | grep -q '^status: in-progress'
  git -C "$T/remotes/product-demo-home.git" log --format=%s main | grep -q "someone else"
}

@test "when a feature is implemented, blocked issues of features that are now unblocked become agent-ready" {
  add_spec "$DEP" ready-for-issues "ping-service" "$FID"
  export GH_ISSUES_ping_service="12\t$DEP\n13\t002-other\n"
  payload ping-service 7
  sync spoke-pr-merged --no-promote >/dev/null
  payload pong-service 3
  run sync spoke-pr-merged
  [ "$status" -eq 0 ]
  [[ "$output" == *"Promoted acme/ping-service#12 ($DEP) to agent-ready"* ]]
  grep -q "gh api -X DELETE repos/acme/ping-service/issues/12/labels/blocked-dependency" "$GH_LOG"
  grep -q "gh api repos/acme/ping-service/issues/12/labels -f labels\[\]=agent-ready" "$GH_LOG"
  ! grep -q "issues/13/labels" "$GH_LOG"
}

@test "ready lists only features whose dependencies are all implemented" {
  add_spec "$DEP" ready-for-issues "ping-service" "$FID"
  run python3 -I "$CORE/scripts/lib/sync_status.py" ready "$HUB"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  sed -i 's/^status: .*/status: implemented/' "$HUB/specs/$FID/spec.md"
  run python3 -I "$CORE/scripts/lib/sync_status.py" ready "$HUB"
  [ "$output" = "$DEP" ]
}

@test "spoke PR workflow wires Gate E, hub events and the hub sync caller" {
  w="$CORE/.github/workflows/verify-spoke-pr.yml"
  grep -q 'name: Gate E retry cap' "$w"
  grep -q 'event_type: "spoke-escalated"' "$w"
  grep -q 'spoke-pr-merged' "$w"
  grep -q 'actions: read' "$CORE/templates/service-spoke/.github/workflows/pr-quality-gate.yml"
  grep -q 'closed' "$CORE/templates/service-spoke/.github/workflows/pr-quality-gate.yml"
  s="$CORE/.github/workflows/sync-spoke-status.yml"
  grep -q 'workflow_call' "$s" && grep -q 'scripts/sync-status.sh' "$s"
  grep -q 'factory_repo: {{ORG}}/sdd-factory-core' "$CORE/templates/product-home/.github/workflows/sync-spoke-status.yml"
}
