/// 1行登録の入力「#ジャンル 内容」（全角の `＃`・全角スペースも可）
public struct QuickEntry: Equatable, Sendable {
    public let genre: String
    public let title: String

    /// 先頭が `#` で、ジャンル名と内容の両方がある場合だけ解釈する。ジャンル名は最初の空白（改行を含む）まで
    public static func parse(_ text: String) -> QuickEntry? {
        guard let first = text.first, first == "#" || first == "＃" else { return nil }
        let rest = text.dropFirst()
        let genre = rest.prefix { !$0.isWhitespace }
        let title = rest.dropFirst(genre.count).drop { $0.isWhitespace }
        guard !genre.isEmpty, !title.isEmpty else { return nil }
        return QuickEntry(genre: String(genre), title: String(title))
    }
}
