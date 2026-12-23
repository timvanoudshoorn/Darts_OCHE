import SwiftUI
import SwiftData

@main
struct OCHEApp: App {
    @UIApplicationDelegateAdaptor(OcheAppDelegate.self) private var appDelegate
    @StateObject private var settings: SettingsStore

    init() {
        FontLoader.registerBundledFonts()
        SoundManager.configureAudioSession()
        Self.styleNavigationBar()
        _settings = StateObject(wrappedValue: SettingsStore())
    }

    private static func styleNavigationBar() {
        if let title = UIFont(name: "Rajdhani-Bold", size: 20) {
            UINavigationBar.appearance().titleTextAttributes = [.font: title]
        }
        if let item = UIFont(name: "Rajdhani-SemiBold", size: 17) {
            UIBarButtonItem.appearance().setTitleTextAttributes([.font: item], for: .normal)
        }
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
