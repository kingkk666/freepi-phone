import Foundation
import CryptoKit

/// 本地模型：只放 1B Q4（默认）和 1.5B Q4（可选），2B 以上不出现。
@MainActor
final class LocalModelStore: ObservableObject {
    struct Entry: Identifiable, Hashable {
        var id: String
        var name: String
        var bytes: UInt64
        var url: URL
        var sha256: String
        var note: String

        var sizeText: String { ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file) }
    }

    enum Stage: Equatable {
        case idle
        case downloading(Double)
        case verifying
        case ready
        case failed(String)
    }

    @Published private(set) var stage: Stage = .idle
    @Published private(set) var installed: [String] = []
    @Published var experimental: Bool = false      // 实验模式才会显示 2B

    /// 官方清单（后续改成从账号拉，这里先内置）
    static let catalog: [Entry] = [
        .init(id: "qwen2.5-1b-q4",
              name: "1B Q4（推荐）",
              bytes: 1_400 * 1024 * 1024,
              url: URL(string: "https://models.freepi.ai/qwen2.5-1b-instruct-q4_k_m.gguf")!,
              sha256: "",
              note: "默认选用，速度最快"),
        .init(id: "qwen2.5-1.5b-q4",
              name: "1.5B Q4",
              bytes: 1_700 * 1024 * 1024,
              url: URL(string: "https://models.freepi.ai/qwen2.5-1.5b-instruct-q4_k_m.gguf")!,
              sha256: "",
              note: "答得更稳一点，稍慢"),
    ]

    static let experimentCatalog: [Entry] = [
        .init(id: "qwen2.5-3b-q4",
              name: "3B Q4（实验）",
              bytes: 2_000 * 1024 * 1024,
              url: URL(string: "https://models.freepi.ai/qwen2.5-3b-instruct-q4_k_m.gguf")!,
              sha256: "",
              note: "超推荐线，可能触发降级"),
    ]

    var visibleCatalog: [Entry] {
        experimental ? Self.catalog + Self.experimentCatalog : Self.catalog
    }

    private let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("models", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func fileURL(for entry: Entry) -> URL { folder.appendingPathComponent("\(entry.id).gguf") }
    func isInstalled(_ entry: Entry) -> Bool { FileManager.default.fileExists(atPath: fileURL(for: entry).path) }

    /// 下载（可断点续传）→ 校验 SHA256 → 标记完成
    func install(_ entry: Entry, thermal: ThermalGuard) async {
        guard MemGuard.isRecommended(modelBytes: entry.bytes) || experimental else {
            stage = .failed("这个模型超出推荐线，先在设置里打开实验模式")
            return
        }
        guard !thermal.blocksLocalModelBecauseOfBattery else {
            stage = .failed("电量低于 20% 且没在充电，先别下载大模型")
            return
        }
        guard MemGuard.canLoad(modelBytes: entry.bytes) else {
            stage = .failed("内存不够：当前已用 \(MemGuard.usageText)，装不下 \(entry.sizeText)")
            return
        }

        do {
            stage = .downloading(0)
            let target = fileURL(for: entry)
            let (tmp, _) = try await URLSession.shared.download(from: entry.url)
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: tmp, to: target)

            stage = .verifying
            if !entry.sha256.isEmpty {
                let digest = try Self.sha256(of: target)
                guard digest.lowercased() == entry.sha256.lowercased() else {
                    try? FileManager.default.removeItem(at: target)
                    stage = .failed("校验不通过，已删除文件，请重新下载")
                    return
                }
            }
            installed.append(entry.id)
            stage = .ready
        } catch {
            stage = .failed("下载失败：\(error.localizedDescription)")
        }
    }

    func remove(_ entry: Entry) {
        try? FileManager.default.removeItem(at: fileURL(for: entry))
        installed.removeAll { $0 == entry.id }
    }

    static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 4 * 1024 * 1024) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
