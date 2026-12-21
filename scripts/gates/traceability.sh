#!/usr/bin/env bash
# traceability.sh: Gate A. Checks that an issue or PR is traceable to one hub spec at one hub commit.
#
# Usage: traceability.sh issue BODY_FILE
#        traceability.sh pr BODY_FILE BRANCH [SPOKE_DIR]
#
# issue: BODY_FILE has exactly one `Feature-ID: <id>` line and one `Hub-Spec-SHA: <40 hex>` line.
# pr:    the same, plus BRANCH is feat/<id>, and SPOKE_DIR (default .) has .specify/specs/<id>/plan.md, tasks.md
#        and validation.md, with a non-empty "## Agent Execution Evidence" section in validation.md.
# On success prints `feature_id=<id>` and `hub_sha=<sha>` (GITHUB_OUTPUT format) and exits 0.
# On failure prints one `FAIL <reason>` line per problem (::error annotations inside Actions) and exits 1.
# Exit 2 on usage errors.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=schemas/patterns.env source-path=SCRIPTDIR/../..
source "$CORE_DIR/schemas/patterns.env"

usage() { sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

mode="${1:-}"
case "$mode" in
  issue) (($# == 2)) || { usage >&2; exit 2; } ;;
  pr) (($# == 3 || $# == 4)) || { usage >&2; exit 2; } ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
body="$2"
[[ -f "$body" ]] || { echo "ERROR: body file not found: $body" >&2; exit 2; }

problems=()
# Bodies from the GitHub API use CRLF line endings.
mapfile -t fid_lines < <(tr -d '\r' < "$body" | grep -E '^Feature-ID:' || true)
mapfile -t sha_lines < <(tr -d '\r' < "$body" | grep -E '^Hub-Spec-SHA:' || true)

feature_id="" hub_sha=""
if ((${#fid_lines[@]} == 0)); then
  problems+=("missing 'Feature-ID: <feature-id>' line")
elif ((${#fid_lines[@]} > 1)); then
  problems+=("more than one Feature-ID line")
elif ! [[ "${fid_lines[0]}" =~ $FEATURE_ID_TRAILER_RE ]]; then
  problems+=("malformed Feature-ID line: '${fid_lines[0]}' (expected e.g. 'Feature-ID: 001-user-billing')")
else
  feature_id="${fid_lines[0]#Feature-ID: }"
fi
if ((${#sha_lines[@]} == 0)); then
  problems+=("missing 'Hub-Spec-SHA: <40-hex sha>' line")
elif ((${#sha_lines[@]} > 1)); then
  problems+=("more than one Hub-Spec-SHA line")
elif ! [[ "${sha_lines[0]}" =~ $HUB_SHA_TRAILER_RE ]]; then
  problems+=("malformed Hub-Spec-SHA line: '${sha_lines[0]}' (expected 40 lowercase hex characters)")
else
  hub_sha="${sha_lines[0]#Hub-Spec-SHA: }"
fi

if [[ "$mode" == pr && -n "$feature_id" ]]; then
  branch="$3" spoke="${4:-.}"
  [[ "$branch" == "feat/$feature_id" ]] || problems+=("branch is '$branch', expected 'feat/$feature_id'")
  dir="$spoke/.specify/specs/$feature_id"
  for f in plan.md tasks.md validation.md; do
    [[ -f "$dir/$f" ]] || problems+=("missing .specify/specs/$feature_id/$f")
  done
  if [[ -f "$dir/validation.md" ]]; then
    evidence="$(sed -n '/^## Agent Execution Evidence/,/^## [^#]/{/^## /d;p;}' "$dir/validation.md" | grep -v '^[[:space:]]*$' || true)"
    [[ -n "$evidence" ]] || problems+=("validation.md has no Agent Execution Evidence")
  fi
fi

if ((${#problems[@]})); then
  for p in "${problems[@]}"; do
    if [[ "${GITHUB_ACTIONS:-}" == true ]]; then echo "::error title=Gate A traceability::$p"; else echo "FAIL $p"; fi
  done
  exit 1
fi
echo "feature_id=$feature_id"
echo "hub_sha=$hub_sha"
