import SwiftUI
import SwiftData

@main
struct OCHEApp: App {
    @StateObject private var settings: SettingsStore

    init() {
        FontLoader.registerBundledFonts()
        _settings = StateObject(wrappedValue: SettingsStore())
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(settings)
                // Scales up to the first accessibility size; beyond that the
                // fixed-layout game screens would clip.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .modelContainer(for: [PlayerProfile.self, MatchRecord.self])
    }
}
