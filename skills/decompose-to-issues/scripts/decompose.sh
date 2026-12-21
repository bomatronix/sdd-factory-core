#!/usr/bin/env bash
# decompose.sh: open one GitHub issue per affected spoke for an approved hub spec.
# Part of the decompose-to-issues skill (sdd-factory-core). Run from the product hub root.
#
# Usage: decompose.sh <feature-id> [--dry-run] [--no-push]
#
#   --dry-run   print the gh commands and the issue bodies; change nothing
#   --no-push   commit the status change but do not push it
#
# Steps: refuse unless status is verified or ready-for-issues; require a clean tree that matches its
# upstream; capture HUB_SPEC_SHA; label each issue agent-ready (all depends_on implemented) or
# blocked-dependency; skip repos that already have an open issue for this Feature-ID; then set the spec
# status to in-progress, commit and push.
#
# Exit codes: 0 done, 1 a gh call failed, 2 usage or precondition error.
# Requires: git, gh (authenticated), python3 with PyYAML.
set -euo pipefail

feature="" dry=false push=true
while (($#)); do
  case "$1" in
    --dry-run) dry=true; shift ;;
    --no-push) push=false; shift ;;
    -h|--help) sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "decompose: unknown option $1" >&2; exit 2 ;;
    *) feature="$1"; shift ;;
  esac
done
die() { echo "decompose: $*" >&2; exit 2; }
[[ -n "$feature" ]] || die "usage: decompose.sh <feature-id> [--dry-run] [--no-push]"
[[ -f constitution.md && -f workspace.yaml ]] || die "run from the product hub root"
spec="specs/$feature/spec.md"
[[ -f "$spec" ]] || die "$spec not found"
python3 -I -c 'import yaml' 2>/dev/null || die "python3 with PyYAML is required"
$dry || command -v gh >/dev/null || die "gh CLI not found"

# 1. Clean, current and pushed tree, so the SHA is one everybody can read.
[[ -z "$(git status --porcelain)" ]] || die "working tree is dirty; commit or stash first"
git fetch --quiet origin 2>/dev/null || die "git fetch failed; is 'origin' reachable?"
upstream="$(git rev-parse -q --verify '@{u}' 2>/dev/null)" || die "current branch has no upstream; push it first"
if [[ "$(git rev-parse HEAD)" != "$upstream" ]]; then
  if git merge-base --is-ancestor HEAD "$upstream"; then
    git merge --quiet --ff-only "$upstream" || die "could not fast-forward to $upstream"
  else
    die "local commits are not pushed (HEAD differs from upstream); push first"
  fi
fi
sha="$(git rev-parse HEAD)"

# 2. Read the spec, its dependencies and the service map.
info="$(python3 -I - "$spec" "$feature" <<'PY'
import os, re, sys, yaml
spec, feature = sys.argv[1], sys.argv[2]
def fm(path):
    t = open(path).read()
    if not t.startswith("---"):
        sys.exit(f"{path}: no frontmatter")
    return yaml.safe_load(t.split("---", 2)[1]) or {}, t
meta, text = fm(spec)
if meta.get("feature_id") != feature:
    sys.exit(f"{spec}: feature_id is {meta.get('feature_id')!r}, expected {feature!r}")
title = next((l[2:].strip() for l in text.split("---", 2)[2].splitlines() if l.startswith("# ")), feature)
unmet = []
for dep in meta.get("depends_on") or []:
    p = f"specs/{dep}/spec.md"
    status = fm(p)[0].get("status") if os.path.exists(p) else "missing"
    if status != "implemented":
        unmet.append(f"{dep}({status})")
ws = yaml.safe_load(open("workspace.yaml")) or {}
urls = {s["name"]: s["url"] for s in ws.get("services") or []}
print(f"STATUS\t{meta.get('status')}")
print(f"TITLE\t{title}")
print(f"UNMET\t{' '.join(unmet)}")
for repo in meta.get("affected_repos") or []:
    url = urls.get(repo)
    if not url:
        sys.exit(f"affected repo '{repo}' is not listed in workspace.yaml")
    m = re.search(r"github\.com[:/]([^/]+)/([^/]+?)(\.git)?/?$", url)
    if not m:
        sys.exit(f"cannot read owner/name from {url}")
    print(f"REPO\t{repo}\t{m.group(1)}/{m.group(2)}")
PY
)" || die "cannot read $spec or workspace.yaml"

