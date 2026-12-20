#!/usr/bin/env bash
# check-factory-compliance.sh: structural linter for sdd-factory product hubs and service spokes.
#
# Usage: check-factory-compliance.sh [PATH] [--tier hub|spoke] [--json] [--factory-version vX.Y.Z]
#
# Exit codes: 0 compliant, 1 violations found, 2 usage or environment error.
# Requires: bash 4+, python3 with PyYAML and jsonschema (pip install pyyaml jsonschema).
set -euo pipefail

if ((BASH_VERSINFO[0] < 4)); then
  echo "ERROR: bash 4+ required (found $BASH_VERSION). On macOS: brew install bash" >&2
  exit 2
fi

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAYOUT="$CORE_DIR/schemas/tier-layout.yaml"
SCHEMA="$CORE_DIR/schemas/spec-frontmatter.schema.json"
HELPER="$CORE_DIR/scripts/lib/factory_lint.py"
EXTRACT="$CORE_DIR/scripts/lib/extract-cli-gates.sh"
# shellcheck source=schemas/patterns.env source-path=SCRIPTDIR/..
source "$CORE_DIR/schemas/patterns.env"

usage() {
  sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

repo="."
tier=""
json=false
expected_version=""
while (($#)); do
  case "$1" in
    --tier) tier="${2:-}"; shift 2 ;;
    --json) json=true; shift ;;
    --factory-version) expected_version="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) repo="$1"; shift ;;
  esac
done

[[ -d "$repo" ]] || { echo "ERROR: not a directory: $repo" >&2; exit 2; }
repo="$(cd "$repo" && pwd)"
command -v python3 >/dev/null || { echo "ERROR: python3 not found" >&2; exit 2; }
python3 -I -c 'import yaml, jsonschema' 2>/dev/null || {
  echo "ERROR: python3 needs PyYAML and jsonschema (pip install pyyaml jsonschema)" >&2; exit 2; }

if [[ -z "$tier" ]]; then
  if [[ -f "$repo/constitution.md" && -d "$repo/specs" ]]; then tier=hub
  elif [[ -d "$repo/.specify" ]]; then tier=spoke
  else echo "ERROR: cannot detect tier in $repo (no constitution.md + specs/, no .specify/); pass --tier" >&2; exit 2
  fi
fi
[[ "$tier" == hub || "$tier" == spoke ]] || { echo "ERROR: --tier must be hub or spoke" >&2; exit 2; }

results=()   # "STATUS<TAB>check<TAB>detail"
add() { results+=("$1"$'\t'"$2"$'\t'"$3"); }
add_lines() {  # consume "PASS check detail" lines from the Python helper
  local line status check detail
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    status="${line%% *}"; line="${line#* }"
    check="${line%% *}"; detail="${line#* }"
    add "$status" "$check" "$detail"
  done
}
lint() { python3 -I "$HELPER" "$@" || true; }

# 1. layout and executable scripts
add_lines < <(lint layout "$LAYOUT" "$tier" "$repo")

# 2. router size
router_max="$(python3 -I "$HELPER" get "$LAYOUT" limits.router_max_bytes)"
pointer_max="$(python3 -I "$HELPER" get "$LAYOUT" limits.pointer_max_bytes)"
if [[ -f "$repo/AGENTS.md" ]]; then
  size=$(wc -c < "$repo/AGENTS.md")
  if ((size < router_max)); then add PASS router-size "AGENTS.md $size bytes"
  else add FAIL router-size "AGENTS.md is $size bytes (limit $router_max)"; fi
fi

# 3. thin pointer files
for p in CLAUDE.md .github/copilot-instructions.md; do
  [[ -f "$repo/$p" ]] || continue
  size=$(wc -c < "$repo/$p")
  if ((size > pointer_max)); then add FAIL pointer-thin "$p is $size bytes (limit $pointer_max); keep rules in AGENTS.md"
  elif ! grep -q 'AGENTS.md' "$repo/$p"; then add FAIL pointer-thin "$p does not point to AGENTS.md"
  else add PASS pointer-thin "$p"; fi
