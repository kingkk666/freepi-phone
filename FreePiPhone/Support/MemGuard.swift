import Foundation

/// 内存两条线：推荐线 1.8 GB，硬红线 2 GB。加载前先算一遍，超了就拒绝，不许闪退。
enum MemGuard {
    static let recommendLine: UInt64 = 1_800 * 1024 * 1024
    static let hardLine: UInt64 = 2_000 * 1024 * 1024
    static let headroom: UInt64 = 300 * 1024 * 1024
    /// 预检线比硬线低 100 MB，留出加载过程中的瞬时峰值
    static let precheckLine: UInt64 = 1_900 * 1024 * 1024

    /// 当前进程实际占用（resident_size）
    static func currentUsage() -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return kr == KERN_SUCCESS ? info.resident_size : 0
    }

    /// 能不能装得下这个模型
    static func canLoad(modelBytes: UInt64) -> Bool {
        currentUsage() + modelBytes + headroom <= precheckLine
    }

    /// 进了推荐位没有
    static func isRecommended(modelBytes: UInt64) -> Bool {
        modelBytes <= recommendLine
    }

    static var usageText: String {
        ByteCountFormatter.string(fromByteCount: Int64(currentUsage()), countStyle: .memory)
    }
}