status="$(awk -F'\t' '$1=="STATUS"{print $2}' <<< "$info")"
title="$(awk -F'\t' '$1=="TITLE"{print $2}' <<< "$info")"
unmet="$(awk -F'\t' '$1=="UNMET"{print $2}' <<< "$info")"
case "$status" in
  verified|ready-for-issues) ;;
  *) die "spec status is '$status'; it must be verified or ready-for-issues (a human approves that)" ;;
esac

hub_slug="$(git config --get remote.origin.url | sed -E 's#^.*github\.com[:/]##; s#\.git$##; s#/$##')"
[[ "$hub_slug" =~ ^[^/]+/[^/]+$ ]] || die "origin is not a GitHub repository: $(git config --get remote.origin.url)"
spec_url="https://github.com/$hub_slug/blob/$sha/specs/$feature/spec.md"
contracts_url="https://github.com/$hub_slug/tree/$sha/specs/$feature/contracts"
if [[ -n "$unmet" ]]; then label=blocked-dependency; else label=agent-ready; fi

echo "Feature $feature ($status) at Hub-Spec-SHA $sha"
echo "Label: $label${unmet:+ (waiting on: $unmet)}"

body_file="$(mktemp)"
trap 'rm -f "$body_file"' EXIT
created=0 skipped=0 failed=0
while IFS=$'\t' read -r _ repo slug; do
  cat > "$body_file" <<EOF
Feature-ID: $feature
Hub-Spec-SHA: $sha
Spec: $spec_url
Contracts: $contracts_url

## Service scope
This issue is $repo's share of **$title**. The rows for \`$repo\` in the hub plan's rollout sequence
(\`specs/$feature/plan.md\` at the SHA above) define what changes here.

## Acceptance
- The hub acceptance criteria that involve \`$repo\` pass.
- Every \`cli-gates\` command passes, with evidence in \`.specify/specs/$feature/validation.md\`.
- The implementation matches the contracts at the SHA above exactly.
${unmet:+
## Blocked by
Waiting for: $unmet. This issue is relabelled \`agent-ready\` when they are implemented.}
EOF
  issue_title="$feature: $title"
  if $dry; then
    echo "[dry-run] gh issue list -R $slug --state open --search \"Feature-ID: $feature\""
    echo "[dry-run] gh issue create -R $slug --title \"$issue_title\" --label $label --body-file <<"
    sed 's/^/    /' "$body_file"
    continue
  fi
  existing="$(gh issue list -R "$slug" --state open --search "\"Feature-ID: $feature\" in:body" \
    --json number,body --jq ".[] | select(.body | split(\"\n\") | index(\"Feature-ID: $feature\")) | .number" \
    | head -n1)" || { echo "  $repo: FAILED to search issues" >&2; failed=1; continue; }
  if [[ -n "$existing" ]]; then
    echo "  $repo: open issue #$existing already exists, skipped"; skipped=$((skipped + 1)); continue
  fi
  gh label create "$label" -R "$slug" --force --color "$([[ $label == agent-ready ]] && echo 0e8a16 || echo fbca04)" \
    --description "sdd-factory: $label" >/dev/null 2>&1 || true
  if url="$(gh issue create -R "$slug" --title "$issue_title" --label "$label" --body-file "$body_file")"; then
    echo "  $repo: created $url"; created=$((created + 1))
  else
    echo "  $repo: FAILED to create the issue" >&2; failed=1
  fi
done < <(grep $'^REPO\t' <<< "$info")

if $dry; then echo "[dry-run] would set status: in-progress in $spec, commit and push"; exit 0; fi
if ((failed)); then echo "decompose: some issues failed; spec status left as '$status'" >&2; exit 1; fi

if [[ "$status" != in-progress ]]; then
  python3 -I - "$spec" <<'PY' || die "could not update status in $spec"
import re, sys
p = sys.argv[1]
head, sep, rest = open(p).read()[3:].partition("\n---")
head, n = re.subn(r"(?m)^status: .*$", "status: in-progress", head, count=1)
if not n:
    sys.exit(1)
open(p, "w").write("---" + head + sep + rest)
PY
  git add "$spec"
  git commit --quiet -m "chore($feature): spoke issues created, status in-progress" \
    -m "Feature-ID: $feature" -m "Hub-Spec-SHA: $sha"
  if $push; then git push --quiet && echo "Status set to in-progress and pushed"; else echo "Status set to in-progress (not pushed)"; fi
fi
echo "Done: $created created, $skipped already existed. Hub-Spec-SHA for these issues: $sha"
