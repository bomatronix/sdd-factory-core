#!/usr/bin/env bash
# contract-conformance.sh: Gate C. Checks the service against the hub contracts it was built from.
#
# Usage: contract-conformance.sh FEATURE_ID HUB_DIR [SPOKE_DIR]
#
# HUB_DIR is a checkout of the hub at Hub-Spec-SHA. For each OpenAPI file in HUB_DIR/specs/FEATURE_ID/contracts/,
# runs the ```contract-export command from SPOKE_DIR (default .)/.specify/memory/constitution.md and compares
# paths, methods, statuses and schemas (scripts/lib/conformance.py). JSON Schema and .proto contracts are listed
# but not checked yet. Exit codes: 0 conforms, 1 mismatch or no export command, 2 usage error.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
usage() { sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
case "${1:-}" in -h|--help) usage; exit 0 ;; esac
(($# == 2 || $# == 3)) || { usage >&2; exit 2; }
fid="$1" hub="$2" spoke="${3:-.}"
[[ -d "$hub/specs/$fid" ]] || { echo "ERROR: $hub has no specs/$fid" >&2; exit 2; }

report() {  # report LEVEL WHERE REASON
  if [[ "${GITHUB_ACTIONS:-}" == true && "$1" != PASS ]]; then
    local cmd=error; [[ "$1" == WARN ]] && cmd=warning
    echo "::$cmd title=Gate C contract conformance::$2: $3"
  else
    echo "$1 $2${3:+: $3}"
  fi
}

mapfile -t entries < <(python3 -I "$CORE_DIR/scripts/lib/contracts.py" classify "$hub" | grep -F "specs/$fid/contracts/" || true)
openapi=()
for e in "${entries[@]}"; do
  case "${e%%$'\t'*}" in
    openapi) openapi+=("$hub/${e#*$'\t'}") ;;
    *) report NOTE "${e#*$'\t'}" "not checked by Gate C yet (only OpenAPI is)" ;;
  esac
done
if ((${#openapi[@]} == 0)); then
  echo "PASS Gate C: no OpenAPI contracts in specs/$fid"
  exit 0
fi

const="$spoke/.specify/memory/constitution.md"
export_cmd="$(awk '/^```contract-export[[:space:]]*$/{f=1; next} f && /^```[[:space:]]*$/{exit} f && NF' "$const" 2>/dev/null || true)"
if [[ -z "$export_cmd" || "$export_cmd" == echo\ \"replace* ]]; then
  report FAIL "$const" "no contract-export command; add a \`\`\`contract-export block that prints the service's OpenAPI"
  exit 1
fi
tmp="$(mktemp -d)"
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT
if ! (cd "$spoke" && bash -c "$export_cmd") > "$tmp/service.json" 2> "$tmp/export.err"; then
  report FAIL "contract-export" "command failed: $(tail -n 5 "$tmp/export.err" | tr '\n' ' ')"
  exit 1
fi

failed=0
for f in "${openapi[@]}"; do
  rel="${f#"$hub"/}"
  out="$(python3 -I "$CORE_DIR/scripts/lib/conformance.py" "$f" "$tmp/service.json")" || failed=1
  while IFS=$'\t' read -r level where reason; do
    [[ -n "$level" ]] && report "$level" "$where" "$reason ($rel)"
  done <<<"$out"
done
if ((failed)); then
  echo "Gate C failed: the service does not match the contract it was specified against."
  exit 1
fi
echo "PASS Gate C: service conforms to ${#openapi[@]} contract(s)"
