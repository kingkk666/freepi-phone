import Foundation

/// 手机端只做单文件提交：走 contents API，够用且不依赖 git 客户端。
struct GitHubClient {
    static let shared = GitHubClient()

    enum PushError: LocalizedError {
        case notConfigured
        case http(Int, String)

        var errorDescription: String? {
            switch self {
            case .notConfigured: return "没有配置仓库或令牌"
            case .http(let code, let body): return "GitHub 返回 \(code)：\(body)"
            }
        }
    }

    /// 仓库存在 UserDefaults 里（不含密钥）；令牌走钥匙串
    var repo: String { UserDefaults.standard.string(forKey: "github.repo") ?? "" }
    var token: String? { Keychain.read("github.token") }

    func push(file: WorkspaceFile, branch: String = "main", message: String? = nil) async throws -> String {
        guard !repo.isEmpty, let token else { throw PushError.notConfigured }
        let path = file.name
        let encodedPath = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        let urlString = "https://api.github.com/repos/\(repo)/contents/\(encodedPath)"
        guard let url = URL(string: urlString) else { throw PushError.notConfigured }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")

        // 已存在就拿 sha，避免 422
        let sha = try await existingSha(path: path, branch: branch)
        var body: [String: Any] = [
            "message": message ?? "手机端更新 \(path)",
            "content": Data(file.text.utf8).base64EncodedString(),
            "branch": branch,
        ]
        if let sha { body["sha"] = sha }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw PushError.http(0, "无响应") }
        guard (200...299).contains(http.statusCode) else {
            throw PushError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        return "已推送到 \(repo)：\(path)"
    }

    private func existingSha(path: String, branch: String) async throws -> String? {
        guard let token, let url = URL(string: "https://api.github.com/repos/\(repo)/contents/\(path)?ref=\(branch)") else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["sha"] as? String
    }
}
