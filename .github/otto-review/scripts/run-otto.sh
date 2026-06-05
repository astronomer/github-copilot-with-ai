#!/usr/bin/env bash
# Run Otto through the Astro CLI and extract a structured review result.
# This step intentionally does not receive the GitHub token used to post reviews.

set -euo pipefail

: "${ASTRO_API_TOKEN:?}"
: "${ASTRO_ORGANIZATION:?}"
: "${ASTRO_CLI_PATH:?}"
: "${ACTION_PATH:?}"
: "${OTTO_REVIEW_DIR:=/tmp/otto-review}"

mkdir -p "$OTTO_REVIEW_DIR"

otto_args=(
  otto
  --mode json
  --no-session
  --skip-permissions
  --persona reviewer
)

prompt_file="$OTTO_REVIEW_DIR/user-prompt.txt"
if [[ ! -s "$prompt_file" ]]; then
  echo "::error::User prompt file is empty or missing: $prompt_file"
  exit 1
fi
prompt="$(cat "$prompt_file")"

echo "::group::Otto run"
set +e
"$ASTRO_CLI_PATH" "${otto_args[@]}" "$prompt" \
  > "$OTTO_REVIEW_DIR/otto-stdout.jsonl" \
  2> "$OTTO_REVIEW_DIR/otto-stderr.log"
otto_exit=$?
set -e
echo "Otto exited with $otto_exit"
echo "--- last 50 stderr lines ---"
tail -n 50 "$OTTO_REVIEW_DIR/otto-stderr.log" || true
echo "--- end ---"
echo ::endgroup::

if [[ "$otto_exit" -ne 0 ]]; then
  echo "::error::Otto exited non-zero ($otto_exit). See the 'Otto run' group above."
  head -n 5 "$OTTO_REVIEW_DIR/otto-stdout.jsonl" >&2 || true
  exit "$otto_exit"
fi

# Otto emits JSONL in automation mode; extract the final reviewer payload.
python3 "$ACTION_PATH/scripts/extract-result.py" \
  < "$OTTO_REVIEW_DIR/otto-stdout.jsonl" \
  > "$OTTO_REVIEW_DIR/otto-result.json"

if [[ ! -s "$OTTO_REVIEW_DIR/otto-result.json" ]]; then
  echo "::error::Could not find a structured review result in Otto's output."
  echo "--- last 50 stdout lines ---"
  tail -n 50 "$OTTO_REVIEW_DIR/otto-stdout.jsonl" >&2 || true
  echo "--- end ---"
  exit 1
fi

echo "Extracted review result: $(wc -c < "$OTTO_REVIEW_DIR/otto-result.json") bytes"
