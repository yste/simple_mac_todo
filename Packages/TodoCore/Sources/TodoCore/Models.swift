import Foundation

public struct TodoItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public let createdAt: Date
}

public struct Genre: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var isCollapsed: Bool
    public var todos: [TodoItem]
}
