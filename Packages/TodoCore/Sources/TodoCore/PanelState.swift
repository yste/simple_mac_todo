import Foundation

/// パネルが受け取るキー入力
public enum PanelKey: Equatable, Sendable {
    case up, down, left, right
    case enter, shiftEnter, escape, ctrlBackspace
    /// ⌘Z: 完了・削除の取り消し
    case undo
}

/// パネルに並ぶ1行
public enum PanelRow: Hashable, Sendable {
    case genre(Genre.ID)
    case todo(TodoItem.ID)
    case addTodo(genre: Genre.ID)
    case addGenre
}

/// キー入力の結果、呼び出し側（UI）が行うべきこと
public enum PanelEffect: Equatable, Sendable {
    case none
    case boardChanged
    case closePanel
}

/// 編集対象
public enum EditTarget: Hashable, Sendable {
    case todo(TodoItem.ID)
    case newTodo(genre: Genre.ID)
    case genreName(Genre.ID)
    case newGenre
}

extension EditTarget {
    /// 新規入力（TODO 追加・ジャンル追加）か
    var isNew: Bool {
        switch self {
        case .newTodo, .newGenre: true
        case .todo, .genreName: false
        }
    }
}

public enum PanelMode: Equatable, Sendable {
    case browsing
    case editing(EditTarget)
    /// TODO を含むジャンルの削除確認待ち（確認ダイアログは UI 側で表示する）
    case confirmingGenreDeletion(Genre.ID)
}

/// フォーカス位置と入力モードを持ち、キー入力で状態遷移する
public struct PanelState: Equatable, Sendable {
    public private(set) var board: TodoBoard
    public private(set) var focus: PanelRow
    public private(set) var mode: PanelMode = .browsing
    /// 編集中のテキスト（UI の入力欄とバインドする）
    public var editingText: String = ""
    /// ⌃⌫ で完了・削除したもの（⌘Z で新しい順に戻す）
    private var deletedHistory: [DeletedItem] = []
    static let deletedHistoryLimit = 100

    private enum DeletedItem: Equatable, Sendable {
        case todo(TodoItem, genre: Genre.ID, index: Int)
        case genre(Genre, index: Int)
    }

    public init(board: TodoBoard) {
        self.board = board
        self.focus = .addGenre
        self.focus = rows.first ?? .addGenre
    }

    public var rows: [PanelRow] {
        var rows: [PanelRow] = []
        for genre in board.genres {
            rows.append(.genre(genre.id))
            guard !genre.isCollapsed else { continue }
            rows += genre.todos.map { .todo($0.id) }
            rows.append(.addTodo(genre: genre.id))
        }
        rows.append(.addGenre)
        return rows
    }

    /// クリック等で行を直接フォーカスする
    public mutating func setFocus(_ row: PanelRow) {
        guard mode == .browsing, rows.contains(row) else { return }
        focus = row
    }

    /// 行のクリック: フォーカスして Enter と同じ動作をする
    @discardableResult
    public mutating func activate(_ row: PanelRow) -> PanelEffect {
        setFocus(row)
        guard focus == row else { return .none }
        return handle(.enter)
    }

    @discardableResult
    public mutating func handle(_ key: PanelKey) -> PanelEffect {
        switch mode {
        case .editing(let target):
            return handleEditing(key, target: target)
        case .confirmingGenreDeletion:
            if key == .escape { cancelGenreDeletion() }
            return .none
        case .browsing:
            break
        }
        switch key {
        case .up:
            moveFocus(by: -1)
        case .down:
            moveFocus(by: 1)
        case .left:
            return setCollapsedOnFocusedGenre(true)
        case .right:
            return setCollapsedOnFocusedGenre(false)
        case .enter:
            beginEditing()
        case .ctrlBackspace:
            return deleteFocusedItem()
        case .escape:
            return .closePanel
        case .undo:
            return undo()
        case .shiftEnter:
            break
        }
        return .none
    }

    /// ジャンル削除の確認ダイアログで承認された
    @discardableResult
    public mutating func confirmGenreDeletion() -> PanelEffect {
        guard case .confirmingGenreDeletion(let id) = mode else { return .none }
        mode = .browsing
        return removeGenre(id)
    }