done

# 4. .factory-version
version=""
if [[ -f "$repo/.factory-version" ]]; then
  version="$(tr -d '[:space:]' < "$repo/.factory-version")"
  if [[ "$version" =~ $SEMVER_TAG_RE ]]; then add PASS factory-version "$version"
  else add FAIL factory-version ".factory-version '$version' is not a vX.Y.Z tag"; fi
  if [[ -n "$expected_version" && "$version" != "$expected_version" ]]; then
    add FAIL factory-version ".factory-version is $version, expected $expected_version"
  fi
fi

# 5. reusable workflow refs pinned to .factory-version
if [[ -d "$repo/.github/workflows" && -n "$version" ]]; then
  while IFS= read -r hit; do
    file="${hit%%:*}"; rest="${hit#*:}"; ref="${rest##*@}"; ref="${ref%%[[:space:]]*}"
    rel="${file#"$repo"/}"
    if [[ "$ref" == "$version" ]]; then add PASS workflow-pin "$rel @$ref"
    else add FAIL workflow-pin "$rel uses @$ref but .factory-version is $version"; fi
  done < <(grep -HE '^[[:space:]]*uses:[[:space:]]*[^[:space:]]+/sdd-factory-core/\.github/workflows/[^@]+@' \
             "$repo"/.github/workflows/*.yml "$repo"/.github/workflows/*.yaml 2>/dev/null || true)
fi

# 6. spec frontmatter (hub)
if [[ "$tier" == hub && -d "$repo/specs" ]]; then
  mapfile -t specs < <(find "$repo/specs" -mindepth 2 -maxdepth 2 -name spec.md -not -path '*/_template/*' | sort)
  if ((${#specs[@]})); then
    add_lines < <(lint frontmatter "$SCHEMA" "${specs[@]}" | sed "s#$repo/##")
  fi
fi

# 7. constitution headings
add_lines < <(lint headings "$LAYOUT" "$tier" "$repo")

# 8. cli-gates block (spoke)
if [[ "$tier" == spoke && -f "$repo/.specify/memory/constitution.md" ]]; then
  gates="$("$EXTRACT" "$repo/.specify/memory/constitution.md" || true)"
  if [[ -n "$gates" ]]; then add PASS cli-gates-block "$(wc -l <<<"$gates" | tr -d ' ') command(s)"
  else add FAIL cli-gates-block "no non-empty \`\`\`cli-gates block in .specify/memory/constitution.md"; fi
fi

# 9. unreplaced template placeholders
while IFS= read -r hit; do
  [[ -n "$hit" ]] && add FAIL placeholders "${hit#"$repo"/}"
done < <(grep -rIoE --exclude-dir=.git --exclude-dir=repos --exclude-dir=node_modules '\{\{[A-Z_]+\}\}' "$repo" 2>/dev/null | sort -u || true)

# Report
fails=0
for r in "${results[@]}"; do [[ "$r" == FAIL$'\t'* ]] && fails=$((fails + 1)); done
if $json; then
  printf '%s\n' "${results[@]}" | python3 -I -c '
import json, sys
rows = [dict(zip(("status", "check", "detail"), l.rstrip("\n").split("\t", 2))) for l in sys.stdin if l.strip()]
print(json.dumps({"tier": sys.argv[1], "path": sys.argv[2], "failures": sum(r["status"] == "FAIL" for r in rows), "results": rows}, indent=2))
' "$tier" "$repo"
else
  echo "sdd-factory compliance: $tier at $repo"
  for r in "${results[@]}"; do
    IFS=$'\t' read -r s c d <<<"$r"
    printf '%-4s %-22s %s\n' "$s" "$c" "$d"
  done
  echo "---"
  if ((fails)); then echo "FAILED: $fails violation(s)"; else echo "OK: compliant"; fi
fi
((fails == 0)) || exit 1
