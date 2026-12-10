import Foundation

/// How scores are typed in during a match.
enum InputMode: String, Codable, Hashable, CaseIterable {
    /// Tap every dart on the number pad (what the app has always done).
    case perDart
    /// Type the total of the three darts, then answer a follow-up question
    /// where it matters (darts used to finish, darts thrown at a double).
    case visitTotal

    var title: String {
        switch self {
        case .perDart: return "Per Dart"
        case .visitTotal: return "Visit Total"
        }
    }
}

/// All the configuration a `SetupView` can collect, regardless of mode.
/// The relevant subset is read by `GameRouterView` to build the engine for
/// the chosen `GameMode`.
struct GameLaunchConfig: Hashable, Codable {
    var players: [GamePlayer] = []

    /// How each player enters scores (by index into `players`). Anyone not
    /// listed uses `inputMode`. Can be changed mid-game from the game screen.
    var inputMode: InputMode = .perDart
    var playerInputModes: [InputMode] = []

    func inputMode(forPlayer index: Int) -> InputMode {
        index < playerInputModes.count ? playerInputModes[index] : inputMode
    }

    /// Same match, but the second player throws first and the first player
    /// moves to the back. Input modes move along with their players.
    func rotatedStarter() -> GameLaunchConfig {
        guard players.count > 1 else { return self }
        var next = self
        next.players = Array(players.dropFirst()) + [players[0]]
        let modes = players.indices.map { inputMode(forPlayer: $0) }
        next.playerInputModes = Array(modes.dropFirst()) + [modes[0]]
        return next
    }

    // Standard Darts
    var startingScore: Int = 501

    // Around the Clock
    var finishOnBull: Bool = true
    var multipliersCount: Bool = true
    var reverse: Bool = false

    // Cricket
    var cutThroat: Bool = false

    // Count-Up
    var totalRounds: Int = 7

    // Killer
    var startingLives: Int = 3
}