    /// ジャンル削除の確認ダイアログでキャンセルされた
    public mutating func cancelGenreDeletion() {
        guard case .confirmingGenreDeletion = mode else { return }
        mode = .browsing
    }

    /// 折りたたみボタンのクリック
    @discardableResult
    public mutating func toggleCollapsed(genre id: Genre.ID) -> PanelEffect {
        guard mode == .browsing,
            let genre = board.genres.first(where: { $0.id == id }),
            (try? board.setCollapsed(!genre.isCollapsed, genreID: id)) != nil
        else { return .none }
        if !rows.contains(focus) {
            focus = .genre(id)
        }
        return .boardChanged
    }

    /// todos.md を外部で書き換えられたときに、読み直したボードへ置き換える。
    /// - 内容が同じ（アプリ自身の保存による通知など）なら何もしない
    /// - フォーカス中の行が消えたら、折りたたまれたならそのジャンル行、それ以外は同じ位置の行へ移す
    /// - 編集中の行が消えたら編集を中止し、削除確認中のジャンルが消えたら確認を解除する
    @discardableResult
    public mutating func reloadBoard(_ newBoard: TodoBoard) -> ReloadResult {
        let reconciled = newBoard.adoptingIDs(from: board)
        guard reconciled != board else { return .unchanged }
        let oldIndex = rows.firstIndex(of: focus) ?? 0
        let focusedGenre = genreID(containing: focus)
        board = reconciled

        var result = ReloadResult.applied
        let rows = rows
        if !rows.contains(focus) {
            if case .editing = mode {
                endEditing()
                result = .editingCancelled
            }
            if let focusedGenre, board.genres.first(where: { $0.id == focusedGenre })?.isCollapsed == true {
                focus = .genre(focusedGenre)
            } else {
                focus = rows[min(oldIndex, rows.count - 1)]
            }
        }
        if case .confirmingGenreDeletion(let id) = mode, !board.genres.contains(where: { $0.id == id }) {
            mode = .browsing
        }
        return result
    }

    /// TODO 行・TODO 追加行が属するジャンル
    private func genreID(containing row: PanelRow) -> Genre.ID? {
        switch row {
        case .todo(let id):
            return board.genres.first { $0.todos.contains { $0.id == id } }?.id
        case .addTodo(let genre):
            return genre
        case .genre, .addGenre:
            return nil
        }
    }

    private mutating func handleEditing(_ key: PanelKey, target: EditTarget) -> PanelEffect {
        switch key {
        case .shiftEnter:
            return commit(target)
        case .escape:
            endEditing()
        default:
            break
        }
        return .none
    }

    private mutating func beginEditing() {
        switch focus {
        case .todo(let id):
            guard let todo = board.genres.lazy.flatMap(\.todos).first(where: { $0.id == id }) else { return }
            startEditing(.todo(id), text: todo.title)
        case .addTodo(let genre):
            startEditing(.newTodo(genre: genre), text: "")
        case .genre(let id):
            guard let genre = board.genres.first(where: { $0.id == id }) else { return }
            startEditing(.genreName(id), text: genre.name)
        case .addGenre:
            startEditing(.newGenre, text: "")
        }
    }

    private mutating func startEditing(_ target: EditTarget, text: String) {
        mode = .editing(target)
        editingText = text
    }

    private mutating func endEditing() {
        mode = .browsing
        editingText = ""
    }

    private mutating func commit(_ target: EditTarget) -> PanelEffect {
        do {
            // 1行登録は新規入力のときだけ（既存の編集では # をそのまま文字として扱う）
            if target.isNew, let entry = QuickEntry.parse(editingText) {
                try commitQuickEntry(entry)
            } else {
                try commitEditing(target)
            }
        } catch {
            // 空白のみ等は確定せず編集を続ける
            return .none
        }
        endEditing()
        return .boardChanged
    }

