#!/usr/bin/env bash
# run-gates.sh: run every command in the spoke's cli-gates block and record the evidence.
# Part of the implement-sdd-issue skill (sdd-factory-core). Run from the spoke repository root.
#
# Usage: run-gates.sh <feature-id> [--constitution PATH]
#
# - Runs each gate in order with bash, capturing stdout+stderr and the exit code.
# - Rewrites the "## Agent Execution Evidence" section of .specify/specs/<id>/validation.md
#   with the exact output (last 200 lines per gate), in the format from docs/conventions.md.
# - Appends a row to the "## Gate attempts" table in tasks.md.
# - Prints the attempt number. Exit 0 if every gate passed, 1 if any failed, 2 on usage errors.
set -uo pipefail

feature="${1:-}"; shift || true
constitution=".specify/memory/constitution.md"
while (($#)); do
  case "$1" in
    --constitution) constitution="${2:?}"; shift 2 ;;
    *) echo "run-gates: unknown argument $1" >&2; exit 2 ;;
  esac
done
dir=".specify/specs/$feature"
[[ -n "$feature" && -f "$dir/validation.md" && -f "$dir/tasks.md" ]] \
  || { echo "run-gates: $dir/validation.md and tasks.md must exist (run start-feature.sh first)" >&2; exit 2; }
[[ -f "$constitution" ]] || { echo "run-gates: $constitution not found" >&2; exit 2; }

gates=()
while IFS= read -r line; do gates+=("$line"); done < <(awk '
  /^```cli-gates[[:space:]]*$/ { inside = 1; next }
  inside && /^```/ { exit }
  inside && NF && $0 !~ /^[[:space:]]*#/ { print }
' "$constitution")
((${#gates[@]})) || { echo "run-gates: no commands in the cli-gates block of $constitution" >&2; exit 2; }

evidence="$(mktemp)" failed=() worst=0
trap 'rm -f "$evidence"' EXIT
{
  echo "## Agent Execution Evidence"
  echo
  echo "Recorded by run-gates.sh at $(date -u +%Y-%m-%dT%H:%M:%SZ) on the working tree over commit $(git rev-parse --short HEAD 2>/dev/null || echo none) (uncommitted changes included)."
  echo
} > "$evidence"

for g in "${gates[@]}"; do
  echo ">> $g" >&2
  out="$(bash -c "$g" 2>&1)"; code=$?
  printf '%s\n' "$out" | tail -n 20 >&2
  lines=$(printf '%s\n' "$out" | wc -l)
  # shellcheck disable=SC2016  # literal backticks, not an expansion
  clean="$(printf '%s\n' "$out" | sed -e 's/\x1b\[[0-9;]*[A-Za-z]//g' -e 's/```/` ` `/g' | tail -n 200)"
  {
    echo "### \$ $g"
    echo '```'
    ((lines > 200)) && echo "[... $((lines - 200)) earlier lines omitted ...]"
    printf '%s\n' "$clean"
    echo '```'
    echo "exit: $code"
    echo
  } >> "$evidence"
  if ((code != 0)); then failed+=("$g"); worst=1; fi
done

# Replace the evidence section (everything from its heading to the end of the file).
v="$dir/validation.md"
if grep -q '^## Agent Execution Evidence' "$v"; then
  sed -i.bak '/^## Agent Execution Evidence/,$d' "$v" && rm -f "$v.bak"
fi
cat "$evidence" >> "$v"

# Record the attempt.
t="$dir/tasks.md"
grep -q '^## Gate attempts' "$t" || printf '\n## Gate attempts\n| Attempt | Failing gate | Note |\n| --- | --- | --- |\n' >> "$t"
attempt=$(( $(sed -n '/^## Gate attempts/,$p' "$t" | grep -cE '^\| [0-9]+ \|') + 1 ))
if ((worst)); then
  # shellcheck disable=SC2016
  printf '| %d | `%s` | %d of %d gates failed |\n' "$attempt" "${failed[0]//|/\\|}" "${#failed[@]}" "${#gates[@]}" >> "$t"
else
  printf '| %d | none | all %d gates passed |\n' "$attempt" "${#gates[@]}" >> "$t"
fi

echo "attempt=$attempt failed=${#failed[@]} total=${#gates[@]}"
exit "$worst"
