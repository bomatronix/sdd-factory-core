#!/usr/bin/env bash
# blind-review.sh: Gate D. A fresh model reviews the PR diff against the pinned sources of truth only (SF-011).
#
# Usage: blind-review.sh FEATURE_ID HUB_DIR SPOKE_DIR BASE HEAD --out DIR
#
# HUB_DIR is a checkout of the hub at Hub-Spec-SHA; BASE..HEAD is the PR range in SPOKE_DIR. Writes to DIR:
# input.md (what the reviewer saw), raw-*.json, review.json, review.md, comments.json and `outcome` (pass, fail,
# empty, too-large or invalid). An empty diff is not sent to the reviewer. The reviewer is `claude -p` with no
# tools, run from an empty folder, model $REVIEWER_MODEL (default claude-sonnet-5-5); $REVIEWER_CMD replaces the
# whole command (reads the input on stdin).
# The schema goes to claude without its $schema/$id keys: the CLI's validator rejects the draft 2020-12 meta-schema.
# Output that fails schemas/blind-review.schema.json is retried once.
# Exit codes: 0 pass, empty, or too large for review (warning), 1 blocker findings, 2 usage error, 4 reviewer output invalid.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$CORE_DIR/scripts/lib/review.py"
usage() { sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
report() {  # report LEVEL MESSAGE
  if [[ "${GITHUB_ACTIONS:-}" == true && "$1" != PASS ]]; then
    local cmd=error; [[ "$1" == WARN ]] && cmd=warning
    echo "::$cmd title=Gate D blind review::$2"
  else
    echo "$1 Gate D: $2"
  fi
}

pos=() out=""
while (($#)); do
  case "$1" in
    --out) out="${2:?}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) pos+=("$1"); shift ;;
  esac
done
if ((${#pos[@]} != 5)) || [[ -z "$out" ]]; then usage >&2; exit 2; fi
fid="${pos[0]}" hub="${pos[1]}" spoke="${pos[2]}" base="${pos[3]}" head="${pos[4]}"
[[ -f "$hub/specs/$fid/spec.md" ]] || { echo "ERROR: $hub has no specs/$fid/spec.md" >&2; exit 2; }
mkdir -p "$out"
out="$(cd "$out" && pwd)"

git -C "$spoke" diff "$base...$head" > "$out/diff.patch"
if [[ ! -s "$out/diff.patch" ]]; then
  echo empty > "$out/outcome"
  printf '## Gate D blind review: nothing to review\n\nThe PR has no changes against its merge base.\n' > "$out/review.md"
  echo '[]' > "$out/comments.json"
  report PASS "empty diff, nothing to review"
  exit 0
fi
sizes="$(python3 -I "$HELPER" assemble "$fid" "$hub" "$spoke" "$out/diff.patch" "$out/input.md" "${REVIEWER_MAX_BYTES:-300000}")"
if grep -q '^too_large=true' <<<"$sizes"; then
  echo too-large > "$out/outcome"
  printf '## Gate D blind review: too large for review\n\nThe review input is %s bytes, over the %s-byte limit. A human must review this PR.\n' \
    "$(sed -n 's/^size=//p' <<<"$sizes")" "${REVIEWER_MAX_BYTES:-300000}" > "$out/review.md"
  echo '[]' > "$out/comments.json"
  report WARN "too large for review ($(sed -n 's/^size=//p' <<<"$sizes") bytes); a human must review"
  exit 0
fi

review_once() {  # review_once N
  if [[ -n "${REVIEWER_CMD:-}" ]]; then
    bash -c "$REVIEWER_CMD" < "$out/input.md" > "$out/raw-$1.json" || true
  else
    local empty; empty="$(mktemp -d)"
    (cd "$empty" && claude -p --model "${REVIEWER_MODEL:-claude-sonnet-5-5}" --tools "" --output-format json \
      --json-schema "$(jq -c 'del(."$schema", ."$id")' "$CORE_DIR/schemas/blind-review.schema.json")" --no-session-persistence \
      --strict-mcp-config < "$out/input.md") > "$out/raw-$1.json" 2> "$out/stderr-$1.txt" || true
    [[ -s "$out/raw-$1.json" ]] || cat "$out/stderr-$1.txt" > "$out/raw-$1.json"
  fi
  python3 -I "$HELPER" parse "$out/raw-$1.json" "$out/review.json" | tee "$out/parse-$1.txt"
  [[ "$(head -n1 "$out/parse-$1.txt")" == valid ]]
}

if ! review_once 1 && ! review_once 2; then
  echo invalid > "$out/outcome"
  {
    printf '## Gate D blind review: reviewer output invalid\n\nThe reviewer did not return a valid review twice. Re-run the gates, or a human reviews this PR.\n\n'
    # shellcheck disable=SC2016 # Markdown code fences, not expansions
    printf '<details><summary>Diagnostics (last attempt)</summary>\n\n```\n%s\n\nraw output, first 1500 bytes:\n%s\n```\n</details>\n' \
      "$(cat "$out/parse-2.txt" 2>/dev/null)" "$(head -c 1500 "$out/raw-2.json" 2>/dev/null | tr -d '`')"
  } > "$out/review.md"
  echo '[]' > "$out/comments.json"
  report FAIL "reviewer output invalid (failed the schema twice)"
  exit 4
fi

blockers="$(python3 -I "$HELPER" render "$out/review.json" "$out/review.md" "$out/comments.json" | sed -n 's/^blockers=//p')"
if ((blockers > 0)); then
  echo fail > "$out/outcome"
  report FAIL "$blockers blocker finding(s); see the PR review"
  exit 1
fi
echo pass > "$out/outcome"
report PASS "no blocker findings"
