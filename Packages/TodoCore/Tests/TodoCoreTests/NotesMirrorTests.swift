import Foundation
import Testing

@testable import TodoCore

@Suite struct NotesMarkdownBodyTests {
    @Test func 各行をdivで囲み空行はbrにする() {
        let html = NotesMarkdownBody.html(fromMarkdown: "# TODO\n\n## 仕事\n- A\n")
        #expect(html == "<div># TODO</div><div><br></div><div>## 仕事</div><div>- A</div>")
    }

    @Test func HTMLの特殊文字をエスケープする() {
        let html = NotesMarkdownBody.html(fromMarkdown: "## 買い物 <!-- collapsed --> & \"x\" '")
        #expect(html == "<div>## 買い物 &lt;!-- collapsed --&gt; &amp; &quot;x&quot; &#39;</div>")
    }

    @Test func 行頭の空白はnbspにして保つ() {
        let html = NotesMarkdownBody.html(fromMarkdown: "- A\n  続き  末尾\n  ")
        #expect(html == "<div>- A</div><div>&nbsp;&nbsp;続き  末尾</div><div>&nbsp;&nbsp;</div>")
    }

    @Test func ボードからは自動生成の注意書き付きのMarkdownを作る() throws {
        var board = TodoBoard()
        let work = try board.addGenre(name: "仕事")
        try board.addTodo(to: work, title: "A")
        let markdown = NotesMarkdownBody.markdown(for: board)
        #expect(markdown.hasPrefix("# TODO\n\n> " + NotesMarkdownBody.notice + "\n\n## 仕事\n- A"))
        // 注意書きはパース時に無視され、内容は変わらない
        #expect(TodoMarkdown.parse(markdown).genres.map(\.name) == ["仕事"])
        #expect(TodoMarkdown.parse(markdown).genres[0].todos.map(\.title) == ["A"])
    }
}

private final class FakeNotesClient: NotesClient, @unchecked Sendable {
    var calls: [(noteID: String?, html: String)] = []
    var nextID = "note-1"
    var error: (any Error)?

    func upsertNote(id: String?, html: String) throws -> String {
        calls.append((id, html))
        if let error { throw error }
        return nextID
    }
}

private final class MemoryNoteIDStore: NoteIDStore, @unchecked Sendable {
    var noteID: String?
}

private struct NotesError: Error, Equatable {}

@Suite struct NotesMirrorTests {
    private func board() throws -> TodoBoard {
        var board = TodoBoard()
        try board.addGenre(name: "仕事")
        return board
    }

    @Test func 初回はIDなしで依頼し返ったIDを保存する() throws {
        let client = FakeNotesClient()
        let store = MemoryNoteIDStore()
        try NotesMirror(client: client, idStore: store).mirror(try board())

        #expect(client.calls.count == 1)
        #expect(client.calls[0].noteID == nil)
        #expect(client.calls[0].html == NotesMarkdownBody.html(fromMarkdown: NotesMarkdownBody.markdown(for: try board())))
        #expect(store.noteID == "note-1")
    }

    @Test func 二回目以降は保存済みのIDで依頼する() throws {
        let client = FakeNotesClient()
        let store = MemoryNoteIDStore()
        store.noteID = "note-1"
        client.nextID = "note-1"
        try NotesMirror(client: client, idStore: store).mirror(try board())

        #expect(client.calls.map(\.noteID) == ["note-1"])
        #expect(store.noteID == "note-1")
    }

    @Test func ノートが作り直された場合は新しいIDを保存する() throws {
        let client = FakeNotesClient()
        let store = MemoryNoteIDStore()
        store.noteID = "deleted-note"
        client.nextID = "note-2"
        try NotesMirror(client: client, idStore: store).mirror(try board())

        #expect(store.noteID == "note-2")
    }

    @Test func 失敗した場合はエラーを伝えIDは変えない() throws {
        let client = FakeNotesClient()
        client.error = NotesError()
        let store = MemoryNoteIDStore()
        store.noteID = "note-1"

        #expect(throws: NotesError()) {
            try NotesMirror(client: client, idStore: store).mirror(try board())
        }
        #expect(store.noteID == "note-1")
    }
}
