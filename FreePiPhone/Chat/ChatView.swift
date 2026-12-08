import SwiftUI
import SwiftData

struct ChatView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var channels: ChannelStore
    @EnvironmentObject private var thermal: ThermalGuard
    @Query(sort: \ChatSession.updatedAt, order: .reverse) private var sessions: [ChatSession]

    @StateObject private var vm = ChatViewModel()
    @State private var current: ChatSession?
    @State private var channelPickerShown = false

    var body: some View {
        NavigationStack {
            Group {
                if let session = current {
                    messageList(session)
                } else {
                    ContentUnavailableView("还没有对话", systemImage: "bubble.left",
                                           description: Text("在下面输入第一句话"))
                }
            }
            .navigationTitle(current?.title ?? "聊天")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        channelPickerShown = true
                    } label: {
                        Label(channels.selected.title, systemImage: "arrow.triangle.2.circlepath")
                            .labelStyle(.titleAndIcon)
                            .font(.caption)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("新对话") { newSession() }
                }
            }
            .safeAreaInset(edge: .bottom) { composer }
            .sheet(isPresented: $channelPickerShown) {
                channelPicker
            }
            .alert("出错了", isPresented: .constant(vm.lastError != nil)) {
                Button("知道了") { vm.lastError = nil }
            } message: {
                Text(vm.lastError ?? "")
            }
        }
        .onAppear { if current == nil { newSession() } }
    }

    private func messageList(_ session: ChatSession) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(session.messages.sorted { $0.createdAt < $1.createdAt }) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .onChange(of: session.messages.count) { _, _ in
                if let last = session.messages.sorted(by: { $0.createdAt < $1.createdAt }).last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }

    private var composer: some View {
        HStack(spacing: 10) {
            TextField("说点什么…", text: $vm.draft, axis: .vertical)
                .lineLimit(1...5)
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))

            Button {
                Task {
                    guard let session = current else { return }
                    await vm.send(session: session, channel: channels.selected, context: context)
                }
            } label: {
                Image(systemName: vm.isStreaming ? "hourglass" : "arrow.up.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(vm.draft.isEmpty ? .gray : .yellow)
            }
            .disabled(vm.draft.isEmpty || vm.isStreaming)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var channelPicker: some View {
        NavigationStack {
            List(channels.channels) { channel in
                Button {
                    channels.selectedID = channel.id
                    channelPickerShown = false
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(channel.title)
                            Text(channel.kind.title + " · " + channel.model)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if channel.id == channels.selectedID {
                            Image(systemName: "checkmark").foregroundStyle(.yellow)
                        }
                    }
                }
            }
            .navigationTitle("选通道")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }

    private func newSession() {
        let session = ChatSession(title: "新对话")
        context.insert(session)
        try? context.save()
        current = session
    }
}

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == "user" { Spacer(minLength: 40) }
            Text(message.text)
                .padding(12)
                .background(message.role == "user" ? Color.yellow.opacity(0.22) : Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .textSelection(.enabled)
            if message.role != "user" { Spacer(minLength: 40) }
        }
    }
}
