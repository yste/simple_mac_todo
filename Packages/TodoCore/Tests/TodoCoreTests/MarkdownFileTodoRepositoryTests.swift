import Foundation
import Testing

@testable import TodoCore

@Suite struct MarkdownFileTodoRepositoryTests {
    let dir: URL
    let fileURL: URL
    let legacyURL: URL

    init() {
        dir = FileManager.default.temporaryDirectory.appending(path: "TodoCoreTests-\(UUID().uuidString)")
        fileURL = dir.appending(path: ".todoapp/todos.md")
        legacyURL = dir.appending(path: "Container/TodoApp/todos.json")
    }

    private func makeBoard() throws -> TodoBoard {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        try board.addTodo(to: genre, title: "レポート\n提出")
        try board.setCollapsed(true, genreID: genre)
        return board
    }

    private func contents(_ board: TodoBoard) -> [String] {
        board.genres.map { "\($0.name)|\($0.isCollapsed)|" + $0.todos.map(\.title).joined(separator: "|") }
    }

    @Test func 保存したものを読み込むと同じ内容になる() throws {
        let repo = MarkdownFileTodoRepository(fileURL: fileURL)
        let board = try makeBoard()
        try repo.save(board)
        #expect(contents(try repo.load()) == contents(board))
    }

    @Test func Markdownとして保存される() throws {
        let repo = MarkdownFileTodoRepository(fileURL: fileURL)
        try repo.save(try makeBoard())
        let text = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(text == "# TODO\n\n## 仕事 <!-- collapsed -->\n- レポート\n  提出\n")
    }

    @Test func ファイルが無ければ空の状態を返す() throws {
        let repo = MarkdownFileTodoRepository(fileURL: fileURL)
        #expect(try repo.load().genres.isEmpty)
    }

    @Test func ファイル権限は600でディレクトリは700() throws {
        let repo = MarkdownFileTodoRepository(fileURL: fileURL)
        try repo.save(try makeBoard())
        let fm = FileManager.default
        #expect(try fm.attributesOfItem(atPath: fileURL.path)[.posixPermissions] as? Int == 0o600)
        #expect(try fm.attributesOfItem(atPath: fileURL.deletingLastPathComponent().path)[.posixPermissions] as? Int == 0o700)
    }

    @Test func UTF8でないファイルは退避して空の状態を返す() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let broken = Data([0xFF, 0xFE, 0xFD])
        try broken.write(to: fileURL)
        let repo = MarkdownFileTodoRepository(fileURL: fileURL, now: { Date(timeIntervalSince1970: 0) })

        #expect(try repo.load().genres.isEmpty)

        let backup = fileURL.deletingLastPathComponent().appending(path: "todos.md.broken-19700101T000000Z")
        #expect(try Data(contentsOf: backup) == broken)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test func 旧JSONがあればMarkdownへ移行し旧ファイルはmigratedに改名する() throws {
        let board = try makeBoard()
        try JSONFileTodoRepository(fileURL: legacyURL).save(board)
        let repo = MarkdownFileTodoRepository(fileURL: fileURL, legacyJSONURL: legacyURL)

        #expect(contents(try repo.load()) == contents(board))

        #expect(contents(TodoMarkdown.parse(try String(contentsOf: fileURL, encoding: .utf8))) == contents(board))
        #expect(!FileManager.default.fileExists(atPath: legacyURL.path))
        #expect(FileManager.default.fileExists(atPath: legacyURL.path + ".migrated"))
    }

    @Test func Markdownが既にあれば旧JSONは無視する() throws {
        let repo = MarkdownFileTodoRepository(fileURL: fileURL, legacyJSONURL: legacyURL)
        try repo.save(try makeBoard())
        var other = TodoBoard()
        try other.addGenre(name: "旧データ")
        try JSONFileTodoRepository(fileURL: legacyURL).save(other)

        #expect(contents(try repo.load()) == contents(try makeBoard()))
        #expect(FileManager.default.fileExists(atPath: legacyURL.path))
    }
}
