import Foundation

/// 账号登录：和电脑版同一套账号体系，换回来的令牌只进钥匙串。
struct AuthClient {
    static let shared = AuthClient()

    enum AuthError: LocalizedError {
        case badURL
        case wrongPassword
        case locked(String)
        case offline

        var errorDescription: String? {
            switch self {
            case .badURL: return "账号服务地址不对"
            case .wrongPassword: return "账号或密码不对"
            case .locked(let why): return "登录被拦下：\(why)"
            case .offline: return "连不上账号服务，检查网络后重试"
            }
        }
    }

    private var server: String { UserDefaults.standard.string(forKey: "account.server") ?? "https://api.freepi.ai" }

    /// 登录成功就把令牌写进钥匙串
    func login(username: String, password: String) async throws -> String {
        guard let url = URL(string: server + "/auth/login") else { throw AuthError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "username": username,
            "password": password,
            "device": "iphone",
        ])

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw AuthError.offline }
            switch http.statusCode {
            case 200...299:
                guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let token = json["token"] as? String else { throw AuthError.wrongPassword }
                Keychain.save(token, for: Keychain.accountTokenKey)
                return token
            case 401, 403:
                throw AuthError.wrongPassword
            case 423:
                throw AuthError.locked("账号被锁定，或需要双重认证")
            default:
                throw AuthError.offline
            }
        } catch let error as AuthError {
            throw error
        } catch {
            throw AuthError.offline
        }
    }

    func logout() {
        Keychain.delete(Keychain.accountTokenKey)
    }

    var isLoggedIn: Bool { Keychain.read(Keychain.accountTokenKey) != nil }
}
