import Foundation

/// 本地推理的桥。真正的 llama.cpp 用 XCFramework 引进来后接在这里，
/// 现在先按同样的接口写全，接引擎时只换这一层内部实现。
@MainActor
final class LlamaBridge: ObservableObject {
    enum BridgeError: LocalizedError {
        case engineMissing
        case memoryRejected(String)
        case thermalPaused
        case batteryLow
        case alreadyBusy

        var errorDescription: String? {
            switch self {
            case .engineMissing: return "推理引擎还没接入，装好 llama.cpp 后这里就能用"
            case .memoryRejected(let why): return "内存不够，先别加载：\(why)"
            case .thermalPaused: return "手机过热，先歇一会儿再生成"
            case .batteryLow: return "电量低于 20% 且没在充电，先别跑本地模型"
            case .alreadyBusy: return "上一段还没生成完"
            }
        }
    }

    /// 单个模型最多一次生成多少字符
    static let maxCharacters = 800
    /// 连续生成多少分钟后强制歇一口气
    static let continuousLimitSeconds: TimeInterval = 10 * 60

    @Published private(set) var loadedModelID: String?
    @Published private(set) var isGenerating = false
    @Published private(set) var charactersThisRun = 0

    private var continuousStartedAt: Date?

    /// 加载前套两道关：内存预检、电量预检
    func load(entry: LocalModelStore.Entry, thermal: ThermalGuard) throws {
        guard MemGuard.canLoad(modelBytes: entry.bytes) else {
            throw BridgeError.memoryRejected("当前已用 \(MemGuard.usageText)，模型要 \(entry.sizeText)")
        }
        guard !thermal.blocksLocalModelBecauseOfBattery else { throw BridgeError.batteryLow }
        // TODO: llama_model_load_from_file(url.path, params) —— 引擎接入后换掉这行
        loadedModelID = entry.id
    }

    func unload() {
        // TODO: llama_free(ctx)
        loadedModelID = nil
        charactersThisRun = 0
        continuousStartedAt = nil
    }

    /// 逐 token 往外吐，边吐边检查热状态和字数上限
    func generate(
        prompt: String,
        thermal: ThermalGuard,
        onToken: @escaping (String) -> Void
    ) async throws {
        guard loadedModelID != nil else { throw BridgeError.engineMissing }
        guard !isGenerating else { throw BridgeError.alreadyBusy }
        guard !thermal.shouldPauseGeneration else { throw BridgeError.thermalPaused }
        guard !thermal.blocksLocalModelBecauseOfBattery else { throw BridgeError.batteryLow }

        isGenerating = true
        defer { isGenerating = false }
        if continuousStartedAt == nil { continuousStartedAt = .now }

        var produced = 0
        while produced < Self.maxCharacters {
            if thermal.shouldPauseGeneration { throw BridgeError.thermalPaused }
            if let start = continuousStartedAt, Date().timeIntervalSince(start) > Self.continuousLimitSeconds {
                continuousStartedAt = .now
                throw BridgeError.thermalPaused
            }
            // TODO: llama_decode + llama_token_to_piece —— 引擎接入后换掉这段占位
            let piece = ""
            if piece.isEmpty { break }
            produced += piece.count
            charactersThisRun += piece.count
            onToken(piece)
        }
    }

    var engineReady: Bool {
        #if canImport(llama)
        true
        #else
        false
        #endif
    }
}
