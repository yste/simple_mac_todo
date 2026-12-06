import Foundation

/// リポジトリ共通のファイル操作
enum SecureFile {
    /// アトミックに書き込む（ディレクトリ 700 / ファイル 600）
    static func write(_ data: Data, to url: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try data.write(to: url, options: .atomic)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    /// 読み込めないファイルを上書きしないよう `<name>.broken-<timestamp>` に退避する
    static func moveAside(_ url: URL, now: Date) throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime, .withTimeZone]
        let backupURL = url.deletingLastPathComponent()
            .appending(path: "\(url.lastPathComponent).broken-\(formatter.string(from: now))")
        try FileManager.default.moveItem(at: url, to: backupURL)
    }

    /// ファイルを読む。存在しなければ nil
    static func read(_ url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }
}
