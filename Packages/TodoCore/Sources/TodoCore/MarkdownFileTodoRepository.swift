import Foundation

/// TodoBoard を Markdown ファイルに保存する（形式は `TodoMarkdown` を参照）
/// - 書き込みはアトミック、ディレクトリ 700 / ファイル 600
/// - UTF-8 として読めないファイルは上書きせず `<name>.broken-<timestamp>` に退避する
/// - Markdown が無く旧 JSON がある場合は移行し、旧ファイルを `<name>.migrated` に改名する
public struct MarkdownFileTodoRepository: TodoRepository {
    private let fileURL: URL
    private let legacyJSONURL: URL?
    private let now: @Sendable () -> Date

    public init(fileURL: URL, legacyJSONURL: URL? = nil, now: @escaping @Sendable () -> Date = { Date() }) {
        self.fileURL = fileURL
        self.legacyJSONURL = legacyJSONURL
        self.now = now
    }

    public func load() throws -> TodoBoard {
        guard let data = try SecureFile.read(fileURL) else {
            return try migrateLegacyJSON() ?? TodoBoard()
        }
        guard let text = String(data: data, encoding: .utf8) else {
            try SecureFile.moveAside(fileURL, now: now())
            return TodoBoard()
        }
        return TodoMarkdown.parse(text)
    }

    public func save(_ board: TodoBoard) throws {
        try SecureFile.write(Data(TodoMarkdown.render(board).utf8), to: fileURL)
    }

    private func migrateLegacyJSON() throws -> TodoBoard? {
        guard let legacyJSONURL, FileManager.default.fileExists(atPath: legacyJSONURL.path) else { return nil }
        let board = try JSONFileTodoRepository(fileURL: legacyJSONURL, now: now).load()
        try save(board)
        // 破損していた場合は JSON リポジトリが退避済み
        if FileManager.default.fileExists(atPath: legacyJSONURL.path) {
            try FileManager.default.moveItem(at: legacyJSONURL, to: URL(filePath: legacyJSONURL.path + ".migrated"))
        }
        return board
    }
}
