#!/usr/bin/env bash
# rerun-cli-gates.sh: re-runs the spoke's cli-gates in CI and checks them against the agent's evidence.
#
# Usage: rerun-cli-gates.sh FEATURE_ID [SPOKE_DIR]
#
# Runs every command in the ```cli-gates block of SPOKE_DIR (default .)/.specify/memory/constitution.md, in order,
# and reads `### $ <command>` / `exit: N` pairs from .specify/specs/FEATURE_ID/validation.md. Fails when a gate
# exits non-zero here, or the evidence for a gate is missing or does not show exit 0.
# Exit codes: 0 all gates pass and match the evidence, 1 otherwise, 2 usage error.
set -uo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
usage() { sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
case "${1:-}" in -h|--help) usage; exit 0 ;; esac
(($# == 1 || $# == 2)) || { usage >&2; exit 2; }
fid="$1" spoke="${2:-.}"
const="$spoke/.specify/memory/constitution.md"
validation="$spoke/.specify/specs/$fid/validation.md"
[[ -f "$const" ]] || { echo "ERROR: $const not found" >&2; exit 2; }

mapfile -t gates < <("$CORE_DIR/scripts/lib/extract-cli-gates.sh" "$const")
((${#gates[@]})) || { echo "ERROR: no commands in the cli-gates block of $const" >&2; exit 2; }

claimed() {  # claimed COMMAND -> the exit code recorded in the evidence, or empty
  [[ -f "$validation" ]] || return 0
  awk -v want="### \$ $1" '$0 == want {f=1; next} f && /^exit: /{print $2; exit} f && /^### /{exit}' "$validation"
}
flag() {  # flag COMMAND MESSAGE
  if [[ "${GITHUB_ACTIONS:-}" == true ]]; then echo "::error title=CLI gates re-run::$1: $2"; else echo "FAIL $1: $2"; fi
}

failed=0
printf '| Gate | CI exit | Evidence exit |\n| --- | --- | --- |\n' > "${GATES_SUMMARY:-/dev/null}"
for g in "${gates[@]}"; do
  echo "::group::$ $g"
  (cd "$spoke" && bash -c "$g")
  rc=$?
  echo "::endgroup::"
  ev="$(claimed "$g")"
  # shellcheck disable=SC2016  # Markdown backticks
  printf '| `%s` | %s | %s |\n' "$g" "$rc" "${ev:-missing}" >> "${GATES_SUMMARY:-/dev/null}"
  if ((rc != 0)); then flag "$g" "exit $rc in CI"; failed=1
  elif [[ -z "$ev" ]]; then flag "$g" "passes in CI but has no evidence in validation.md"; failed=1
  elif [[ "$ev" != 0 ]]; then flag "$g" "passes in CI but the evidence shows exit $ev (stale evidence)"; failed=1
  else echo "PASS $g (CI exit 0, evidence exit 0)"
  fi
done
((failed)) && { echo "CLI gates re-run failed."; exit 1; }
echo "PASS all ${#gates[@]} cli-gates pass in CI and match the evidence"
