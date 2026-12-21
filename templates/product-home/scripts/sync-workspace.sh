#!/usr/bin/env bash
# sync-workspace.sh: check out this product's service spokes under repos/ and keep their factory skills current.
# Managed by sdd-factory-core. Change it there, not here.
#
# Usage: ./scripts/sync-workspace.sh [--only SERVICE] [--dry-run]
#
# For each service in workspace.yaml:
#   - clone it into repos/<name>, or fast-forward its branch if already there
#   - skip it, with a warning, if it has uncommitted changes outside the skill folders
#   - copy hub skills the spoke uses (.agents/skills/<skill>, mirrored to .claude/skills/<skill>)
#   - report when its .factory-version differs from the hub's (upgrade comes with SF-013)
#
# Exit codes: 0 all services synced, 1 at least one skipped or failed, 2 usage or environment error.
# Requires: git, python3 with PyYAML.
set -euo pipefail

if ((BASH_VERSINFO[0] < 4)); then
  echo "ERROR: bash 4+ required (found $BASH_VERSION). On macOS: brew install bash" >&2
  exit 2
fi

HUB="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
usage() { sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "sync-workspace: $*" >&2; exit 2; }

only="" dry=false
while (($#)); do
  case "$1" in
    --only) only="${2:?--only needs a service name}"; shift 2 ;;
    --dry-run) dry=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown argument $1" ;;
  esac
done

command -v git >/dev/null || die "git not found"
command -v python3 >/dev/null || die "python3 not found"
python3 -I -c 'import yaml' 2>/dev/null || die "python3 needs PyYAML (pip install pyyaml)"
[[ -f "$HUB/workspace.yaml" ]] || die "workspace.yaml not found in $HUB"

# Print "name<TAB>url<TAB>branch" per service, validating the file on the way.
services="$(python3 -I - "$HUB/workspace.yaml" <<'PY'
import re, sys, yaml
doc = yaml.safe_load(open(sys.argv[1])) or {}
svcs = doc.get("services") or []
if not isinstance(svcs, list):
    sys.exit("workspace.yaml: 'services' must be a list")
seen = set()
for i, s in enumerate(svcs):
    if not isinstance(s, dict) or not s.get("name") or not s.get("url"):
        sys.exit(f"workspace.yaml: services[{i}] needs 'name' and 'url'")
    name = str(s["name"])
    if not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", name):
        sys.exit(f"workspace.yaml: invalid service name '{name}' (lowercase kebab-case)")
    if name in seen:
        sys.exit(f"workspace.yaml: duplicate service '{name}'")
    seen.add(name)
    print(f"{name}\t{s['url']}\t{s.get('branch') or 'main'}")
PY
)" || die "invalid workspace.yaml"

if [[ -z "$services" ]]; then
  echo "workspace.yaml lists no services yet. Add entries under 'services:' and re-run."
  exit 0
fi

hub_version="$(tr -d '[:space:]' < "$HUB/.factory-version" 2>/dev/null || true)"
run() { if $dry; then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }
mkdir -p "$HUB/repos"
failed=0 found=false

while IFS=$'\t' read -r name url branch; do
  [[ -n "$only" && "$name" != "$only" ]] && continue
  found=true
  dir="$HUB/repos/$name"
  echo "== $name"

  if [[ ! -d "$dir/.git" ]]; then
    if ! run git clone --quiet --branch "$branch" "$url" "$dir" 2>/dev/null; then
      # An empty new repository has no branch yet: clone without --branch.
      if ! run git clone --quiet "$url" "$dir"; then
        echo "   FAILED to clone $url" >&2; failed=1; continue
      fi
    fi
    echo "   cloned $url ($branch)"
  else
    dirty="$(git -C "$dir" status --porcelain -- . ':(exclude).agents/skills' ':(exclude).claude/skills')"
    if [[ -n "$dirty" ]]; then
      echo "   SKIPPED: uncommitted changes (commit or stash them first):" >&2
      printf '%s\n' "$dirty" | sed 's/^/     /' >&2
      failed=1; continue
    fi
    current="$(git -C "$dir" symbolic-ref --quiet --short HEAD || echo DETACHED)"
    if [[ "$current" == "$branch" ]]; then
      if run git -C "$dir" pull --quiet --ff-only origin "$branch"; then echo "   up to date with origin/$branch"
      else echo "   FAILED to fast-forward $branch (diverged?)" >&2; failed=1; continue; fi
    else
      # On a feature branch: update the local default branch without switching.
      if run git -C "$dir" fetch --quiet origin "$branch:$branch" 2>/dev/null; then
        echo "   on $current; $branch fast-forwarded in place"
      else
        echo "   on $current; could not fast-forward $branch (left as is)"
      fi
    fi
  fi
  $dry && continue

  # Skills: the spoke always gets implement-sdd-issue, plus updates to any other hub skill it already has.
  if [[ -d "$dir/.specify" ]]; then
    changed=false
    for skill_dir in "$HUB"/.agents/skills/*/; do
      skill="$(basename "$skill_dir")"
      [[ "$skill" == implement-sdd-issue || -d "$dir/.agents/skills/$skill" ]] || continue
      for d in .agents/skills .claude/skills; do
        if ! diff -rq "$skill_dir" "$dir/$d/$skill" >/dev/null 2>&1; then
          rm -rf "${dir:?}/$d/$skill"; mkdir -p "$dir/$d"
          cp -a "$skill_dir" "$dir/$d/$skill"
          changed=true
        fi
      done
    done
    if $changed; then echo "   skills updated (review and commit them in the spoke)"; else echo "   skills current"; fi
  else
    echo "   not onboarded yet (no .specify/): run sdd-factory-core/scripts/onboard-service.sh on it"
  fi

  spoke_version="$(tr -d '[:space:]' < "$dir/.factory-version" 2>/dev/null || true)"
  if [[ -n "$spoke_version" && "$spoke_version" != "$hub_version" ]]; then
    echo "   DRIFT: spoke pins $spoke_version, hub pins $hub_version"
  fi
done <<< "$services"

if [[ -n "$only" ]] && ! $found; then die "service '$only' is not in workspace.yaml"; fi
exit "$failed"
