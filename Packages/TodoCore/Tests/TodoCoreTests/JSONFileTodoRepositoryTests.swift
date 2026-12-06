import Foundation
import Testing

@testable import TodoCore

@Suite struct JSONFileTodoRepositoryTests {
    let dir: URL
    let fileURL: URL

    init() throws {
        dir = FileManager.default.temporaryDirectory
            .appending(path: "TodoCoreTests-\(UUID().uuidString)")
        fileURL = dir.appending(path: "TodoApp/todos.json")
    }

    private func makeBoard() throws -> TodoBoard {
        var board = TodoBoard()
        let genre = try board.addGenre(name: "仕事")
        try board.addTodo(to: genre, title: "レポート\n提出", now: Date(timeIntervalSince1970: 1_700_000_000))
        try board.setCollapsed(true, genreID: genre)
        return board
    }

    @Test func 保存したものを読み込むと同じ内容になる() throws {
        let repo = JSONFileTodoRepository(fileURL: fileURL)
        let board = try makeBoard()
        try repo.save(board)
        #expect(try repo.load() == board)
    }

    @Test func ファイルが無ければ空の状態を返す() throws {
        let repo = JSONFileTodoRepository(fileURL: fileURL)
        #expect(try repo.load() == TodoBoard())
    }

    @Test func 保存形式にversionが含まれる() throws {
        let repo = JSONFileTodoRepository(fileURL: fileURL)
        try repo.save(try makeBoard())
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any]
        #expect(json?["version"] as? Int == 1)
    }

    @Test func 破損ファイルは退避して空の状態を返す() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: fileURL)
        let repo = JSONFileTodoRepository(fileURL: fileURL, now: { Date(timeIntervalSince1970: 0) })

        #expect(try repo.load() == TodoBoard())

        let backup = fileURL.deletingLastPathComponent().appending(path: "todos.json.broken-19700101T000000Z")
        #expect(try Data(contentsOf: backup) == Data("{broken".utf8))
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test func 未対応のversionは破損として扱う() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"version":999,"genres":[]}"#.utf8).write(to: fileURL)
        let repo = JSONFileTodoRepository(fileURL: fileURL, now: { Date(timeIntervalSince1970: 0) })

        #expect(try repo.load() == TodoBoard())
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test func ファイル権限は600でディレクトリは700() throws {
        let repo = JSONFileTodoRepository(fileURL: fileURL)
        try repo.save(try makeBoard())
        let fileAttrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let dirAttrs = try FileManager.default.attributesOfItem(atPath: fileURL.deletingLastPathComponent().path)
        #expect(fileAttrs[.posixPermissions] as? Int == 0o600)
        #expect(dirAttrs[.posixPermissions] as? Int == 0o700)
    }
}
