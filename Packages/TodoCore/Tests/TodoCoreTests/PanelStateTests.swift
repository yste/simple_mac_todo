import Foundation
import Testing

@testable import TodoCore

/// 仕事: [A, B] / 買い物: [] の状態を作る
private struct Fixture {
    var state: PanelState
    let work: Genre.ID
    let shopping: Genre.ID
    let a: TodoItem.ID
    let b: TodoItem.ID

    init() throws {
        var board = TodoBoard()
        work = try board.addGenre(name: "仕事")
        shopping = try board.addGenre(name: "買い物")
        a = try board.addTodo(to: work, title: "A")
        b = try board.addTodo(to: work, title: "B")
        state = PanelState(board: board)
    }
}

@Suite struct PanelState移動Tests {
    @Test func 行はジャンル_TODO_追加の順に並びジャンル追加行が最後() throws {
        let f = try Fixture()
        #expect(
            f.state.rows == [
                .genre(f.work), .todo(f.a), .todo(f.b), .addTodo(genre: f.work),
                .genre(f.shopping), .addTodo(genre: f.shopping),
                .addGenre,
            ])
    }

    @Test func 初期フォーカスは先頭行() throws {
        let f = try Fixture()
        #expect(f.state.focus == .genre(f.work))
    }

    @Test func 下キーと上キーで移動し端で止まる() throws {
        var f = try Fixture()
        f.state.handle(.up)
        #expect(f.state.focus == .genre(f.work))
        f.state.handle(.down)
        #expect(f.state.focus == .todo(f.a))
        for _ in 0..<10 { f.state.handle(.down) }
        #expect(f.state.focus == .addGenre)
        f.state.handle(.up)
        #expect(f.state.focus == .addTodo(genre: f.shopping))
    }

    @Test func ジャンル行で左キーを押すと折りたたみ配下の行が消える() throws {
        var f = try Fixture()
        let effect = f.state.handle(.left)
        #expect(effect == .boardChanged)
        #expect(f.state.board.genres[0].isCollapsed)
        #expect(f.state.rows == [.genre(f.work), .genre(f.shopping), .addTodo(genre: f.shopping), .addGenre])
        f.state.handle(.down)
        #expect(f.state.focus == .genre(f.shopping))
    }

    @Test func ジャンル行で右キーを押すと展開する() throws {
        var f = try Fixture()
        f.state.handle(.left)
        let effect = f.state.handle(.right)
        #expect(effect == .boardChanged)
        #expect(!f.state.board.genres[0].isCollapsed)
        #expect(f.state.rows.count == 7)
    }

    @Test func 通常時のescはパネルを閉じる() throws {
        var f = try Fixture()
        #expect(f.state.handle(.escape) == .closePanel)
    }
}

@Suite struct PanelStateTODOTests {
    @Test func TODO行でEnterを押すと元の内容で編集モードになる() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.a))
        #expect(f.state.handle(.enter) == .none)
        #expect(f.state.mode == .editing(.todo(f.a)))
        #expect(f.state.editingText == "A")
    }

    @Test func 編集中にShiftEnterで確定する() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.a))
        f.state.handle(.enter)
        f.state.editingText = "A\n追記"
        #expect(f.state.handle(.shiftEnter) == .boardChanged)
        #expect(f.state.mode == .browsing)
        #expect(f.state.board.genres[0].todos[0].title == "A\n追記")
        #expect(f.state.focus == .todo(f.a))
    }

    @Test func 空白のみでは確定せず編集モードのまま() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.a))
        f.state.handle(.enter)
        f.state.editingText = "  "
        #expect(f.state.handle(.shiftEnter) == .none)
        #expect(f.state.mode == .editing(.todo(f.a)))
        #expect(f.state.board.genres[0].todos[0].title == "A")
    }

    @Test func 編集中のescは変更を破棄しパネルは閉じない() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.a))
        f.state.handle(.enter)
        f.state.editingText = "変更"
        #expect(f.state.handle(.escape) == .none)
        #expect(f.state.mode == .browsing)
        #expect(f.state.board.genres[0].todos[0].title == "A")
    }

    @Test func 編集中は移動キーと完了キーを無視する() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.a))
        f.state.handle(.enter)
        for key in [PanelKey.up, .down, .left, .right, .enter, .ctrlBackspace] {
            #expect(f.state.handle(key) == .none)
        }
        #expect(f.state.focus == .todo(f.a))
        #expect(f.state.mode == .editing(.todo(f.a)))
        #expect(f.state.board.genres[0].todos.count == 2)
    }

    @Test func 追加行でEnterを押すと空の新規入力になり確定で末尾に追加しフォーカスは追加行のまま() throws {
        var f = try Fixture()
        f.state.setFocus(.addTodo(genre: f.work))
        f.state.handle(.enter)
        #expect(f.state.mode == .editing(.newTodo(genre: f.work)))
        #expect(f.state.editingText == "")
        f.state.editingText = "C"
        #expect(f.state.handle(.shiftEnter) == .boardChanged)
        #expect(f.state.board.genres[0].todos.map(\.title) == ["A", "B", "C"])
        #expect(f.state.mode == .browsing)
        #expect(f.state.focus == .addTodo(genre: f.work))
    }

    @Test func 新規入力中のescは保存しない() throws {
        var f = try Fixture()
        f.state.setFocus(.addTodo(genre: f.shopping))
        f.state.handle(.enter)
        f.state.editingText = "牛乳"
        #expect(f.state.handle(.escape) == .none)
        #expect(f.state.board.genres[1].todos.isEmpty)
        #expect(f.state.mode == .browsing)
    }

    @Test func TODO行でCtrlBackspaceを押すと完了し次の行にフォーカス() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.a))
        #expect(f.state.handle(.ctrlBackspace) == .boardChanged)
        #expect(f.state.board.genres[0].todos.map(\.title) == ["B"])
        #expect(f.state.focus == .todo(f.b))
    }

    @Test func 追加行のクリックで新規入力になる() throws {
        var f = try Fixture()
        f.state.activate(.addTodo(genre: f.shopping))
        #expect(f.state.focus == .addTodo(genre: f.shopping))
        #expect(f.state.mode == .editing(.newTodo(genre: f.shopping)))
    }
}

