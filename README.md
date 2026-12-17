# TodoApp

macOS のメニューバーに常駐するシンプルな TODO アプリです。
グローバルホットキーでフローティングパネルを呼び出し、ジャンル別に TODO を登録・編集・完了できます。

```
┌──────────────────────────────────────────┐
│                  ━━━                       │
│ ▼ 仕事                                     │
│     レポート提出                            │
│     会議資料作成                            │
│     ＋                                      │
│ ▶ 買い物                                   │
│ ＋ ジャンル追加                              │
├──────────────────────────────────────────┤
│ ↑↓ 移動 ←→ 折りたたみ ↵ 編集/新規 ⇧↵ 確定 ⌃⌫ 完了/削除 ⌘Z 取り消し esc 閉じる │
└──────────────────────────────────────────┘
```

## 特徴

- ホットキー（初期値 `⌥Space`）でどのアプリからでもパネルを表示
- ジャンルごとに TODO を管理（ジャンルは折りたたみ可）
- キーボードだけで操作可能（マウス操作にも対応）
- TODO は複数行で入力可能
- パネルの位置・サイズはドラッグで変更でき、次回も同じ位置・サイズで表示
- データはローカルの Markdown ファイルに保存（ネットワーク通信なし）。Claude などの AI やエディタからそのまま読める

## 動作環境

- macOS 27 以上
- Xcode 27 以上（ビルドする場合）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（ビルドする場合）

## ビルドと起動

```sh
# XcodeGen が未導入の場合
brew install xcodegen

# Xcode プロジェクトを生成（.xcodeproj は生成物のため git 管理外）
xcodegen generate

# ビルド
xcodebuild -project TodoApp.xcodeproj -scheme TodoApp -configuration Release -derivedDataPath build build

# 起動
open build/Build/Products/Release/TodoApp.app
```

Xcode で開発する場合は `xcodegen generate` の後に `open TodoApp.xcodeproj` で開いてください。
`project.yml` を変更したときは `xcodegen generate` を再実行します。

起動するとメニューバーにアイコン（☑）が表示されます。Dock には表示されません。

## 使い方

### メニューバー

| 項目 | 動作 |
|---|---|
| パネルを開く | パネルを表示 |
| 設定... (`⌘,`) | ホットキーの変更、メモ（iCloud）への書き出しの有効/無効 |
| 終了 (`⌘Q`) | アプリを終了 |

### パネルのキー操作

| フォーカス位置 / 状態 | キー | 動作 |
|---|---|---|
| 通常時 | `↑` `↓` | 行を移動 |
| 通常時 | `esc` | パネルを閉じる |
| 通常時 | `⌘Z` | 直前の完了・削除を取り消す |
| TODO 行 | `↵` | 編集開始 |
| TODO 行 | `⌃⌫` | 完了（削除） |
| ＋ 行 | `↵` / クリック | TODO を新規入力 |
| ジャンル行 | `↵` | ジャンル名を編集 |
| ジャンル行 | `←` / `→` / ▼ クリック | 折りたたむ / 展開する |
| ジャンル行 | `⌃⌫` | ジャンル削除（TODO がある場合は確認後、`↵` で削除 / `esc` でキャンセル） |
| ＋ ジャンル追加 行 | `↵` / クリック | ジャンルを新規入力 |
| 編集中・新規入力中 | `⇧↵` | 確定して保存 |
| 編集中・新規入力中 | `↵` | 改行（TODO のみ） |
| 編集中・新規入力中 | `esc` | 保存せずに終了 |

- TODO・ジャンルの新規入力で `#小説ネタ 何か考える` のように書いて確定すると、ジャンル「小説ネタ」（無ければ作成）に TODO を登録できます
- パネルの外をクリックすると閉じます
- 上端のつまみ・下部のヒント欄をドラッグで移動、パネルの端・角をドラッグでサイズ変更できます

## データの保存場所

```
~/.todoapp/todos.md
```

```markdown
# TODO

## 仕事
- レポート提出
- 会議資料作成
  2行目以降は2スペースでインデント

## 買い物 <!-- collapsed -->
```

- Claude Code などから `~/.todoapp/todos.md` を読めば TODO の内容を把握できます
- 外部（Claude やエディタ）で `todos.md` を書き換えると、パネルに自動で反映されます
  - 編集中の項目が外部で変更・削除された場合は、編集を中止してパネル下部に通知します
