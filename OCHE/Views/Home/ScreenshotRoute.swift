import SwiftUI

#if DEBUG
/// Lets the CI take screenshots of single screens: launching the debug build
/// with `-screenshotRoute <name>` jumps straight to that screen. Not part of
/// release builds.
enum ScreenshotRoute {
    static func route(named name: String) -> Route? {
        let players = [GamePlayer(name: "Tim"), GamePlayer(name: "Roan"), GamePlayer(name: "Sam")]
        var config = GameLaunchConfig()
        config.players = players
        switch name {
        case "modeSelect": return .modeSelect
        case "daily": return .daily
        case "barney": return .play(.barney, config)
        case "doubles": return .play(.doubles, config)
        case "trainer": return .play(.checkoutTrainer, config)
        case "killer": return .play(.killer, config)
        case "clock": return .play(.aroundTheClock, config)
        case "cricket": return .play(.cricket, config)
        case "halveit": return .play(.halveIt, config)
        case "countup": return .play(.countUp, config)
        case "p170": return .play(.practice170, config)
        case "setup": return .setup(.standard)
        case "x01":
            config.players = Array(players.prefix(2))
            config.startingScore = 501
            return .play(.standard, config)
        case "gameover": return .screenshotGameOver
        default: return nil
        }
    }

    /// A finished 501 match with made-up darts, for the end screen.
    static func gameOver() -> some View {
        let players = [GamePlayer(name: "Tim"), GamePlayer(name: "Roan")]
        let visits: [[(Int, Multiplier)]] = [
            [(20, .triple), (20, .triple), (20, .single)],
            [(19, .triple), (19, .single), (3, .single)],
            [(20, .triple), (5, .single), (1, .single)],
            [(20, .triple), (20, .single), (20, .single)],
            [(19, .triple), (18, .triple), (20, .double)],
            [(20, .triple), (20, .triple), (17, .single)],
            [(20, .triple), (1, .single), (18, .single)],
            [(18, .triple), (20, .double), (20, .single)],
            [(20, .double), (0, .single), (0, .single)],
            [(20, .single), (14, .single), (20, .double)],
        ]
        var log: [DartLogEntry] = []
        for (n, visit) in visits.enumerated() {
            for (value, mult) in visit {
                log.append(DartLogEntry(playerIndex: n % 2, turnIndex: n / 2,
                                        dart: Dart(value: value, multiplier: mult)))
            }
        }
        var config = GameLaunchConfig()
        config.players = players
        return GameOverView(
            mode: .standard,
            players: players,
            winnerIndex: 0,
            dartLog: log,
            extraInfo: { $0 == 0 ? "0 left" : "112 left" },
            config: config
        )
    }
}
#endif
