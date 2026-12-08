import Foundation
import SwiftData

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var draft: String = ""
    @Published var isStreaming: Bool = false
    @Published var lastError: String?
    @Published var transient: String?       // 收据、提示这类一行字

    private let client = OnlineClient()

    func send(session: ChatSession, channel: ModelChannel, context: ModelContext) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        draft = ""
        lastError = nil

        let userMessage = ChatMessage(role: "user", text: text)
        userMessage.session = session
        context.insert(userMessage)

        let reply = ChatMessage(role: "assistant", text: "")
        reply.session = session
        context.insert(reply)
        try? context.save()

        isStreaming = true
        let history = session.messages
            .sorted { $0.createdAt < $1.createdAt }
            .map { ($0.role, $0.text) }

        do {
            _ = try await client.stream(channel: channel, history: history) { piece in
                Task { @MainActor in
                    reply.text += piece
                }
            }
            session.updatedAt = .now
            if session.title.isEmpty || session.title == "新对话" {
                session.title = String(text.prefix(12))
            }
        } catch {
            lastError = error.localizedDescription
        }

        try? context.save()
        isStreaming = false
    }
}
