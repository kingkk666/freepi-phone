import SwiftUI

struct RootView: View {
    @EnvironmentObject private var thermal: ThermalGuard
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            ChatView()
                .tabItem { Label("聊天", systemImage: "bubble.left.and.bubble.right") }

            SessionListView()
                .tabItem { Label("会话", systemImage: "text.bubble") }

            WorkspaceView()
                .tabItem { Label("工程", systemImage: "hammer") }

            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(.yellow)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { thermal.refresh() }
        }
    }
}
