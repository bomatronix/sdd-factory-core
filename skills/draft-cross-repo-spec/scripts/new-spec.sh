#!/usr/bin/env bash
# new-spec.sh: create specs/<feature-id>/ from specs/_template/ in a product hub.
# Part of the draft-cross-repo-spec skill (sdd-factory-core). Run from the hub repository root.
#
# Usage: new-spec.sh <feature-id> "<Feature title>"
#
# Writes spec.md (feature_id set, status draft), plan.md, validation.md and an empty contracts/.
# Refuses if the folder already exists. Prints the folder path.
set -euo pipefail

feature="${1:-}" title="${2:-}"
[[ "$feature" =~ ^([0-9]{3}|[A-Z]{2,5}-[0-9]{3})-[a-z0-9]+(-[a-z0-9]+)*$ ]] \
  || { echo "new-spec: feature id must look like 001-kebab-slug, got '$feature'" >&2; exit 2; }
[[ -n "$title" ]] || { echo "new-spec: a feature title is required" >&2; exit 2; }
[[ -f constitution.md && -d specs/_template ]] || { echo "new-spec: run from the product hub root" >&2; exit 2; }
out="specs/$feature"
[[ ! -e "$out" ]] || { echo "new-spec: $out already exists" >&2; exit 2; }

mkdir -p "$out/contracts"
esc() { printf '%s' "$1" | sed -e 's/[\/&|]/\\&/g'; }
num="${feature%%-*}"
[[ "$feature" =~ ^[A-Z] ]] && num="$(echo "$feature" | cut -d- -f1-2)"
sed -e "s|^feature_id: .*|feature_id: $feature|" -e "s|^status: .*|status: draft|" \
    -e "s|^# 000 Feature title|# $(esc "$num") $(esc "$title")|" specs/_template/spec.md > "$out/spec.md"
for f in plan.md validation.md; do
  sed -e "s|000-replace-me|$feature|g" "specs/_template/$f" > "$out/$f"
done
touch "$out/contracts/.gitkeep"
echo "$out"
