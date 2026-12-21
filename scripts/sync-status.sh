#!/usr/bin/env bash
# sync-status.sh: apply one spoke event to the hub and promote unblocked spoke issues (SF-012).
#
# Usage: sync-status.sh HUB_DIR EVENT_TYPE PAYLOAD_JSON_FILE [--no-promote] [--no-push]
#
# EVENT_TYPE is spoke-pr-opened, spoke-pr-merged or spoke-escalated; the payload follows
# schemas/dispatch-event.schema.json. Updates specs/<feature_id>/spec.md (status + "Spoke status" table),
# commits as the factory bot with Feature-ID / Hub-Spec-SHA trailers and pushes, retrying on a race by
# re-applying the event to the newest main. When a feature becomes implemented, every open spoke issue labelled
# blocked-dependency whose feature now has all dependencies implemented is relabelled agent-ready (needs gh with
# a token that can edit issues in the spokes listed in workspace.yaml).
# Exit codes: 0 done (or nothing to change), 1 push kept failing, 2 bad input.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$CORE_DIR/scripts/lib/sync_status.py"
usage() { sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

pos=() promote=true push=true
while (($#)); do
  case "$1" in
    --no-promote) promote=false; shift ;;
    --no-push) push=false; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) pos+=("$1"); shift ;;
  esac
done
((${#pos[@]} == 3)) || { usage >&2; exit 2; }
hub="${pos[0]}" event="${pos[1]}" payload="$(cd "$(dirname "${pos[2]}")" && pwd)/$(basename "${pos[2]}")"
cd "$hub"
fid="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["feature_id"])' "$payload")"
sha="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["hub_spec_sha"])' "$payload")"

apply() { python3 -I "$HELPER" apply . "$event" "$payload"; }

implemented=false
for attempt in 1 2 3 4; do
  out="$(apply)" || exit 2
  echo "$out"
  grep -q '^implemented=true' <<<"$out" && implemented=true
  if ! grep -q '^changed=true' <<<"$out"; then
    echo "No change for $fid."
    break
  fi
  status="$(sed -n 's/^status=//p' <<<"$out")"
  git add "specs/$fid/spec.md"
  GIT_AUTHOR_NAME="sdd-factory[bot]" GIT_AUTHOR_EMAIL="sdd-factory-bot@users.noreply.github.com" \
    GIT_COMMITTER_NAME="sdd-factory[bot]" GIT_COMMITTER_EMAIL="sdd-factory-bot@users.noreply.github.com" \
    git commit -q -m "$fid: $event -> $status" -m "Feature-ID: $fid
Hub-Spec-SHA: $sha"
  $push || break
  if git push -q origin HEAD 2>/dev/null; then break; fi
  echo "Push rejected (attempt $attempt); re-applying on the newest main."
  ((attempt == 4)) && { echo "ERROR: push kept failing" >&2; exit 1; }
  branch="$(git rev-parse --abbrev-ref HEAD)"
  git fetch -q origin "$branch"
  git reset -q --hard FETCH_HEAD
  implemented=false
  sleep $((attempt * 2))
done

if $implemented && $promote; then
  mapfile -t ready < <(python3 -I "$HELPER" ready .)
  ((${#ready[@]})) || { echo "No blocked features became ready."; exit 0; }
  mapfile -t repos < <(python3 -I -c '
import sys, yaml
for s in (yaml.safe_load(open("workspace.yaml")) or {}).get("services", []):
    u = s["url"].rstrip("/").removesuffix(".git")
    print("/".join(u.split("/")[-2:]))' 2>/dev/null)
  for repo in "${repos[@]}"; do
    while IFS=$'\t' read -r num body_fid; do
      for r in "${ready[@]}"; do
        if [[ "$body_fid" == "$r" ]]; then
          gh api -X DELETE "repos/$repo/issues/$num/labels/blocked-dependency" >/dev/null
          gh api "repos/$repo/issues/$num/labels" -f 'labels[]=agent-ready' >/dev/null
          echo "Promoted $repo#$num ($r) to agent-ready"
        fi
      done
    done < <(gh api "repos/$repo/issues?state=open&labels=blocked-dependency&per_page=100" \
      --jq '.[] | [.number, ((.body // "") | capture("(?m)^Feature-ID: (?<f>\\S+)").f // "")] | @tsv')
  done
fi
