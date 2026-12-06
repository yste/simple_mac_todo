#!/bin/bash
# PostToolUse hook: 編集した Swift ファイルを即時 lint し、違反を Claude に返す（exit 2）
set -u
root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"
file=$(jq -r '.tool_input.file_path // .tool_response.filePath // empty')

case "$file" in
    "$root"/*.swift) ;;
    *) exit 0 ;;
esac
[ -f "$file" ] || exit 0

out=$(swift format lint --strict --configuration "$root/.swift-format" "$file" 2>&1) && exit 0
{
    echo "swift format lint 違反（swift format format -i \"$file\" で自動修正可）:"
    echo "$out" | sed "s#$root/##"
} >&2
exit 2
