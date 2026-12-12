import SwiftUI
import SwiftData
import UIKit

/// What a game shows on the TV.
struct TVScore: Equatable {
    struct Row: Equatable {
        var name: String
        /// The big number: points left, score, lives or target.
        var value: String
        var note: String = ""
        var colorHex = 0
        var photo: Data? = nil
    }

    var title: String
    var rows: [Row]
    var active: Int
    var darts: [Dart] = []
    var winner: Int? = nil
}

/// The running match, as the TV sees it.
final class TVDisplay: ObservableObject {
    static let shared = TVDisplay()

    @Published private(set) var score: TVScore? = nil
    private var owner: UUID? = nil

    func show(_ score: TVScore, from owner: UUID) {
        self.owner = owner
        self.score = score
    }

    /// Only the game that is on screen may clear it: a new match can appear
    /// before the old one has gone.
    func clear(from owner: UUID) {
        guard self.owner == owner else { return }
        self.owner = nil
        score = nil
    }
}

/// Sends a game's score to the TV while the game is on screen.
private struct TVScorePublisher: ViewModifier {
    let score: TVScore
    @Query private var profiles: [PlayerProfile]
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { publish(score) }
            .onChange(of: score) { publish($0) }
            .onDisappear { TVDisplay.shared.clear(from: id) }
    }

    /// Adds each player's colour and photo; the TV has no database.
    private func publish(_ score: TVScore) {
        var score = score
        for i in score.rows.indices {
            let name = score.rows[i].name
            let profile = profiles.profile(named: name)
            let chosen = profile?.colorHex ?? 0
            score.rows[i].colorHex = chosen != 0 ? chosen : PlayerPalette.automatic(for: name)
            score.rows[i].photo = profile?.photoData
        }
        TVDisplay.shared.show(score, from: id)
    }
}

extension View {
    func tvScoreboard(_ score: TVScore) -> some View {
        modifier(TVScorePublisher(score: score))
    }
}

// MARK: - The external screen

/// Gives a TV (AirPlay screen mirroring or a cable) its own scoreboard
/// instead of a copy of the phone.
final class OcheAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            configuration.delegateClass = TVSceneDelegate.self
        }
        return configuration
    }
}

final class TVSceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: TVScoreboardView())
        window.isHidden = false
        self.window = window
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        window = nil
    }
}
