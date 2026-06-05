#!/usr/bin/env bash
# Post Otto's structured review result back to the pull request.

set -euo pipefail

: "${GH_TOKEN:?}"
: "${PR_NUMBER:?}"
: "${BASE_SHA:?}"
: "${HEAD_SHA:?}"
: "${RESULT_FILE:?}"
: "${ACTION_PATH:?}"
: "${OTTO_REVIEW_DIR:=/tmp/otto-review}"

if [[ ! -s "$RESULT_FILE" ]]; then
  echo "::error::Review-result file is missing or empty: $RESULT_FILE"
  exit 1
fi

result_json="$(cat "$RESULT_FILE")"

if ! printf '%s' "$result_json" | jq empty 2>/dev/null; then
  echo "::error::Review-result file does not contain valid JSON."
  echo "--- contents ---"
  cat "$RESULT_FILE"
  echo "--- end ---"
  exit 1
fi

review_action=$(jq -r '.verdict // "comment"' <<<"$result_json")
summary=$(jq -r '.summary // ""' <<<"$result_json")
reasoning=$(jq -r '.reasoning // ""' <<<"$result_json")

mapfile -t changed_files < <(git diff --name-only "$BASE_SHA".."$HEAD_SHA")
if [[ ${#changed_files[@]} -eq 0 ]]; then
  echo "::error::No changed files between $BASE_SHA..$HEAD_SHA. Refusing to post a review."
  exit 1
fi
changed_csv=$(printf '%s\n' "${changed_files[@]}" | jq -R . | jq -sc .)

# GitHub inline comments must target lines that appear in the PR diff.
result_json="$(python3 "$ACTION_PATH/scripts/filter-comments.py" \
  "$OTTO_REVIEW_DIR/diff.capped.patch" \
  <<<"$result_json")"

inline_comments=$(jq -c --argjson changed "$changed_csv" '
  [(.comments // [])[]
    | select(.file != null and .file != "" and .line != null and (.file | IN($changed[])))
    | . as $c
    | {
        path: $c.file,
        line: $c.line,
        body: (
          if ($c.suggestion // "") != ""
          then ($c.body // "") + "\n\n```suggestion\n" + $c.suggestion + "\n```"
          else ($c.body // "")
          end
        )
      }
    + (if ($c.start_line // null) != null and $c.start_line < $c.line
       then {start_line: $c.start_line, start_side: "RIGHT", side: "RIGHT"}
       else {side: "RIGHT"}
       end)
  ]
' <<<"$result_json")

inline_count=$(jq 'length' <<<"$inline_comments")

case "$review_action" in
  request_changes)      event="REQUEST_CHANGES" ;;
  *)                    event="COMMENT" ;;
esac

body_file="$OTTO_REVIEW_DIR/review-body.md"
payload_file="$OTTO_REVIEW_DIR/review-payload.json"

{
  echo "### Otto Reviewer"
  echo
  if [[ -n "$summary" ]]; then echo "$summary"; echo; fi
  if [[ -n "$reasoning" ]]; then echo "$reasoning"; echo; fi
} > "$body_file"

echo "review_action=$review_action event=$event inline=$inline_count"

build_payload() {
  if [[ "$1" == "with-comments" && "$inline_count" -gt 0 ]]; then
    jq -nc --arg event "$event" --arg sha "$HEAD_SHA" \
          --rawfile body "$body_file" --argjson comments "$inline_comments" \
          '{event: $event, body: $body, commit_id: $sha, comments: $comments}' \
          > "$payload_file"
  else
    jq -nc --arg event "$event" --arg sha "$HEAD_SHA" \
          --rawfile body "$body_file" \
          '{event: $event, body: $body, commit_id: $sha}' \
          > "$payload_file"
  fi
}

post_review() {
  gh api "repos/$GITHUB_REPOSITORY/pulls/$PR_NUMBER/reviews" \
    --method POST --input "$payload_file"
}

# If inline anchoring fails, preserve the feedback in the top-level review body.
build_payload with-comments
if ! post_review 2>"$OTTO_REVIEW_DIR/api-err"; then
  echo "::warning::Review API call failed; retrying without inline comments and falling back to bullet list in the body."
  cat "$OTTO_REVIEW_DIR/api-err" >&2
  if [[ "$inline_count" -gt 0 ]]; then
    {
      echo
      echo "## Comments (inline anchoring failed)"
      echo
      jq -r '
        .[]
        | "- `" + .path + ":" + (.line | tostring) + "` — " + (.body // "")
      ' <<<"$inline_comments"
    } >> "$body_file"
  fi
  build_payload without-comments
  post_review
fi
