import Foundation

/// メモアプリ（iCloud）のノートに書き込む本文を作る
///
/// メモアプリは AppleScript では HTML でしか書き込めないため、
/// Markdown の各行をエスケープして `<div>` で囲み、Markdown のテキストをそのまま表示させる。
/// こうするとノートの plaintext が元の Markdown と一致する。
public enum NotesMarkdownBody {
    public static let notice = "TodoApp が自動生成したノートです。ここでの編集は次の保存で上書きされます。"

    /// ノートに書き出す Markdown（見出しの直後に注意書きの引用行を入れる。パース時は無視される）
    public static func markdown(for board: TodoBoard) -> String {
        let markdown = TodoMarkdown.render(board)
        let title = "# TODO\n"
        guard markdown.hasPrefix(title) else { return markdown }
        return title + "\n> \(notice)\n" + markdown.dropFirst(title.count)
    }

    public static func html(fromMarkdown markdown: String) -> String {
        var text = Substring(markdown)
        if text.hasSuffix("\n") { text = text.dropLast() }
        return text.split(separator: "\n", omittingEmptySubsequences: false).map(line).joined()
    }

    private static func line(_ line: Substring) -> String {
        guard !line.isEmpty else { return "<div><br></div>" }
        // 行頭の空白は HTML で潰れるため &nbsp; にする（TODO の継続行のインデント）
        let indent = line.prefix(while: { $0 == " " })
        return "<div>" + String(repeating: "&nbsp;", count: indent.count) + escape(line.dropFirst(indent.count)) + "</div>"
    }

    private static func escape(_ text: Substring) -> String {
        var result = ""
        for character in text {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            case "'": result += "&#39;"
            default: result.append(character)
            }
        }
        return result
    }
}

/// メモアプリのノートを作成・更新する
public protocol NotesClient: Sendable {
    /// `id` のノートを `html` で更新し、その ID を返す。
    /// `id` が nil、またはノートが存在しない（削除済みを含む）場合は新規作成して新しい ID を返す。
    func upsertNote(id: String?, html: String) throws -> String
}

/// 書き出し先ノートの ID を保持する
public protocol NoteIDStore: AnyObject, Sendable {
    var noteID: String? { get set }
}

/// TodoBoard をメモアプリの1つのノートへ一方向に書き出す（正本は Markdown ファイル）
public struct NotesMirror: Sendable {
    private let client: any NotesClient
    private let idStore: any NoteIDStore

    public init(client: any NotesClient, idStore: any NoteIDStore) {
        self.client = client
        self.idStore = idStore
    }

    public func mirror(_ board: TodoBoard) throws {
        let html = NotesMarkdownBody.html(fromMarkdown: NotesMarkdownBody.markdown(for: board))
        idStore.noteID = try client.upsertNote(id: idStore.noteID, html: html)
    }
}
