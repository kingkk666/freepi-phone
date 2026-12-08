import Foundation

/// OpenAI 兼容的流式客户端：逐行读 SSE，边收边给界面。
@MainActor
final class OnlineClient {
    enum ClientError: LocalizedError {
        case badURL
        case unauthorized
        case quotaExhausted
        case server(Int)
        case empty

        var errorDescription: String? {
            switch self {
            case .badURL: return "接口地址不对，检查通道设置"
            case .unauthorized: return "令牌失效，请重新登录或换密钥"
            case .quotaExhausted: return "免费额度用完了，可切到自己的密钥"
            case .server(let code): return "服务端返回 \(code)"
            case .empty: return "没有收到内容，请重试"
            }
        }
    }

    /// 流式对话：每收到一段就回调一次
    func stream(
        channel: ModelChannel,
        history: [(String, String)],
        onDelta: @escaping (String) -> Void
    ) async throws -> String {
        guard let url = URL(string: channel.baseURL + "/chat/completions") else { throw ClientError.badURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = credential(for: channel) {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let body: [String: Any] = [
            "model": channel.model,
            "stream": true,
            "messages": history.map { ["role": $0.0, "content": $0.1] },
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        if let http = response as? HTTPURLResponse {
            switch http.statusCode {
            case 200...299: break
            case 401, 403: throw ClientError.unauthorized
            case 429: throw ClientError.quotaExhausted
            default: throw ClientError.server(http.statusCode)
            }
        }

        var full = ""
        for try await line in bytes.lines {
            guard line.hasPrefix("data:") else { continue }
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payload == "[DONE]" { break }
            guard let data = payload.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let delta = choices.first?["delta"] as? [String: Any],
                  let piece = delta["content"] as? String else { continue }
            full += piece
            onDelta(piece)
        }

        guard !full.isEmpty else { throw ClientError.empty }
        return full
    }

    private func credential(for channel: ModelChannel) -> String? {
        switch channel.kind {
        case .freeQuota: return Keychain.read(Keychain.accountTokenKey)
        case .ownKey: return Keychain.read(Keychain.providerKey(channel.id))
        }
    }
}
