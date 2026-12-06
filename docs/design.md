# TodoApp 設計書

macOS 向けの常駐型 TODO アプリ。グローバルホットキーでフローティングパネルを表示し、ジャンル別に TODO を登録・編集・完了する。

## 1. 技術スタック

| 項目 | 選定 |
|---|---|
| 対象OS | macOS 27 以上 |
| 言語 / UI | Swift 6 / SwiftUI（パネルは AppKit `NSPanel`） |
| 常駐形態 | メニューバー常駐（`LSUIElement`、Dock 非表示） |
| グローバルホットキー | [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)（アクセシビリティ権限不要） |
| データ保存 | Markdown ファイル（`~/.todoapp/todos.md`） |
| テスト | Swift Testing |
| ビルド | Xcode |
| 配布 | App Store 配布なし（個人利用）。App Sandbox は有効化し権限は最小限 |

## 2. 機能要件（MVP）

- ホットキー（初期値 `⌥Space`、設定画面で変更可）でパネルの表示/非表示を切替
- ジャンルの追加・名前変更・削除・折りたたみ
- ジャンル配下の TODO の追加・編集・完了（完了 = 削除）
- 変更のたびに Markdown ファイルへ保存
- メニューバーから パネルを開く / 設定 / 終了

## 3. 画面設計

### 3.1 パネル

```
┌──────────────────────────────────────────┐
│ ▼ 仕事                                     │
│     レポート提出                            │
│   ▸ 会議資料作成          ← フォーカス中     │
│     ＋                                      │
│ ▼ 買い物                                   │
│     牛乳                                    │
│     ＋                                      │
│ ▶ 趣味                    ← 折りたたみ中     │
│ ＋ ジャンル追加                              │
├──────────────────────────────────────────┤
│ ↑↓ 移動  ↵ 編集/新規  ⇧↵ 確定  ⌃⌫ 完了  esc 取消/閉じる │
└──────────────────────────────────────────┘
```

- 幅約 600px、画面中央やや上。枠なし・角丸・すりガラス背景
- 非アクティブ化（フォーカス喪失）で自動的に閉じる
- 他アプリ使用中でも最前面に表示し、即座にキー操作可能
- 各ジャンル配下の末尾（TODO が無い場合はジャンル直下）に「＋」行
- 一覧最下部に「＋ ジャンル追加」行

### 3.2 キー操作

| フォーカス位置 / 状態 | キー | 動作 |
|---|---|---|
| 通常時 | `↑` `↓` | ジャンル行・TODO行・＋行を移動（折りたたみ中の配下はスキップ） |
| 通常時 | `esc` | パネルを閉じる |
| TODO 行 | `↵` | 編集開始 |
| TODO 行 | `⌃⌫` | 完了（データから削除） |
| ＋ 行 | `↵` / クリック | TODO 新規入力開始（ジャンル末尾に追加） |
| ジャンル行 | `↵` | ジャンル名の編集開始 |
| ジャンル行 | `←` / `→` / ▼クリック | 折りたたむ / 展開する |
| ジャンル行 | `⌃⌫` | ジャンル削除（配下に TODO がある場合は確認ダイアログ） |
| ＋ ジャンル追加 行 | `↵` / クリック | ジャンル新規入力開始 |
| 編集中・新規入力中 | `⇧↵` | 確定して保存 |
| 編集中・新規入力中 | `↵` | 改行（TODO は複数行可） |
| 編集中・新規入力中 | `esc` | 保存せず終了（変更は破棄） |

- 空文字（空白のみ含む）での確定は行わない
- ジャンル名は 1 行（改行不可）

### 3.3 メニューバー

```
☑
 ├ パネルを開く   ⌥Space
 ├ 設定...        ⌘,
 └ 終了           ⌘Q
```

### 3.4 設定画面

- ホットキー変更（`KeyboardShortcuts.Recorder`）

## 4. アーキテクチャ

```
TodoApp.xcodeproj
├─ TodoApp/            … アプリ本体（UI・OS連携。薄く保つ）
│   ├─ AppDelegate        常駐・メニューバー・ホットキー登録
│   ├─ FloatingPanel      NSPanel
│   └─ Views/             SwiftUI
└─ Packages/TodoCore/  … ロジック（Swift Package、UI非依存）
    ├─ Models          Genre / TodoItem（Codable）
    ├─ TodoBoard       ジャンル・TODO の追加/編集/削除/折りたたみ
    ├─ PanelState      フォーカス位置と入力モードの状態遷移（キー入力 → 状態変化）
    ├─ TodoMarkdown    TodoBoard ⇔ Markdown 変換
    └─ Repository      保存プロトコル + Markdown ファイル実装（旧 JSON からの移行）
```

- キー操作仕様はすべて `PanelState` に集約する。キー入力を enum で受け取る純粋な状態遷移とし、`swift test` で UI なしに検証する
- View は `PanelState` / `TodoBoard` の描画とキー入力の転送のみを行う

## 5. データ保存

- 保存先: `~/.todoapp/todos.md`（ディレクトリ 700 / ファイル 600）
  - Claude 等の AI やエディタから直接読めるよう、Sandbox コンテナ外・Markdown 形式とする
  - App Sandbox は有効のまま、entitlement `temporary-exception.files.home-relative-path.read-write` で `/.todoapp/` のみ許可
- 書き込みはアトミック（一時ファイル書き込み → 置換）
- UTF-8 として読めない場合は上書きせず `todos.md.broken-<timestamp>` に退避して空状態で起動

```markdown
# TODO

## 仕事
- レポート提出
- 会議資料作成
  2行目以降は2スペースでインデント（空行は2スペースのみの行）

## 買い物 <!-- collapsed -->
```

- `## ` 見出し = ジャンル（記述順 = 表示順）、`- ` 項目 = TODO（記述順 = 表示順）
- 折りたたみ状態は見出し末尾の `<!-- collapsed -->` で表す
- ID は保存せず、読み込み時に採番する
- パースは寛容に行う（解釈できない行は無視、ジャンルより前の TODO は「未分類」ジャンルに入れる、末尾空白が消えた空行も TODO 内として扱う）

### 旧形式からの移行

v0.1 は Sandbox コンテナ内の JSON（`~/Library/Containers/local.todoapp.TodoApp/Data/Library/Application Support/TodoApp/todos.json`）に保存していた。
`todos.md` が無く旧 JSON がある場合は起動時に Markdown へ移行し、旧ファイルは `todos.json.migrated` に改名して残す。

## 6. 実装順序（TDD）

1. TodoCore: Models / TodoBoard / Repository
2. TodoCore: PanelState（キー操作仕様）
3. App: NSPanel + ホットキー + SwiftUI 画面
4. 設定画面・メニューバー

## 7. 後回し候補

- ログイン時の自動起動（`SMAppService`）
- ジャンル・TODO の並び替え
- 期限・優先度
