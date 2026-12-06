import Foundation

public protocol TodoRepository: Sendable {
    func load() throws -> TodoBoard
    func save(_ board: TodoBoard) throws
}

/// TodoBoard を JSON ファイルに保存する（v1 形式。現在は Markdown への移行元としてのみ使用）
/// - 書き込みはアトミック、ディレクトリ 700 / ファイル 600
/// - 読み込めないファイルは上書きせず `<name>.broken-<timestamp>` に退避する
public struct JSONFileTodoRepository: TodoRepository {
    static let currentVersion = 1

    private struct StoredData: Codable {
        var version: Int
        var genres: [Genre]
    }

    private let fileURL: URL
    private let now: @Sendable () -> Date

    public init(fileURL: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        self.fileURL = fileURL
        self.now = now
    }

    public func load() throws -> TodoBoard {
        guard let data = try SecureFile.read(fileURL) else { return TodoBoard() }

        guard let stored = try? Self.decoder.decode(StoredData.self, from: data),
            stored.version == Self.currentVersion
        else {
            try SecureFile.moveAside(fileURL, now: now())
            return TodoBoard()
        }
        return TodoBoard(genres: stored.genres)
    }

    public func save(_ board: TodoBoard) throws {
        let data = try Self.encoder.encode(StoredData(version: Self.currentVersion, genres: board.genres))
        try SecureFile.write(data, to: fileURL)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
