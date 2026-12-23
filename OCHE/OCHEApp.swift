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

    /// SwiftUI draws the bar with these appearances, so the older
    /// `titleTextAttributes` proxy is ignored: the font has to go in here.
    private static func styleNavigationBar() {
        guard let title = UIFont(name: "Rajdhani-Bold", size: 20),
              let item = UIFont(name: "Rajdhani-SemiBold", size: 18) else { return }
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [.font: title, .foregroundColor: UIColor.white]
        appearance.backButtonAppearance.normal.titleTextAttributes = [.font: item]
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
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
