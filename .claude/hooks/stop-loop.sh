#!/bin/bash
# Stop hook: CLAUDE.md「ループ協議」を強制する
# - 前回通過時からコードが変わっていれば check.sh を実行
# - 失敗: 停止をブロックしてエラーを返す（最大5回）
# - 5回目の失敗 / 同じエラーが2回連続: ブロックせず停止し、状況を表示
set -u
input=$(cat)
session=$(jq -r '.session_id // "default"' <<<"$input" | tr -cd 'A-Za-z0-9_-')
cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}" || exit 0

MAX_LOOPS=5
state_dir=.claude/.loop-state
mkdir -p "$state_dir"
state_file="$state_dir/${session:-default}"
passed_file="$state_dir/last-passed"

# コードの指紋（HEAD + 未コミット差分 + 未追跡の Swift ファイル）
fingerprint=$(
    {
        git rev-parse HEAD
        git diff HEAD -- '*.swift' project.yml .swift-format
        git ls-files --others --exclude-standard -- '*.swift' | while IFS= read -r f; do shasum "$f"; done
    } | shasum | cut -d' ' -f1
)
if [ -f "$passed_file" ] && [ "$(cat "$passed_file")" = "$fingerprint" ]; then
    exit 0
fi

out=$("$(dirname "$0")/check.sh" 2>&1)
rc=$?

if [ $rc -eq 0 ]; then
    echo "$fingerprint" >"$passed_file"
    rm -f "$state_file"
    jq -n --arg out "$out" '{systemMessage: ("✅ 全チェック通過\n" + $out)}'
    exit 0
fi

err_hash=$(echo "$out" | grep -v ': OK' | shasum | cut -d' ' -f1)
count=0
last_hash=""
if [ -f "$state_file" ]; then
    count=$(sed -n 1p "$state_file")
    last_hash=$(sed -n 2p "$state_file")
fi
count=$((count + 1))

if [ "$err_hash" = "$last_hash" ]; then
    rm -f "$state_file"
    jq -n --arg out "$out" \
        '{systemMessage: ("⛔ 同じエラーが2回連続したためループを停止しました。@fixer を呼んでください。\n" + $out)}'
    exit 0
fi

if [ "$count" -ge "$MAX_LOOPS" ]; then
    rm -f "$state_file"
    jq -n --arg out "$out" --arg n "$MAX_LOOPS" \
        '{systemMessage: ("⛔ ループ上限(" + $n + "回)に達したため停止しました。残っている問題:\n" + $out)}'
    exit 0
fi

printf '%s\n%s\n' "$count" "$err_hash" >"$state_file"
jq -n --arg out "$out" --arg n "$count" --arg max "$MAX_LOOPS" '{
    decision: "block",
    reason: ("チェック失敗（ループ " + $n + "/" + $max + "）。エラーを読んで原因を特定し、コードを修正してください。アサーション削除・テスト弱体化は禁止。\n\n" + $out)
}'