@Suite struct PanelStateジャンルTests {
    @Test func ジャンル行でEnterを押すと名前編集になり確定で変更される() throws {
        var f = try Fixture()
        f.state.handle(.enter)
        #expect(f.state.mode == .editing(.genreName(f.work)))
        #expect(f.state.editingText == "仕事")
        f.state.editingText = "業務"
        #expect(f.state.handle(.shiftEnter) == .boardChanged)
        #expect(f.state.board.genres[0].name == "業務")
        #expect(f.state.focus == .genre(f.work))
    }

    @Test func 改行を含むジャンル名では確定しない() throws {
        var f = try Fixture()
        f.state.handle(.enter)
        f.state.editingText = "業\n務"
        #expect(f.state.handle(.shiftEnter) == .none)
        #expect(f.state.mode == .editing(.genreName(f.work)))
    }

    @Test func ジャンル追加行で新規入力し確定すると末尾に追加され新ジャンルの追加行にフォーカス() throws {
        var f = try Fixture()
        f.state.setFocus(.addGenre)
        f.state.handle(.enter)
        #expect(f.state.mode == .editing(.newGenre))
        #expect(f.state.editingText == "")
        f.state.editingText = "趣味"
        #expect(f.state.handle(.shiftEnter) == .boardChanged)
        let hobby = try #require(f.state.board.genres.last)
        #expect(hobby.name == "趣味")
        #expect(f.state.focus == .addTodo(genre: hobby.id))
    }

    @Test func 空のジャンルはCtrlBackspaceで即削除される() throws {
        var f = try Fixture()
        f.state.setFocus(.genre(f.shopping))
        #expect(f.state.handle(.ctrlBackspace) == .boardChanged)
        #expect(f.state.board.genres.map(\.name) == ["仕事"])
        #expect(f.state.focus == .addGenre)
    }

    @Test func TODOがあるジャンルの削除は確認待ちになり承認で削除される() throws {
        var f = try Fixture()
        #expect(f.state.handle(.ctrlBackspace) == .none)
        #expect(f.state.mode == .confirmingGenreDeletion(f.work))
        #expect(f.state.board.genres.count == 2)

        #expect(f.state.confirmGenreDeletion() == .boardChanged)
        #expect(f.state.board.genres.map(\.name) == ["買い物"])
        #expect(f.state.mode == .browsing)
        #expect(f.state.focus == .genre(f.shopping))
    }

    @Test func 削除確認はescでキャンセルでき他のキーは無視される() throws {
        var f = try Fixture()
        f.state.handle(.ctrlBackspace)
        #expect(f.state.handle(.down) == .none)
        #expect(f.state.focus == .genre(f.work))
        #expect(f.state.handle(.escape) == .none)
        #expect(f.state.mode == .browsing)
        #expect(f.state.board.genres.count == 2)
    }

    @Test func 確認待ちでないときの承認は何もしない() throws {
        var f = try Fixture()
        #expect(f.state.confirmGenreDeletion() == .none)
        #expect(f.state.board.genres.count == 2)
    }

    @Test func 折りたたみボタンのクリックで切り替わり配下のフォーカスはジャンル行へ移る() throws {
        var f = try Fixture()
        f.state.setFocus(.todo(f.b))
        #expect(f.state.toggleCollapsed(genre: f.work) == .boardChanged)
        #expect(f.state.board.genres[0].isCollapsed)
        #expect(f.state.focus == .genre(f.work))
        #expect(f.state.toggleCollapsed(genre: f.work) == .boardChanged)
        #expect(!f.state.board.genres[0].isCollapsed)
    }
}

@Suite struct PanelState空の状態Tests {
    @Test func ジャンルが無いときはジャンル追加行だけでそこから追加できる() {
        var state = PanelState(board: TodoBoard())
        #expect(state.rows == [.addGenre])
        #expect(state.focus == .addGenre)
        state.handle(.enter)
        state.editingText = "仕事"
        #expect(state.handle(.shiftEnter) == .boardChanged)
        #expect(state.board.genres.map(\.name) == ["仕事"])
    }
}
