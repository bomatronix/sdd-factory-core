#!/usr/bin/env bash
# post-review.sh: post Gate D's result as a PR review (SF-011).
#
# Usage: post-review.sh REPO PR_NUMBER HEAD_SHA OUT_DIR
#
# Posts OUT_DIR/review.md as a COMMENT review on HEAD_SHA with OUT_DIR/comments.json as inline comments. If GitHub
# refuses the inline comments (a line outside the diff), posts the summary alone. Gate D passes or fails through
# its check, not through the review state, so a stale "changes requested" never blocks a later fix.
set -euo pipefail
(($# == 4)) || { sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }
repo="$1" pr="$2" sha="$3" out="$4"
body() { jq -n --rawfile b "$out/review.md" --arg sha "$sha" --slurpfile c "$1" \
  '{commit_id: $sha, event: "COMMENT", body: $b, comments: $c[0]}'; }
echo '[]' > "$out/no-comments.json"
if body "$out/comments.json" | gh api "repos/$repo/pulls/$pr/reviews" --input - >/dev/null 2>"$out/post.err"; then
  echo "Posted the Gate D review with $(jq length "$out/comments.json") inline comment(s)."
else
  body "$out/no-comments.json" | gh api "repos/$repo/pulls/$pr/reviews" --input - >/dev/null
  echo "Posted the Gate D review without inline comments ($(head -c 200 "$out/post.err"))."
fi
