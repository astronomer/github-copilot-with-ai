#!/usr/bin/env bash
# Gather PR metadata, diff, and prior conversation for Otto review.

set -euo pipefail

: "${GH_TOKEN:?}"
: "${PR_NUMBER:?}"
: "${BASE_SHA:?}"
: "${HEAD_SHA:?}"
: "${MAX_DIFF_LINES:=50000}"
: "${MAX_CONVERSATION_LINES:=2000}"
: "${OTTO_REVIEW_DIR:=/tmp/otto-review}"

mkdir -p "$OTTO_REVIEW_DIR"

gh pr view "$PR_NUMBER" \
  --json title,body,additions,deletions,changedFiles,author,baseRefName,headRefName \
  > "$OTTO_REVIEW_DIR/pr-meta.json"

# Prefer GitHub's PR diff, but fall back to a local git diff if needed.
if ! gh pr diff "$PR_NUMBER" > "$OTTO_REVIEW_DIR/diff.patch" 2>"$OTTO_REVIEW_DIR/diff.err"; then
  echo "::warning::gh pr diff failed; falling back to git diff. stderr:"
  cat "$OTTO_REVIEW_DIR/diff.err" >&2
  git diff "$BASE_SHA".."$HEAD_SHA" > "$OTTO_REVIEW_DIR/diff.patch"
fi

# Cap large diffs so the review stays within a predictable context budget.
read -r total_lines capped_lines < <(awk -v cap="$MAX_DIFF_LINES" -v capfile="$OTTO_REVIEW_DIR/diff.capped.patch" '
  { total++; if (NR <= cap) print > capfile }
  END { printf "%d %d\n", total, (total < cap ? total : cap) }
' "$OTTO_REVIEW_DIR/diff.patch")

echo "Diff: $total_lines lines total, $capped_lines passed to Otto (cap: $MAX_DIFF_LINES)"

if [[ "$total_lines" -eq 0 ]]; then
  echo "::error::Diff between $BASE_SHA..$HEAD_SHA is empty. Refusing to run Otto."
  exit 1
fi

conv="$OTTO_REVIEW_DIR/conversation.md"
: > "$conv"
{
  issue_comments=$(gh api "repos/$GITHUB_REPOSITORY/issues/$PR_NUMBER/comments" \
    --paginate --jq '. // []' 2>/dev/null || echo '[]')
  if [[ "$(jq 'length' <<<"$issue_comments")" -gt 0 ]]; then
    echo "## General PR comments"
    echo
    jq -r '.[] | "### @\(.user.login) — \(.created_at)\n\n\(.body)\n"' <<<"$issue_comments"
  fi

  reviews=$(gh api "repos/$GITHUB_REPOSITORY/pulls/$PR_NUMBER/reviews" \
    --paginate --jq '. // []' 2>/dev/null || echo '[]')
  reviews_with_body=$(jq '[.[] | select((.body // "") != "")]' <<<"$reviews")
  if [[ "$(jq 'length' <<<"$reviews_with_body")" -gt 0 ]]; then
    echo "## Past review summaries"
    echo
    jq -r '.[] | "### @\(.user.login) — \(.state) at \(.submitted_at // "?")\n\n\(.body)\n"' <<<"$reviews_with_body"
  fi

  inline=$(gh api "repos/$GITHUB_REPOSITORY/pulls/$PR_NUMBER/comments" \
    --paginate --jq '. // []' 2>/dev/null || echo '[]')
  if [[ "$(jq 'length' <<<"$inline")" -gt 0 ]]; then
    echo "## Inline review threads"
    echo
    jq -r '
      group_by(.in_reply_to_id // .id)
      | map(sort_by(.created_at))
      | .[]
      | "### " + .[0].path + ":" + ((.[0].line // .[0].original_line // 0) | tostring) + "\n"
        + ([.[] | "- **@" + .user.login + "** (" + .created_at + "): " + (.body | gsub("\n"; "\n  "))] | join("\n"))
        + "\n"
    ' <<<"$inline"
  fi
} > "$conv"

conv_lines=$(wc -l < "$conv" | tr -d ' ')
if [[ "$conv_lines" -gt "$MAX_CONVERSATION_LINES" ]]; then
  head -n "$MAX_CONVERSATION_LINES" "$conv" > "$conv.capped"
  mv "$conv.capped" "$conv"
  echo "Conversation: $conv_lines lines total, truncated to $MAX_CONVERSATION_LINES"
else
  echo "Conversation: $conv_lines lines"
fi
