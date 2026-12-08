import Foundation
import UIKit

/// 热控与电量守卫：宁可慢，不许把手机烤了。
@MainActor
final class ThermalGuard: ObservableObject {
    @Published private(set) var state: ProcessInfo.ThermalState = .nominal
    @Published private(set) var batteryLevel: Float = 1.0
    @Published private(set) var isCharging: Bool = true
    @Published private(set) var shouldPauseGeneration: Bool = false
    @Published private(set) var shouldUnloadModel: Bool = false

    private var observer: NSObjectProtocol?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        refresh()
        observer = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func refresh() {
        state = ProcessInfo.processInfo.thermalState
        batteryLevel = UIDevice.current.batteryLevel
        isCharging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full

        switch state {
        case .nominal:
            shouldPauseGeneration = false
            shouldUnloadModel = false
        case .fair:
            shouldPauseGeneration = false   // 降速：线程数减半由调用方处理
            shouldUnloadModel = false
        case .serious:
            shouldPauseGeneration = true
            shouldUnloadModel = false
        case .critical:
            shouldPauseGeneration = true
            shouldUnloadModel = true
        @unknown default:
            shouldPauseGeneration = false
            shouldUnloadModel = false
        }
    }

    /// 低电量且没在充电时不许启动本地模型
    var blocksLocalModelBecauseOfBattery: Bool {
        batteryLevel >= 0 && batteryLevel < 0.2 && !isCharging
    }

    /// 实际可用的线程数：热了就用 1 条
    var threadCount: Int {
        state == .nominal ? 2 : 1
    }

    var stateText: String {
        switch state {
        case .nominal: return "正常"
        case .fair: return "偏热"
        case .serious: return "严重，暂停生成"
        case .critical: return "过热，卸载模型"
        @unknown default: return "未知"
        }
    }
}
