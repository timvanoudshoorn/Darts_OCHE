import SwiftUI
import SwiftData

@main
struct OCHEApp: App {
    @UIApplicationDelegateAdaptor(OcheAppDelegate.self) private var appDelegate
    @StateObject private var settings: SettingsStore

    init() {
        FontLoader.registerBundledFonts()
        SoundManager.configureAudioSession()
        _settings = StateObject(wrappedValue: SettingsStore())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                // Follows the system text size up to the largest standard
                // size (see appTextLimit).
                .dynamicTypeSize(...appTextLimit)
        }
        .modelContainer(for: [PlayerProfile.self, MatchRecord.self])
    }
}
