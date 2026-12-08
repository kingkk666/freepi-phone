import Foundation
import SwiftData

/// 一个会话。钉住的会话，任何清理命令都删不掉。
@Model
final class ChatSession {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.session)
    var messages: [ChatMessage]

    init(id: UUID = UUID(), title: String, createdAt: Date = .now, isPinned: Bool = false) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.isPinned = isPinned
        self.messages = []
    }
}

/// 一条消息。
@Model
final class ChatMessage {
    @Attribute(.unique) var id: UUID
    var role: String          // user / assistant / system
    var text: String
    var createdAt: Date
    var isPinned: Bool
    var session: ChatSession?

    init(id: UUID = UUID(), role: String, text: String, createdAt: Date = .now, isPinned: Bool = false) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
        self.isPinned = isPinned
    }
}

/// 运行日志台账：清理时按类型和日期筛。
@Model
final class LogRecord {
    @Attribute(.unique) var id: UUID
    var kind: String          // runtime / session / model / cache
    var bytes: Int
    var createdAt: Date

    init(id: UUID = UUID(), kind: String, bytes: Int, createdAt: Date = .now) {
        self.id = id
        self.kind = kind
        self.bytes = bytes
        self.createdAt = createdAt
    }
}
