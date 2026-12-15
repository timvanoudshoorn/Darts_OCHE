import Foundation

/// One challenge per day, the same for everyone on the phone. It is an
/// ordinary game with fixed options, so it works alone and against each other.
struct DailyChallenge: Hashable, Codable {
    /// "2026-12-15".
    var key: String
    var mode: GameMode
    var seed: UInt64
    var rules: String

    static func on(_ date: Date, calendar: Calendar = .current) -> DailyChallenge {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let key = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? date
        let day = max(0, calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0)
        let seed = UInt64(day)

        switch day % 4 {
        case 0:
            return DailyChallenge(key: key, mode: .checkoutTrainer, seed: seed, rules: "Take out 5 finishes up to 100. Today's numbers are fixed.")
        case 1:
            return DailyChallenge(key: key, mode: .barney, seed: seed, rules: "Score as many Barney points as you can.")
        case 2:
            let target = DailyChallenge.doubleTarget(seed: seed)
            return DailyChallenge(key: key, mode: .doubles, seed: seed, rules: "Hit \(DoublesEngine.label(target)) as often as you can in 5 turns.")
        default:
            return DailyChallenge(key: key, mode: .countUp, seed: seed, rules: "Score as high as you can in 5 rounds.")
        }
    }

    static func doubleTarget(seed: UInt64) -> Int {
        var generator = ShuffleGenerator(seed: seed)
        return Int.random(in: 1...20, using: &generator)
    }

    /// Fixes the options of the game.
    func apply(to config: inout GameLaunchConfig) {
        config.dailyKey = key
        config.handicaps = []
        config.botLevel = nil
        config.totalRounds = 5
        config.maxFinish = 100
        config.doubleTarget = Self.doubleTarget(seed: seed)
    }

    /// What a player scored in a daily game; higher is better.
    static func score(mode: GameMode, log: [DartLogEntry], player: Int) -> Int {
        let own = log.filter { $0.playerIndex == player }
        switch mode {
        case .barney:
            return own.reduce(0) { $0 + BarneyState.points($1.dart, at: $1.target ?? 0) }
        case .checkoutTrainer, .doubles:
            return own.filter(\.isCheckoutHit).count
        default:
            return own.reduce(0) { $0 + $1.dart.points }
        }
    }
}
