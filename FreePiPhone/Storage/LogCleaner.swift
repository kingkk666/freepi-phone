import Foundation
import SwiftData

/// 日志清理：设置页手动清和聊天里说人话清，走同一套逻辑。
/// 三条铁律：执行前报数、执行后一行收据、钉住的不动。
@MainActor
final class LogCleaner {
    struct Preview {
        var sessions: Int
        var messages: Int
        var bytes: Int
        var pinnedKept: Int
        var description: String { "将删除 \(sessions) 个会话、\(messages) 条消息，约 \(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))，钉住的 \(pinnedKept) 个保留" }
    }

    /// 一条自然语言命令解析出来的动作
    enum Action: Equatable {
        case olderThan(days: Int)
        case onlyRuntimeLogs
        case keyword(String)
        case until(Date)
        case freeSpaceOnly
        case allButPinned
    }

    private let context: ModelContext
    init(context: ModelContext) { self.context = context }

    /// 把「清理 30 天前的日志」这类话解析成动作
    static func parse(_ text: String) -> Action? {
        let t = text.lowercased()
        if t.contains("看") || t.contains("多少") || t.contains("占用") { return .freeSpaceOnly }
        if t.contains("运行日志") { return .onlyRuntimeLogs }
        if let days = firstNumber(in: text), t.contains("天") { return .olderThan(days: days) }
        if t.contains("全部") || t.contains("清空") { return .allButPinned }
        return nil
    }

    private static func firstNumber(in text: String) -> Int? {
        let digits = text.compactMap { $0.isNumber ? $0 : nil }
        return Int(String(digits))
    }

    /// 先报数，不删
    func preview(_ action: Action) -> Preview {
        let sessions = (try? context.fetch(FetchDescriptor<ChatSession>())) ?? []
        let messages = (try? context.fetch(FetchDescriptor<ChatMessage>())) ?? []
        let logs = (try? context.fetch(FetchDescriptor<LogRecord>())) ?? []

        let cutoff = Calendar.current.date(byAdding: .day, value: 0, to: .now) ?? .now
        var hitSessions: [ChatSession] = []
        var hitMessages: [ChatMessage] = []
        var bytes = 0
        var pinnedKept = 0

        switch action {
        case .freeSpaceOnly:
            bytes = logs.reduce(0) { $0 + $1.bytes } + messages.reduce(0) { $0 + $1.text.utf8.count }
            return Preview(sessions: 0, messages: 0, bytes: bytes, pinnedKept: 0)
        case .olderThan(let days):
            let date = Calendar.current.date(byAdding: .day, value: -days, to: cutoff) ?? cutoff
            hitSessions = sessions.filter { $0.createdAt < date }
            hitMessages = messages.filter { $0.createdAt < date }
        case .until(let date):
            hitSessions = sessions.filter { $0.createdAt < date }
            hitMessages = messages.filter { $0.createdAt < date }
        case .keyword(let word):
            hitSessions = sessions.filter { $0.title.contains(word) }
            hitMessages = messages.filter { $0.text.contains(word) }
        case .onlyRuntimeLogs:
            bytes = logs.filter { $0.kind == "runtime" }.reduce(0) { $0 + $1.bytes }
            return Preview(sessions: 0, messages: 0, bytes: bytes, pinnedKept: 0)
        case .allButPinned:
            hitSessions = sessions
            hitMessages = messages
        }

        hitSessions.removeAll { $0.isPinned }
        hitMessages.removeAll { $0.isPinned }
        pinnedKept = sessions.filter(\.isPinned).count
        bytes = hitMessages.reduce(0) { $0 + $1.text.utf8.count }
        return Preview(sessions: hitSessions.count, messages: hitMessages.count, bytes: bytes, pinnedKept: pinnedKept)
    }

    /// 真正执行，返回一行中文收据
    @discardableResult
    func run(_ action: Action) -> String {
        let p = preview(action)
        guard p.sessions > 0 || p.messages > 0 || p.bytes > 0 else { return "没有需要清理的内容" }

        let sessions = (try? context.fetch(FetchDescriptor<ChatSession>())) ?? []
        let messages = (try? context.fetch(FetchDescriptor<ChatMessage>())) ?? []
        let logs = (try? context.fetch(FetchDescriptor<LogRecord>())) ?? []

        switch action {
        case .freeSpaceOnly:
            return "当前日志与消息约 \(ByteCountFormatter.string(fromByteCount: Int64(p.bytes), countStyle: .file))，未删除任何内容"
        case .onlyRuntimeLogs:
            for log in logs where log.kind == "runtime" { context.delete(log) }
        case .olderThan(let days):
            let date = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
            for s in sessions where s.createdAt < date && !s.isPinned { context.delete(s) }
            for m in messages where m.createdAt < date && !m.isPinned { context.delete(m) }
        case .until(let date):
            for s in sessions where s.createdAt < date && !s.isPinned { context.delete(s) }
            for m in messages where m.createdAt < date && !m.isPinned { context.delete(m) }
        case .keyword(let word):
            for s in sessions where s.title.contains(word) && !s.isPinned { context.delete(s) }
            for m in messages where m.text.contains(word) && !m.isPinned { context.delete(m) }
        case .allButPinned:
            for s in sessions where !s.isPinned { context.delete(s) }
            for m in messages where !m.isPinned { context.delete(m) }
        }

        try? context.save()
        return "已清理：\(p.sessions) 个会话、\(p.messages) 条消息，释放约 \(ByteCountFormatter.string(fromByteCount: Int64(p.bytes), countStyle: .file))；钉住的 \(p.pinnedKept) 个保留"
    }
}
