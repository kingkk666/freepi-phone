import Foundation

/// 两条通道：账号免费额度 / 自带密钥。会话里随时切。
enum ChannelKind: String, Codable, CaseIterable, Identifiable {
    case freeQuota
    case ownKey

    var id: String { rawValue }
    var title: String {
        switch self {
        case .freeQuota: return "免费额度"
        case .ownKey: return "自己的密钥"
        }
    }
}

struct ModelChannel: Codable, Identifiable, Hashable {
    var id: String
    var kind: ChannelKind
    var title: String
    var baseURL: String
    var model: String

    /// 钥匙串里的 key 名（自带密钥时用）
    var keychainKey: String? { kind == .ownKey ? Keychain.providerKey(id) : nil }

    static let freeDefault = ModelChannel(
        id: "free-default",
        kind: .freeQuota,
        title: "FreePi 免费通道",
        baseURL: "https://api.freepi.ai/v1",
        model: "deepseek-v4-flash"
    )

    static let ownDefault = ModelChannel(
        id: "own-default",
        kind: .ownKey,
        title: "自带密钥",
        baseURL: "https://api.deepseek.com/v1",
        model: "deepseek-chat"
    )
}

/// 通道与模型的本地登记表
@MainActor
final class ChannelStore: ObservableObject {
    @Published var channels: [ModelChannel] = [.freeDefault, .ownDefault]
    @Published var selectedID: String = ModelChannel.freeDefault.id

    var selected: ModelChannel {
        channels.first { $0.id == selectedID } ?? channels[0]
    }

    func credentials(for channel: ModelChannel) -> String? {
        channel.kind == .freeQuota
            ? Keychain.read(Keychain.accountTokenKey)
            : Keychain.read(Keychain.providerKey(channel.id))
    }
}
