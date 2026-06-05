"""Keep only Otto inline comments that GitHub can anchor to PR diff lines.

GitHub rejects an entire review payload if any inline comment points outside a
valid diff hunk. Filtering first keeps the review workflow reliable while still
preserving top-level feedback.
"""

from __future__ import annotations

import json
import re
import sys
from typing import Any


def parse_diff_valid_lines(diff_text: str) -> dict[str, set[int]]:
    valid: dict[str, set[int]] = {}
    current_file: str | None = None
    new_line = 0

    for raw in diff_text.splitlines():
        if raw.startswith("+++ b/"):
            current_file = raw[6:]
            valid.setdefault(current_file, set())
        elif raw.startswith("@@ "):
            m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@", raw)
            if m:
                new_line = int(m.group(1)) - 1
        elif current_file is not None:
            if raw.startswith("+"):
                new_line += 1
                valid[current_file].add(new_line)
            elif raw.startswith("-"):
                pass
            elif raw.startswith(" "):
                new_line += 1
                valid[current_file].add(new_line)

    return valid


def filter_comments(
    comments: list[dict[str, Any]],
    valid: dict[str, set[int]],
) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for c in comments:
        file = c.get("file") or c.get("path") or ""
        line = c.get("line")
        start_line = c.get("start_line")

        if not file or line is None:
            continue

        file_valid = valid.get(file, set())

        if line not in file_valid:
            continue

        result = dict(c)
        if start_line is not None and start_line not in file_valid:
            result.pop("start_line", None)

        out.append(result)

    return out


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: filter-comments.py <diff_file>", file=sys.stderr)
        return 2

    diff_path = sys.argv[1]
    try:
        diff_text = open(diff_path).read()
    except OSError as e:
        print(f"Cannot read diff: {e}", file=sys.stderr)
        return 1

    valid = parse_diff_valid_lines(diff_text)

    try:
        result = json.load(sys.stdin)
    except json.JSONDecodeError as e:
        print(f"Cannot parse review-result JSON: {e}", file=sys.stderr)
        return 1

    original = result.get("comments") or []
    filtered = filter_comments(original, valid)

    dropped = len(original) - len(filtered)
    if dropped:
        print(
            f"filter-comments: dropped {dropped}/{len(original)} comment(s) "
            "whose line numbers are outside diff hunks",
            file=sys.stderr,
        )

    result["comments"] = filtered
    json.dump(result, sys.stdout)
    return 0


if __name__ == "__main__":
    sys.exit(main())
