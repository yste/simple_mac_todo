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
        let now = Date(timeIntervalSince1970: 1_000)
        try board.addTodo(to: genre, title: "A", now: now)
        try board.addTodo(to: genre, title: "B\n詳細", now: now)
        #expect(board.genres[0].todos.map(\.title) == ["A", "B\n詳細"])
        #expect(board.genres[0].todos[0].createdAt == now)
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
