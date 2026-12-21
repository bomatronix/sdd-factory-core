#!/usr/bin/env bash
# test-tamper.sh: Gate B. Fails when a change weakens existing tests.
#
# Usage: test-tamper.sh BASE HEAD [--feature-id ID] [--allow-label] [--repo DIR]
#
# Compares BASE..HEAD in DIR (default .): an existing test file deleted, fewer assertions, more skip/only
# markers, or a lowered/removed coverage threshold (pytest --cov-fail-under, fail_under, jest thresholds).
# Rules cover Python and TypeScript/JavaScript test files. New tests are always fine.
# Bypass: pass --allow-label (the PR has the `allow-test-edit` label) AND .specify/specs/<ID>/plan.md at HEAD has
# an "## Authorized test changes" section that is not empty or "None". Findings are still printed.
# Exit codes: 0 pass (or authorized bypass), 1 weakened tests, 2 usage error.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
usage() { sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

pos=() fid="" allow=false repo="."
while (($#)); do
  case "$1" in
    --feature-id) fid="${2:-}"; shift 2 ;;
    --allow-label) allow=true; shift ;;
    --repo) repo="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) pos+=("$1"); shift ;;
  esac
done
((${#pos[@]} == 2)) || { usage >&2; exit 2; }
base="${pos[0]}" head="${pos[1]}"
for r in "$base" "$head"; do
  git -C "$repo" rev-parse -q --verify "$r^{commit}" >/dev/null || { echo "ERROR: unknown commit $r" >&2; exit 2; }
done

if findings="$(python3 -I "$CORE_DIR/scripts/lib/tamper.py" "$repo" "$base" "$head")"; then
  echo "PASS Gate B: no existing test was weakened"
  exit 0
fi

authorized=false
if $allow && [[ -n "$fid" ]]; then
  section="$(git -C "$repo" show "$head:.specify/specs/$fid/plan.md" 2>/dev/null \
    | sed -n '/^## Authorized test changes/,/^## /{/^## /d;p;}' | grep -v '^[[:space:]]*$' || true)"
  # The template says "_None. List any ..._"; any line that does not start with None/N/A counts as a listing.
  [[ -n "$(grep -viE '^[[:space:]]*_?(none|n/a)\b' <<<"$section" || true)" ]] && authorized=true
fi

while IFS=$'\t' read -r _ path reason; do
  if $authorized; then
    echo "NOTE $path: $reason (authorized by allow-test-edit + plan.md)"
  elif [[ "${GITHUB_ACTIONS:-}" == true ]]; then
    echo "::error file=$path,title=Gate B test tampering::$reason"
  else
    echo "FAIL $path: $reason"
  fi
done <<<"$findings"

if $authorized; then
  echo "PASS Gate B: test changes authorized"
  exit 0
fi
echo "Gate B failed. If the change is intended, list the tests under '## Authorized test changes' in"
echo "plan.md and add the allow-test-edit label."
exit 1
