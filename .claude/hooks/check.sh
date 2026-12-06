#!/bin/bash
# 全チェック: lint + テスト + 型チェック(アプリ全体のビルド)
# 出力: 各チェックの OK / FAILED と失敗内容。全通過で exit 0、1つでも失敗で exit 1
set -u
cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}" || exit 1

status=0
SOURCES=(TodoApp Packages/TodoCore/Sources Packages/TodoCore/Tests)

report() { # name rc detail
    if [ "$2" -eq 0 ]; then
        echo "### $1: OK${3:+ ($3)}"
    else
        echo "### $1: FAILED"
        echo "$3" | head -n 60
        status=1
    fi
}

# 1. lint
out=$(swift format lint --strict -r "${SOURCES[@]}" 2>&1)
rc=$?
report "lint (swift format)" $rc "$(echo "$out" | sed "s#$PWD/##")"

# 2. テスト
out=$(cd Packages/TodoCore && swift test 2>&1)
rc=$?
if [ $rc -eq 0 ]; then
    report "test (swift test)" 0 "$(echo "$out" | grep -E '✔ Test run' | sed -E 's/ after [0-9.]+ seconds//')"
else
    report "test (swift test)" 1 "$(echo "$out" | grep -E 'error:|✘' | sed -E "s#$PWD/##; s/ after [0-9.]+ seconds//")"
fi

# 3. 型チェック（警告もエラー扱い）
if [ ! -f TodoApp.xcodeproj/project.pbxproj ] || [ project.yml -nt TodoApp.xcodeproj/project.pbxproj ]; then
    xcodegen generate --quiet >/dev/null 2>&1
fi
out=$(xcodebuild -project TodoApp.xcodeproj -scheme TodoApp -configuration Debug -derivedDataPath build build 2>&1)
rc=$?
diag=$(echo "$out" | grep -E '^/.*: (error|warning):' | sed "s#$PWD/##" | sort -u)
if [ $rc -eq 0 ] && [ -z "$diag" ]; then
    report "typecheck (xcodebuild)" 0
else
    report "typecheck (xcodebuild)" 1 "${diag:-$(echo "$out" | grep -E 'error' | head -n 20)}"
fi

exit $status
