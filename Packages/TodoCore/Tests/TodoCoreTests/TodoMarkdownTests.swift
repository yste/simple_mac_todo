import Foundation
import Testing

@testable import TodoCore

@Suite struct TodoMarkdownTests {
    private func makeBoard() throws -> TodoBoard {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        try board.addTodo(to: work, title: "レポート提出")
        try board.addTodo(to: work, title: "会議資料作成\n2行目\n\n4行目")
        let shopping = try board.addGenre(name: "買い物")
        try board.setCollapsed(true, genreID: shopping)
        return board
    }

    /// ID は保存しないため、内容だけを比較する
    private func contents(_ board: TodoBoard) -> [String] {
        board.genres.map { genre in
            "\(genre.name)|\(genre.isCollapsed)|" + genre.todos.map(\.title).joined(separator: "|")
        }
    }

    @Test func Markdownに書き出せる() throws {
        let text = TodoMarkdown.render(try makeBoard())
        // TODO 内の空行は「2スペースのみの行」になる（末尾空白はエディタで消えやすいので配列で記述）
        let expected = [
            "# TODO",
            "",
            "## 仕事",
            "- レポート提出",
            "- 会議資料作成",
            "  2行目",
            "  ",
            "  4行目",
            "",
            "## 買い物 <!-- collapsed -->",
            "",
        ].joined(separator: "\n")
        #expect(text == expected)
    }

    @Test func 書き出したものを読み込むと同じ内容になる() throws {
        let board = try makeBoard()
        let parsed = TodoMarkdown.parse(TodoMarkdown.render(board))
        #expect(contents(parsed) == contents(board))
    }

    @Test func 空のボードは見出しだけになり読み込むと空() {
        let text = TodoMarkdown.render(TodoBoard())
        #expect(text == "# TODO\n")
        #expect(TodoMarkdown.parse(text).genres.isEmpty)
    }

    @Test func 手書きのMarkdownを読み込める() {
        let text = """
            # TODO

            ## 仕事
            - A
              続き
            - B
            ## 空のジャンル
            ## 趣味 <!-- collapsed -->
            - 読書
            """
        #expect(
            contents(TodoMarkdown.parse(text)) == [
                "仕事|false|A\n続き|B",
                "空のジャンル|false|",
                "趣味|true|読書",
            ])
    }

    @Test func ジャンルより前のTODOは未分類ジャンルに入る() {
        let text = "- 迷子\n## 仕事\n- A\n"
        #expect(contents(TodoMarkdown.parse(text)) == ["未分類|false|迷子", "仕事|false|A"])
    }

    @Test func 空白のみの項目やジャンル名は読み飛ばす() {
        let text = "## 仕事\n- \n-   \n- A\n##   \n- B\n"
        #expect(contents(TodoMarkdown.parse(text)) == ["仕事|false|A|B"])
    }

    @Test func CRLFの改行も読み込める() {
        let text = "## 仕事\r\n- A\r\n  続き\r\n"
        #expect(contents(TodoMarkdown.parse(text)) == ["仕事|false|A\n続き"])
    }

    @Test func 末尾空白が消えたTODO内の空行も保たれる() {
        let text = "## 仕事\n- A\n  2行目\n\n  4行目\n\n- B\n"
        #expect(contents(TodoMarkdown.parse(text)) == ["仕事|false|A\n2行目\n\n4行目|B"])
    }

    /// claude/commands/todo.md が Claude に指示する追記方法（既存ジャンルの末尾へ追記・新ジャンルはファイル末尾へ）
    @Test func Claudeのスラッシュコマンドが追記した内容を読み込める() {
        let text = """
            # TODO

            ## 仕事 <!-- collapsed -->
            - A
            - 追記した
              2行目
            ## 買い物
            - 牛乳
            - 追記した2

            ## 小説ネタ
            - 何か考える
            """
        #expect(
            contents(TodoMarkdown.parse(text)) == [
                "仕事|true|A|追記した\n2行目", "買い物|false|牛乳|追記した2", "小説ネタ|false|何か考える",
            ])
    }
}
