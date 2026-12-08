import SwiftUI

struct WorkspaceView: View {
    @State private var files: [WorkspaceFile] = []
    @State private var editing: WorkspaceFile?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(files) { file in
                        Button {
                            editing = file
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(file.name)
                                Text("\(file.bytes) 字节 · \(file.updatedAt.formatted(date: .numeric, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("工作区")
                } footer: {
                    Text("手机只做编辑、推送、发布；本地编译和上架不做。")
                }

                if let message {
                    Section { Text(message).font(.caption).foregroundStyle(.secondary) }
                }
            }
            .navigationTitle("工程")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let file = WorkspaceFile(name: "未命名.md", text: "")
                        files.append(file)
                        editing = file
                    } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { file in
                WorkspaceEditorView(file: file) { updated, note in
                    if let index = files.firstIndex(where: { $0.id == updated.id }) {
                        files[index] = updated
                    }
                    message = note
                }
            }
            .overlay {
                if files.isEmpty {
                    ContentUnavailableView("工作区是空的", systemImage: "hammer",
                                           description: Text("点右上角加号新建一个文件"))
                }
            }
        }
    }
}

struct WorkspaceEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var file: WorkspaceFile
    @State private var publishing = false

    let onSave: (WorkspaceFile, String) -> Void

    init(file: WorkspaceFile, onSave: @escaping (WorkspaceFile, String) -> Void) {
        _file = State(initialValue: file)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $file.text)
                .font(.system(.body, design: .monospaced))
                .padding(8)
                .navigationTitle(file.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("取消") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(publishing ? "推送中…" : "推送") {
                            Task { await push() }
                        }
                        .disabled(publishing)
                    }
                }
        }
    }

    private func push() async {
        publishing = true
        defer { publishing = false }
        do {
            let note = try await GitHubClient.shared.push(file: file)
            onSave(file, note)
            dismiss()
        } catch {
            onSave(file, "推送失败：\(error.localizedDescription)")
        }
    }
}

struct WorkspaceFile: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var text: String
    var updatedAt = Date()

    var bytes: Int { text.utf8.count }
}
