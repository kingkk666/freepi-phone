import SwiftUI

/// 广告位：只在开关打开时出现，位置固定在开关下面。实线框，高度收窄为原来的一半。
struct AdSlotView: View {
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                .overlay {
                    VStack(spacing: 2) {
                        Image(systemName: "megaphone")
                            .font(.caption)
                        Text(loaded ? "广告位" : "正在加载…")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
                .frame(height: 44)
            Text("广告让 FreePi 保持免费")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
        .onAppear {
            loaded = true      // 第一期只占位，接真实广告 SDK 时在这里请求
        }
    }
}
