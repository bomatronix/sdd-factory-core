#!/usr/bin/env bash
# start-feature.sh: create .specify/specs/<feature-id>/ (plan, tasks, validation) from the spoke templates.
# Part of the implement-sdd-issue skill (sdd-factory-core). Run from the spoke repository root.
#
# Usage: start-feature.sh <feature-id> <hub-spec-sha> [<hub-spec-link>]
#
# Existing files are kept, so a resumed run never loses earlier work. Prints the folder path.
set -euo pipefail

feature="${1:-}" sha="${2:-}" link="${3:-}"
[[ "$feature" =~ ^([0-9]{3}|[A-Z]{2,5}-[0-9]{3})-[a-z0-9]+(-[a-z0-9]+)*$ ]] \
  || { echo "start-feature: invalid feature id '$feature'" >&2; exit 2; }
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "start-feature: Hub-Spec-SHA must be 40 hex chars" >&2; exit 2; }
tpl=".specify/specs/_template"
[[ -d "$tpl" ]] || { echo "start-feature: $tpl not found; run from the spoke root" >&2; exit 2; }

out=".specify/specs/$feature"
mkdir -p "$out"
for f in plan.md tasks.md validation.md; do
  [[ -f "$out/$f" ]] && continue
  sed -e "s|<feature-id>|$feature|g" -e "s|<40-hex sha>|$sha|g" "$tpl/$f" > "$out/$f"
  if [[ -n "$link" ]]; then
    sed -i.bak -e "s|<link to specs/$feature/spec.md at the SHA>|$link|g" "$out/$f" && rm -f "$out/$f.bak"
  fi
done
echo "$out"
