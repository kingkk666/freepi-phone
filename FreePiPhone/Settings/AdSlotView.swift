import SwiftUI

/// 广告位：只在开关打开时出现，位置固定在开关下面。
struct AdSlotView: View {
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.yellow.opacity(0.10))
                .overlay {
                    VStack(spacing: 4) {
                        Image(systemName: "megaphone")
                            .font(.title3)
                        Text(loaded ? "广告位" : "正在加载…")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                .frame(height: 88)
            Text("广告让 FreePi 保持免费")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
        .onAppear {
            loaded = true      // 第一期只占位，接真实广告 SDK 时在这里请求
        }
    }
}
