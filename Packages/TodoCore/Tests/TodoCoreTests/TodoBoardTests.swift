import Foundation
import Testing

@testable import TodoCore

@Suite struct TodoBoardTests {
    @Test func ジャンルを追加すると末尾に並ぶ() throws {
        var board = TodoBoard()
        try board.addGenre(name: "仕事")
        try board.addGenre(name: "買い物")
        #expect(board.genres.map(\.name) == ["仕事", "買い物"])
    }

    @Test(arguments: ["", "  ", "\n", " \t "])
    func 空白のみの名前ではジャンルを追加できない(name: String) {
        var board = TodoBoard()
        #expect(throws: TodoBoardError.emptyText) {
            try board.addGenre(name: name)
        }
        #expect(board.genres.isEmpty)
    }

    @Test func ジャンル名を変更できる() throws {
        var board = TodoBoard()
        let id = try board.addGenre(name: "仕事")
        try board.renameGenre(id: id, to: "業務")
        #expect(board.genres.map(\.name) == ["業務"])
    }

    @Test func 空白のみの名前にはジャンル名を変更できない() throws {
        var board = TodoBoard()
        let id = try board.addGenre(name: "仕事")
        #expect(throws: TodoBoardError.emptyText) {
            try board.renameGenre(id: id, to: " ")
        }
        #expect(board.genres.map(\.name) == ["仕事"])
    }

    @Test func 存在しないジャンルは変更できない() {
        var board = TodoBoard()
        #expect(throws: TodoBoardError.notFound) {
            try board.renameGenre(id: UUID(), to: "業務")
        }
    }

    @Test func ジャンルを削除すると配下のTODOも消える() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        try board.addGenre(name: "買い物")
        try board.addTodo(to: work, title: "レポート提出")
        try board.removeGenre(id: work)
        #expect(board.genres.map(\.name) == ["買い物"])
    }

    @Test func ジャンルの折りたたみを設定できる() throws {
        var board = TodoBoard()
        let id = try board.addGenre(name: "仕事")
        try board.setCollapsed(true, genreID: id)
        #expect(board.genres[0].isCollapsed)
        try board.setCollapsed(false, genreID: id)
        #expect(!board.genres[0].isCollapsed)
    }

    @Test func TODOを追加するとジャンルの末尾に並ぶ() throws {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        try board.addTodo(to: genre, title: "A")
        try board.addTodo(to: genre, title: "B\n詳細")
        #expect(board.genres[0].todos.map(\.title) == ["A", "B\n詳細"])
    }

    @Test func 空白のみのTODOは追加できない() throws {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        #expect(throws: TodoBoardError.emptyText) {
            try board.addTodo(to: genre, title: " \n ")
        }
        #expect(board.genres[0].todos.isEmpty)
    }

    @Test func 存在しないジャンルにTODOは追加できない() {
        var board = TodoBoard()
        #expect(throws: TodoBoardError.notFound) {
            try board.addTodo(to: UUID(), title: "A")
        }
    }

    @Test func TODOを編集できる() throws {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        let todo = try board.addTodo(to: genre, title: "A")
        try board.updateTodo(id: todo, title: "A\n追記")
        #expect(board.genres[0].todos.map(\.title) == ["A\n追記"])
    }

    @Test func 空白のみにはTODOを編集できない() throws {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        let todo = try board.addTodo(to: genre, title: "A")
        #expect(throws: TodoBoardError.emptyText) {
            try board.updateTodo(id: todo, title: "")
        }
        #expect(board.genres[0].todos.map(\.title) == ["A"])
    }

    @Test func TODOを完了すると削除される() throws {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        let a = try board.addTodo(to: genre, title: "A")
        try board.addTodo(to: genre, title: "B")
        try board.completeTodo(id: a)
        #expect(board.genres[0].todos.map(\.title) == ["B"])
    }

    @Test func 存在しないTODOは編集も完了もできない() {
        var board = TodoBoard()
        #expect(throws: TodoBoardError.notFound) {
            try board.updateTodo(id: UUID(), title: "A")
        }
        #expect(throws: TodoBoardError.notFound) {
            try board.completeTodo(id: UUID())
        }
    }

    @Test func 改行を含むジャンル名は使えない() throws {
        var board = TodoBoard()
        #expect(throws: TodoBoardError.multilineGenreName) {
            try board.addGenre(name: "仕\n事")
        }
        let id = try board.addGenre(name: "仕事")
        #expect(throws: TodoBoardError.multilineGenreName) {
            try board.renameGenre(id: id, to: "業\r\n務")
        }
        #expect(board.genres.map(\.name) == ["仕事"])
    }
}

/// ファイルから読み直した（ID が振り直された）ボードに以前の ID を引き継ぐ
@Suite struct TodoBoardID引き継ぎTests {
    private func reparsed(_ board: TodoBoard) -> TodoBoard {
        TodoMarkdown.parse(TodoMarkdown.render(board))
    }

    @Test func 内容が同じなら以前のボードと等しくなる() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        try board.addTodo(to: work, title: "A")
        try board.addTodo(to: work, title: "B\n2行目")

        #expect(reparsed(board) != board)
        #expect(reparsed(board).adoptingIDs(from: board) == board)
    }

    @Test func 同じ名前のジャンルと同じタイトルのTODOはIDを引き継ぐ() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        let a = try board.addTodo(to: work, title: "A")
        var edited = board
        let added = try edited.addGenre(name: "趣味")
        try edited.addTodo(to: work, title: "C")
        try edited.addTodo(to: added, title: "D")

        let result = reparsed(edited).adoptingIDs(from: board)

        #expect(result.genres[0].id == work)
        #expect(result.genres[0].todos[0].id == a)
        #expect(result.genres.map(\.name) == ["仕事", "趣味"])
        #expect(result.genres[0].todos.map(\.title) == ["A", "C"])
    }

    @Test func 名前やタイトルが変わったものは新しいIDになる() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        let a = try board.addTodo(to: work, title: "A")
        var edited = board
        try edited.updateTodo(id: a, title: "A改")
        try edited.renameGenre(id: work, to: "業務")

        let result = reparsed(edited).adoptingIDs(from: board)

        #expect(result.genres[0].id != work)
        #expect(result.genres[0].todos[0].id != a)
        #expect(result.genres[0].name == "業務")
    }

    @Test func 同名が複数あれば先頭から順に対応付ける() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        let first = try board.addTodo(to: work, title: "同じ")
        let second = try board.addTodo(to: work, title: "同じ")

        let result = reparsed(board).adoptingIDs(from: board)

        #expect(result.genres[0].todos.map(\.id) == [first, second])
    }

    @Test func 別のジャンルへ移ったTODOは新しいIDになる() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        let home = try board.addGenre(name: "家")
        let a = try board.addTodo(to: work, title: "A")
        var edited = board
        try edited.completeTodo(id: a)
        try edited.addTodo(to: home, title: "A")

        let result = reparsed(edited).adoptingIDs(from: board)

        #expect(result.genres[1].todos[0].id != a)
    }
}
