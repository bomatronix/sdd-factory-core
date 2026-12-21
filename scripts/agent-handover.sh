#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks in printf formats are Markdown, not command substitution
# agent-handover.sh: turn a finished cloud agent run into exactly one outcome on GitHub.
#
# Usage: agent-handover.sh FEATURE_ID HUB_SHA ISSUE HUB_REPO [--base BRANCH] [--dry-run]
#
# Run in the spoke checkout after the agent ran the implement-sdd-issue skill in CI mode (it commits on
# feat/<feature-id> or writes .specify/specs/<feature-id>/BLOCKED.md, and never pushes). Outcomes:
#   blocked     BLOCKED.md exists: push the branch, post the blocker on the issue, add `needs-human`
#   no-commit   no new commit on feat/<feature-id>: comment on the issue, add `needs-human`        (exit 1)
#   gates-red   the last gate attempt in tasks.md did not pass: push, comment, add `needs-human` (exit 1)
#   pr          push feat/<feature-id> and open a PR (or update the open one) with the trailers,
#               spec link, `Closes #ISSUE` and the gate/scenario summary from validation.md
# Prints `result=<outcome>` (and `pr_url=` when known) for GITHUB_OUTPUT. Needs git, gh (GH_TOKEN) and an
# `origin` remote that accepts pushes. RUN_URL, if set, is linked in comments. --dry-run prints the gh calls.
# Exit codes: 0 blocked or pr, 1 no-commit or gates-red, 2 usage error.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
usage() { sed -n '3,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

pos=() base=main dry=false
while (($#)); do
  case "$1" in
    --base) base="${2:-}"; shift 2 ;;
    --dry-run) dry=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) pos+=("$1"); shift ;;
  esac
done
((${#pos[@]} == 4)) || { usage >&2; exit 2; }
fid="${pos[0]}" sha="${pos[1]}" issue="${pos[2]}" hub_repo="${pos[3]}"
branch="feat/$fid"
dir=".specify/specs/$fid"
run_note=""
[[ -n "${RUN_URL:-}" ]] && run_note=" ([agent run]($RUN_URL))"

gh_do() { if $dry; then echo "DRY-RUN gh $*"; else gh "$@"; fi; }
git_push() { if $dry; then echo "DRY-RUN git push -u origin $branch"; else git push -q -u origin "$branch"; fi; }
needs_human() {  # needs_human MESSAGE_FILE
  gh_do issue comment "$issue" --body-file "$1"
  gh_do issue edit "$issue" --add-label needs-human
}
tmp="$(mktemp -d)"
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT

git fetch -q origin "$base" 2>/dev/null || true
base_ref="origin/$base"
git rev-parse -q --verify "$base_ref" >/dev/null || base_ref="$base"
has_branch=false
git rev-parse -q --verify "refs/heads/$branch" >/dev/null && has_branch=true
ahead=0
$has_branch && ahead="$(git rev-list --count "$base_ref..$branch")"
# Read the spec files from the branch tip (the agent may have left the worktree elsewhere).
show() { $has_branch && git show "$branch:$1" 2>/dev/null; }

blocker="$(show "$dir/BLOCKED.md" || cat "$dir/BLOCKED.md" 2>/dev/null || true)"
if [[ -n "$blocker" ]]; then
  ((ahead > 0)) && git_push
  printf '%s\n\n_Posted by agent-handover%s. Remove `needs-human` and re-add `agent-ready` to retry._\n' \
    "$blocker" "$run_note" > "$tmp/c.md"
  needs_human "$tmp/c.md"
  echo "result=blocked"
  exit 0
fi

if ((ahead == 0)); then
  printf '## Agent run ended without a result: %s\nFeature-ID: %s\nHub-Spec-SHA: %s\n\nThe agent left no commit on `%s` and no BLOCKED.md%s. A human needs to look at the run log.\n' \
    "$fid" "$fid" "$sha" "$branch" "$run_note" > "$tmp/c.md"
  needs_human "$tmp/c.md"
  echo "result=no-commit"
  exit 1
fi

last_attempt="$(show "$dir/tasks.md" | sed -n '/^## Gate attempts/,$p' | grep -E '^\| [0-9]+ \|' | tail -n 1 || true)"
if [[ "$last_attempt" != *"| none |"* ]]; then
  git_push
  printf '## Gates not green: %s\nFeature-ID: %s\nHub-Spec-SHA: %s\n\nThe agent committed to `%s` but its last gate attempt did not pass%s:\n\n%s\n\nNo PR was opened.\n' \
    "$fid" "$fid" "$sha" "$branch" "$run_note" "${last_attempt:-no gate attempt recorded in tasks.md}" > "$tmp/c.md"
  needs_human "$tmp/c.md"
  echo "result=gates-red"
  exit 1
fi

validation="$(show "$dir/validation.md" || true)"
{
  printf 'Feature-ID: %s\nHub-Spec-SHA: %s\n\n' "$fid" "$sha"
  printf 'Spec: https://github.com/%s/blob/%s/specs/%s/spec.md\n' "$hub_repo" "$sha" "$fid"
  printf 'Contracts: https://github.com/%s/tree/%s/specs/%s/contracts\n\nCloses #%s\n\n' "$hub_repo" "$sha" "$fid" "$issue"
  printf '## Validation summary\n\n| Gate | Exit |\n| --- | --- |\n'
  printf '%s\n' "$validation" | awk '/^### \$ /{cmd=substr($0,7)} /^exit: /{if(cmd!=""){printf "| `%s` | %s |\n", cmd, $2; cmd=""}}'
  scen="$(printf '%s\n' "$validation" | sed -n '/^## Scenarios/,/^## /{/^## /d;p;}' | grep '^|' || true)"
  [[ -n "$scen" ]] && printf '\n## Scenarios\n\n%s\n' "$scen"
  printf '\nFull evidence: `%s/validation.md`. Opened by agent-handover%s.\n' "$dir" "$run_note"
} > "$tmp/pr.md"

# Never open a PR that Gate A would reject (checked against the files at the branch tip).
mkdir -p "$tmp/tip/$dir"
for f in plan.md tasks.md validation.md; do show "$dir/$f" > "$tmp/tip/$dir/$f" || rm -f "$tmp/tip/$dir/$f"; done
if ! GITHUB_ACTIONS='' "$CORE_DIR/scripts/gates/traceability.sh" pr "$tmp/pr.md" "$branch" "$tmp/tip" > "$tmp/gate.out" 2>&1; then
  printf '## Handover failed traceability: %s\n\n```\n%s\n```\n' "$fid" "$(cat "$tmp/gate.out")" > "$tmp/c.md"
  git_push
  needs_human "$tmp/c.md"
  echo "result=gates-red"
  exit 1
fi

git_push
existing=""
$dry || existing="$(gh pr list --head "$branch" --state open --json url --jq '.[0].url // ""')"
if [[ -n "$existing" ]]; then
  echo "result=pr"
  echo "pr_url=$existing"
  exit 0
fi
title="$fid: $(git log -1 --format=%s "$branch")"
if $dry; then
  echo "DRY-RUN gh pr create --base $base --head $branch --title $title"
  cat "$tmp/pr.md"
  echo "result=pr"
  exit 0
fi
url="$(gh pr create --base "$base" --head "$branch" --title "$title" --body-file "$tmp/pr.md")"
echo "result=pr"
echo "pr_url=$url"
