import SwiftUI
import SwiftData

struct SessionListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ChatSession.updatedAt, order: .reverse) private var sessions: [ChatSession]

    var body: some View {
        NavigationStack {
            List {
                ForEach(sessions) { session in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.title.isEmpty ? "未命名" : session.title)
                            Text(session.updatedAt.formatted(date: .numeric, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            session.isPinned.toggle()
                            try? context.save()
                        } label: {
                            Image(systemName: session.isPinned ? "pin.fill" : "pin")
                                .foregroundStyle(session.isPinned ? .yellow : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet where !sessions[index].isPinned {
                        context.delete(sessions[index])
                    }
                    try? context.save()
                }
            }
            .navigationTitle("会话")
            .overlay {
                if sessions.isEmpty {
                    ContentUnavailableView("还没有会话", systemImage: "text.bubble")
                }
            }
        }
    }
}
