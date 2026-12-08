import SwiftUI
import SwiftData

@main
struct FreePiPhoneApp: App {
    @StateObject private var thermal = ThermalGuard()
    @StateObject private var channels = ChannelStore()
    @StateObject private var localModels = LocalModelStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(thermal)
                .environmentObject(channels)
                .environmentObject(localModels)
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: [ChatSession.self, ChatMessage.self, LogRecord.self])
    }
}