- App Sandbox は有効のまま、`~/.todoapp/` のみ読み書きを許可しています
- 書き込みはアトミックで、ファイルのパーミッションは `600` です
- UTF-8 として読めない場合は `todos.md.broken-<日時>` に退避し、空の状態で起動します
- 設定で「メモ（iCloud）にも書き出す」を有効にすると、同じ内容をメモアプリのノート（タイトル `# TODO`）にも書き出します。iPhone などから閲覧できます
  - 一方向の書き出しです。メモ側で編集しても取り込まれず、次の保存で上書きされます
  - 初回に「TodoApp が "メモ" を制御しようとしています」という許可を求められます
- v0.1 の保存先（Sandbox コンテナ内の `todos.json`）にデータがある場合は、初回起動時に自動で移行します（旧ファイルは `todos.json.migrated` として残ります）

## Claude から TODO を追加する

スラッシュコマンド `/todo` で Claude Code から追加できます（パネルに自動で反映されます）。

```sh
# 導入（どのプロジェクトからでも使えるようユーザーのコマンドにリンクする）
mkdir -p ~/.claude/commands
ln -s "$PWD/claude/commands/todo.md" ~/.claude/commands/todo.md
```

```
/todo #小説ネタ 何か考える    # ジャンル「小説ネタ」に追加（無ければ作成）
/todo 牛乳を買う             # 内容に合う既存ジャンルに追加（無ければ「未分類」）
```

`~/.claude/CLAUDE.md` に保存場所（`~/.todoapp/todos.md`）を書いておくと、「TODO に追加して」と頼むだけでも追加できます。

## 開発

### 構成

```
.
├── project.yml              # XcodeGen 定義
├── .swift-format            # lint 設定
├── .github/workflows/ci.yml # CI（lint / test / build）
├── .claude/                 # Claude Code 設定
│   ├── settings.json          hook・実行許可
│   ├── hooks/                 check.sh（全チェック）・Stop / PostToolUse hook
│   └── agents/fixer.md        修正専門エージェント
├── TodoApp/                 # アプリ本体（UI・OS 連携）
│   ├── TodoApp.swift          エントリポイント・メニューバー・ホットキー登録
│   ├── PanelController.swift  フローティングパネルとキー入力の転送
│   ├── PanelStore.swift       状態の保持と保存・外部変更の再読み込み
│   ├── DirectoryWatcher.swift `~/.todoapp/` の変更監視（FSEvents）
│   ├── NotesSync.swift        メモアプリへの書き出し（AppleScript）
│   └── Views/                 SwiftUI ビュー
├── Packages/TodoCore/       # ロジック（UI 非依存の Swift Package）
│   ├── Sources/TodoCore/
│   │   ├── Models.swift         Genre / TodoItem
│   │   ├── TodoBoard.swift      ジャンル・TODO の操作
│   │   ├── PanelState.swift     キー操作の状態遷移
│   │   ├── QuickEntry.swift     1行登録（#ジャンル 内容）の解釈
│   │   ├── TodoMarkdown.swift   TodoBoard ⇔ Markdown 変換
│   │   ├── NotesMirror.swift    メモアプリへの書き出し（本文生成・ノート ID 管理）
│   │   ├── MarkdownFileTodoRepository.swift  Markdown ファイルへの保存・旧 JSON からの移行
│   │   ├── TodoRepository.swift 保存プロトコル・旧 JSON 形式の読み込み
│   │   └── SecureFile.swift     アトミック書き込み・権限設定・破損ファイルの退避
│   └── Tests/TodoCoreTests/
├── claude/commands/todo.md  # Claude Code 用の追加コマンド（/todo）
└── docs/design.md           # 設計書
```

キー操作の仕様は `PanelState` に集約されており、UI を起動せずにテストできます。

### テスト

```sh
cd Packages/TodoCore
swift test
```

### CI

GitHub Actions（`.github/workflows/ci.yml`）で、`main` への push とプルリクエストごとに次を実行します（ランナー: `xcode-27` = macOS 27 + Xcode 27.2）。

1. lint（`swift format lint --strict`）
2. テスト（`swift test`）
3. アプリのビルド（プロジェクト内のコンパイラ警告もエラー扱い）

ローカルでは `.claude/hooks/check.sh` で同等のチェックを実行できます。

### 使用ライブラリ

- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) — グローバルホットキー（アクセシビリティ権限不要）

## 設計

詳細は [docs/design.md](docs/design.md) を参照してください。
