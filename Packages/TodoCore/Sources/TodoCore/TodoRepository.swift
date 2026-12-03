import Foundation

public protocol TodoRepository: Sendable {
    func load() throws -> TodoBoard
    func save(_ board: TodoBoard) throws
}

/// TodoBoard を JSON ファイルに保存する。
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
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return TodoBoard()
        }

        guard let stored = try? Self.decoder.decode(StoredData.self, from: data),
              stored.version == Self.currentVersion
        else {
            try moveAsideBrokenFile()
            return TodoBoard()
        }
        return TodoBoard(genres: stored.genres)
    }

    public func save(_ board: TodoBoard) throws {
        let fm = FileManager.default
        let dir = fileURL.deletingLastPathComponent()
        try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])

        let data = try Self.encoder.encode(StoredData(version: Self.currentVersion, genres: board.genres))
        try data.write(to: fileURL, options: .atomic)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    private func moveAsideBrokenFile() throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime, .withTimeZone]
        let backupURL = fileURL.deletingLastPathComponent()
            .appending(path: "\(fileURL.lastPathComponent).broken-\(formatter.string(from: now()))")
        try FileManager.default.moveItem(at: fileURL, to: backupURL)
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
