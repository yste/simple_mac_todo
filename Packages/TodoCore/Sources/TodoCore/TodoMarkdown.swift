import Foundation

/// TodoBoard と Markdown の相互変換（人や AI が読み書きしやすい保存形式）
///
/// ```markdown
/// # TODO
///
/// ## 仕事
/// - レポート提出
/// - 会議資料作成
///   2行目以降は2スペースでインデント
///
/// ## 買い物 <!-- collapsed -->
/// ```
public enum TodoMarkdown {
    static let collapsedMarker = "<!-- collapsed -->"
    static let uncategorizedGenreName = "未分類"

    public static func render(_ board: TodoBoard) -> String {
        var lines = ["# TODO"]
        for genre in board.genres {
            lines.append("")
            lines.append("## \(genre.name)" + (genre.isCollapsed ? " \(collapsedMarker)" : ""))
            for todo in genre.todos {
                let titleLines = todo.title.split(separator: "\n", omittingEmptySubsequences: false)
                lines.append("- \(titleLines[0])")
                lines += titleLines.dropFirst().map { "  \($0)" }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// 寛容にパースする（解釈できない行は無視し、失敗はしない）
    public static func parse(_ text: String) -> TodoBoard {
        var parser = Parser()
        for line in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            parser.consume(String(line))
        }
        parser.flushTodo()
        return TodoBoard(genres: parser.genres)
    }

    private struct Parser {
        var genres: [Genre] = []
        private var currentGenre: Int?
        private var todoLines: [String]?
        /// TODO 内の空行の可能性がある空行の数（後に継続行が来たら TODO に含める）
        private var pendingBlankLines = 0

        mutating func consume(_ line: String) {
            if line.hasPrefix("## ") {
                flushTodo()
                startGenre(String(line.dropFirst(3)))
            } else if line.hasPrefix("- ") || line == "-" {
                flushTodo()
                todoLines = [String(line.dropFirst(2))]
            } else if line.hasPrefix("  "), todoLines != nil {
                todoLines! += Array(repeating: "", count: pendingBlankLines) + [String(line.dropFirst(2))]
                pendingBlankLines = 0
            } else if line.trimmingCharacters(in: .whitespaces).isEmpty, todoLines != nil {
                pendingBlankLines += 1
            } else {
                flushTodo()
            }
        }

        mutating func flushTodo() {
            defer {
                todoLines = nil
                pendingBlankLines = 0
            }
            guard let lines = todoLines else { return }
            let title = lines.joined(separator: "\n")
            guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            if currentGenre == nil {
                genres.insert(Genre(id: UUID(), name: TodoMarkdown.uncategorizedGenreName, isCollapsed: false, todos: []), at: 0)
                currentGenre = 0
            }
            genres[currentGenre!].todos.append(TodoItem(id: UUID(), title: title))
        }

        private mutating func startGenre(_ heading: String) {
            var name = heading.trimmingCharacters(in: .whitespaces)
            let isCollapsed = name.hasSuffix(TodoMarkdown.collapsedMarker)
            if isCollapsed {
                name = String(name.dropLast(TodoMarkdown.collapsedMarker.count)).trimmingCharacters(in: .whitespaces)
            }
            guard !name.isEmpty else { return }
            genres.append(Genre(id: UUID(), name: name, isCollapsed: isCollapsed, todos: []))
            currentGenre = genres.count - 1
        }
    }
}