    /// 1行登録: 指定のジャンル（無ければ末尾に作成）に TODO を登録し、展開してフォーカスする
    private mutating func commitQuickEntry(_ entry: QuickEntry) throws {
        var board = board
        let genre = try board.genres.first { $0.name == entry.genre }?.id ?? board.addGenre(name: entry.genre)
        let todo = try board.addTodo(to: genre, title: entry.title)
        try board.setCollapsed(false, genreID: genre)
        self.board = board
        focus = .todo(todo)
    }

    private mutating func commitEditing(_ target: EditTarget) throws {
        switch target {
        case .todo(let id):
            try board.updateTodo(id: id, title: editingText)
        case .newTodo(let genre):
            try board.addTodo(to: genre, title: editingText)
        case .genreName(let id):
            try board.renameGenre(id: id, to: editingText)
        case .newGenre:
            let id = try board.addGenre(name: editingText)
            focus = .addTodo(genre: id)
        }
    }

    private mutating func deleteFocusedItem() -> PanelEffect {
        switch focus {
        case .todo(let id):
            guard let g = board.genres.firstIndex(where: { $0.todos.contains { $0.id == id } }),
                let t = board.genres[g].todos.firstIndex(where: { $0.id == id })
            else { return .none }
            let deleted = DeletedItem.todo(board.genres[g].todos[t], genre: board.genres[g].id, index: t)
            return remembering(deleted, removeFocusedRow { try $0.completeTodo(id: id) })
        case .genre(let id):
            guard let genre = board.genres.first(where: { $0.id == id }) else { return .none }
            if genre.todos.isEmpty {
                return removeGenre(id)
            }
            mode = .confirmingGenreDeletion(id)
            return .none
        default:
            return .none
        }
    }

    private mutating func removeGenre(_ id: Genre.ID) -> PanelEffect {
        guard let index = board.genres.firstIndex(where: { $0.id == id }) else { return .none }
        let deleted = DeletedItem.genre(board.genres[index], index: index)
        return remembering(deleted, removeFocusedRow { try $0.removeGenre(id: id) })
    }

    /// 削除できた場合だけ取り消し履歴に積む
    private mutating func remembering(_ deleted: DeletedItem, _ effect: PanelEffect) -> PanelEffect {
        if effect == .boardChanged {
            deletedHistory.append(deleted)
            deletedHistory.removeFirst(max(0, deletedHistory.count - Self.deletedHistoryLimit))
        }
        return effect
    }

    /// 最後に完了・削除したものを元の位置に戻してフォーカスする。
    /// 戻し先のジャンルが無くなっている（外部変更など）場合は戻さず履歴から捨てる
    private mutating func undo() -> PanelEffect {
        guard let deleted = deletedHistory.popLast() else { return .none }
        do {
            switch deleted {
            case .todo(let todo, let genre, let index):
                try board.insertTodo(todo, into: genre, at: index)
                try board.setCollapsed(false, genreID: genre)
                focus = .todo(todo.id)
            case .genre(let genre, let index):
                try board.insertGenre(genre, at: index)
                focus = .genre(genre.id)
            }
        } catch {
            return .none
        }
        return .boardChanged
    }

    /// 削除操作を行い、フォーカスを同じ位置（なければ最終行）の行へ移す
    private mutating func removeFocusedRow(_ remove: (inout TodoBoard) throws -> Void) -> PanelEffect {
        guard let index = rows.firstIndex(of: focus),
            (try? remove(&board)) != nil
        else { return .none }
        let rows = rows
        focus = rows[min(index, rows.count - 1)]
        return .boardChanged
    }

    private mutating func moveFocus(by offset: Int) {
        let rows = rows
        guard let index = rows.firstIndex(of: focus) else { return }
        focus = rows[min(max(index + offset, 0), rows.count - 1)]
    }

    private mutating func setCollapsedOnFocusedGenre(_ collapsed: Bool) -> PanelEffect {
        guard case .genre(let id) = focus,
            (try? board.setCollapsed(collapsed, genreID: id)) != nil
        else { return .none }
        return .boardChanged
    }
}

/// `PanelState.reloadBoard` の結果
public enum ReloadResult: Equatable, Sendable {
    /// 内容が同じため何もしなかった
    case unchanged
    case applied
    /// 反映したが、編集中の項目が無くなったため編集を中止した
    case editingCancelled
}
