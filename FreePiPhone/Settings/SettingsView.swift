import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var thermal: ThermalGuard
    @EnvironmentObject private var localModels: LocalModelStore
    @AppStorage("log.retentionDays") private var retentionDays: Int = 30
    @AppStorage("ads.show") private var showAds: Bool = true
    @State private var cleanerMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                // 1 账号与安全
                Section("账号与安全") {
                    LabeledContent("登录状态", value: Keychain.read(Keychain.accountTokenKey) == nil ? "未登录" : "已登录")
                    LabeledContent("双重认证", value: "开启")
                    NavigationLink("登录设备") { DeviceListView() }
                }

                // 2 日志保留天数
                Section("日志保留天数") {
                    Picker("保留", selection: $retentionDays) {
                        Text("7 天").tag(7)
                        Text("30 天").tag(30)
                        Text("90 天").tag(90)
                        Text("永久").tag(0)
                    }
                    Button("现在清理一次") {
                        let cleaner = LogCleaner(context: context)
                        cleanerMessage = cleaner.run(.olderThan(days: retentionDays == 0 ? 3650 : retentionDays))
                    }
                    if let cleanerMessage {
                        Text(cleanerMessage).font(.caption).foregroundStyle(.secondary)
                    }
                }

                // 3 存储占用
                Section("存储占用") {
                    LabeledContent("会话与日志", value: SessionStorageReport.text(context: context))
                    LabeledContent("本地模型", value: localModels.installed.isEmpty ? "未安装" : "\(localModels.installed.count) 个")
                }

                // 4 性能面板
                Section("性能面板") {
                    LabeledContent("内存占用", value: MemGuard.usageText)
                    LabeledContent("热状态", value: thermal.stateText)
                    LabeledContent("线程数", value: "\(thermal.threadCount)")
                    LabeledContent("电量", value: "\(Int((thermal.batteryLevel < 0 ? 1 : thermal.batteryLevel) * 100))%")
                }

                // 5 关于
                Section("关于") {
                    LabeledContent("版本", value: "0.1.0（一期）")
                    LabeledContent("构建", value: "FreePi 手机版 · 个人自用")
                }

                // 6 广告 —— 设置页最下面一块：开关在上，广告位就在开关下面
                Section {
                    Toggle("显示广告", isOn: $showAds)
                    if showAds {
                        AdSlotView()
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                } header: {
                    Text("广告")
                } footer: {
                    Text(showAds
                         ? "广告显示并正常请求，可正常使用免费额度。"
                         : "已关闭：不请求广告、不显示广告位，免费额度照常可用。")
                }
            }
            .navigationTitle("设置")
        }
    }
}

enum SessionStorageReport {
    @MainActor
    static func text(context: ModelContext) -> String {
        let messages = (try? context.fetch(FetchDescriptor<ChatMessage>())) ?? []
        let bytes = messages.reduce(0) { $0 + $1.text.utf8.count }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}

struct DeviceListView: View {
    var body: some View {
        List {
            Section {
                LabeledContent("iPhone 14 Plus", value: "本机 · 当前")
            }
            Section {
                Button("全部踢下线", role: .destructive) { }
            } footer: {
                Text("异常登录可以从这里一键踢掉。")
            }
        }
        .navigationTitle("登录设备")
    }
}
