import SwiftUI

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var password = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("账号") {
                    TextField("账号", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                    SecureField("密码", text: $password)
                        .textContentType(.password)
                }

                Section {
                    Button(busy ? "正在登录…" : "登录") { Task { await signIn() } }
                        .disabled(username.isEmpty || password.isEmpty || busy)
                } footer: {
                    if let error {
                        Text(error).foregroundStyle(.red)
                    } else {
                        Text("登录令牌只存本机钥匙串，不写日志、不上传。")
                    }
                }

                Section("没登录也能用") {
                    Text("只用自带密钥模式：在通道设置里填你自己的接口地址和密钥。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func signIn() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            _ = try await AuthClient.shared.login(username: username, password: password)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
