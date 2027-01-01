import Foundation
import SwiftUI

/// Navigation destinations for the single root `NavigationStack`.
enum Route: Hashable, Codable {
    case modeSelect
    case tournament
    case setup(GameMode)
    case bullThrow(GameMode, GameLaunchConfig)
    case pickStarter(GameMode, GameLaunchConfig)
    case play(GameMode, GameLaunchConfig)
    case daily
    case dailySetup(DailyChallenge)
    #if DEBUG
    case screenshotGameOver
    case screenshotKillerLive
    case screenshotEvening
    case screenshotEveningEnd
    case screenshotSessions
    #endif
}

/// Owns the navigation path so any screen (in particular `GameOverView`) can
/// jump back to Home or replace itself with a fresh match without threading
/// bindings through every game view.
final class AppRouter: ObservableObject {
    @Published var path = NavigationPath()
    /// The tournament in progress (or just won), kept between launches.
    @Published var tournament: Tournament? = Tournament.load() {
        didSet { Tournament.save(tournament) }
    }

    /// Starts a match, going past the screen that decides who throws first
    /// when there is something to decide.
    func startMatch(mode: GameMode, config: GameLaunchConfig) {
        var config = config
        let method = StartMethod.resolve(
            config.startMethod ?? .inOrder,
            mode: mode,
            players: config.players.count,
            hasBot: config.players.contains { $0.botLevel != nil }
        )
        config.startMethod = method
        switch method {
        case .bullOff: path.append(Route.bullThrow(mode, config))
        case .coinToss, .random: path.append(Route.pickStarter(mode, config))
        case .inOrder: path.append(Route.play(mode, config))
        }
    }

    func popToRoot() {
        path = NavigationPath()
    }

    /// Pops the current "play" destination and pushes a fresh one with the
    /// same configuration — used by "Play Again" to get a brand-new engine
    /// instance (and thus a clean `@StateObject`/state history).
    func restart(mode: GameMode, config: GameLaunchConfig) {
        // A new number makes it a different screen: replacing the route with
        // an equal one would keep the finished game on screen.
        var config = config
        config.rematch = (config.rematch ?? 0) + 1
        config.resumeID = nil
        if !path.isEmpty { path.removeLast() }
        path.append(Route.play(mode, config))
    }
}
