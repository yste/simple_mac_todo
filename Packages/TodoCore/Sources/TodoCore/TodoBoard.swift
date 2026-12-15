import Foundation

public enum TodoBoardError: Error, Equatable {
    case emptyText
    case notFound
    case multilineGenreName
}

public struct TodoBoard: Codable, Equatable, Sendable {
    public private(set) var genres: [Genre] = []

    public init() {}

    init(genres: [Genre]) {
        self.genres = genres
    }

    @discardableResult
    public mutating func addGenre(name: String) throws -> Genre.ID {
        try Self.validateGenreName(name)
        let genre = Genre(id: UUID(), name: name, isCollapsed: false, todos: [])
        genres.append(genre)
        return genre.id
    }

    public mutating func renameGenre(id: Genre.ID, to name: String) throws {
        try Self.validateGenreName(name)
        genres[try genreIndex(id)].name = name
    }

    public mutating func removeGenre(id: Genre.ID) throws {
        genres.remove(at: try genreIndex(id))
    }

    public mutating func setCollapsed(_ collapsed: Bool, genreID: Genre.ID) throws {
        genres[try genreIndex(genreID)].isCollapsed = collapsed
    }

    @discardableResult
    public mutating func addTodo(to genreID: Genre.ID, title: String) throws -> TodoItem.ID {
        try Self.validate(title)
        let index = try genreIndex(genreID)
        let todo = TodoItem(id: UUID(), title: title)
        genres[index].todos.append(todo)
        return todo.id
    }

    public mutating func updateTodo(id: TodoItem.ID, title: String) throws {
        try Self.validate(title)
        let (g, t) = try todoIndex(id)
        genres[g].todos[t].title = title
    }

    public mutating func completeTodo(id: TodoItem.ID) throws {
        let (g, t) = try todoIndex(id)
        genres[g].todos.remove(at: t)
    }

    /// ファイルから読み直したボード（ID は読み込み時に採番される）に、`old` の ID を引き継ぐ。
    /// 同じ名前のジャンル、そのジャンル内の同じタイトルの TODO を、先頭から順に対応付ける。
    public func adoptingIDs(from old: TodoBoard) -> TodoBoard {
        var unusedGenres = old.genres
        let genres = genres.map { genre in
            guard let index = unusedGenres.firstIndex(where: { $0.name == genre.name }) else { return genre }
            let oldGenre = unusedGenres.remove(at: index)
            var unusedTodos = oldGenre.todos
            let todos = genre.todos.map { todo in
                guard let index = unusedTodos.firstIndex(where: { $0.title == todo.title }) else { return todo }
                return TodoItem(id: unusedTodos.remove(at: index).id, title: todo.title)
            }
            return Genre(id: oldGenre.id, name: genre.name, isCollapsed: genre.isCollapsed, todos: todos)
        }
        return TodoBoard(genres: genres)
    }

    private func todoIndex(_ id: TodoItem.ID) throws -> (genre: Int, todo: Int) {
        for (g, genre) in genres.enumerated() {
            if let t = genre.todos.firstIndex(where: { $0.id == id }) {
                return (g, t)
            }
        }
        throw TodoBoardError.notFound
    }

    private func genreIndex(_ id: Genre.ID) throws -> Int {
        guard let index = genres.firstIndex(where: { $0.id == id }) else {
            throw TodoBoardError.notFound
        }
        return index
    }

    private static func validateGenreName(_ name: String) throws {
        try validate(name)
        guard !name.contains(where: \.isNewline) else {
            throw TodoBoardError.multilineGenreName
        }
    }

    private static func validate(_ text: String) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TodoBoardError.emptyText
        }
    }
}
