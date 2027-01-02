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
        case "teams":
            config.players = ["Tim", "Roan", "Sam", "Alexander"].enumerated().map { GamePlayer(name: $1, team: $0 % 2) }
            config.startingScore = 501
            return .play(.standard, config)
        case "gameover": return .screenshotGameOver
        case "evening": return .screenshotEvening
        case "eveningEnd": return .screenshotEveningEnd
        case "sessions": return .screenshotSessions
        case "killerlive": return .screenshotKillerLive
        default: return nil
        }
    }

    /// Killer after the claims: Tim is a Killer and is about to hunt, Roan has
    /// one life, Sam none.
    static func killerLive() -> some View {
        let players = [GamePlayer(name: "Tim"), GamePlayer(name: "Roan"), GamePlayer(name: "Sam")]
        var config = GameLaunchConfig()
        config.players = players
        let engine = KillerEngine(players: players, startingLives: 3)
        for n in [20, 19, 18] { _ = engine.throwAssignmentDart(Dart(value: n, multiplier: .single)) }
        _ = engine.throwDart(Dart(value: 20, multiplier: .triple))
        _ = engine.throwDart(.miss)
        _ = engine.throwDart(.miss)
        _ = engine.throwDart(Dart(value: 19, multiplier: .single))
        _ = engine.throwDart(.miss)
        _ = engine.throwDart(.miss)
        for _ in 0..<3 { _ = engine.throwDart(.miss) }
        return KillerGameView(config: config, engine: engine)
    }

    private static let sampleStandings = [
        EveningStanding(name: "Tim", legs: 4, points: 2104, darts: 108, highestCheckout: 96, legsPlayed: 8, firstNinePoints: 1490, firstNineDarts: 72, checkoutAttempts: 15, checkoutHits: 4, highestTurn: 140, bestLegDarts: 21, oneHundredPlus: 7, oneFortyPlus: 2, oneEightys: 0),
        EveningStanding(name: "Roan", legs: 3, points: 1980, darts: 111, highestCheckout: 121),
        EveningStanding(name: "Sam", legs: 1, points: 1402, darts: 99, highestCheckout: 40),
        EveningStanding(name: "Alexander", legs: 0, points: 1188, darts: 96, highestCheckout: 0),
    ]

    static func eveningCard() -> some View {
        ZStack {
            AmbientBackground()
            EveningCard(standings: sampleStandings, start: Date()) {}
                .padding(Spacing.xl)
        }
    }

    private static let sampleSession = PastSession(
        start: Date(), end: Date(), standings: sampleStandings,
        awards: [
            SessionAward(title: "Wall Painter", player: "Sam", detail: "14 darts off the board", icon: "paintbrush.fill"),
            SessionAward(title: "Breakfast Club", player: "Roan", detail: "scored 26, 5x", icon: "cup.and.saucer.fill"),
            SessionAward(title: "Bust King", player: "Tim", detail: "6 busts", icon: "crown.fill"),
            SessionAward(title: "Small Change", player: "Alexander", detail: "9 visits under 20", icon: "centsign.circle.fill"),
            SessionAward(title: "Wrong Neighbours", player: "Sam", detail: "17 darts in 1 or 5", icon: "arrow.left.and.right"),
            SessionAward(title: "Big Hitter", player: "Tim", detail: "140 in one visit", icon: "bolt.fill"),
        ])

    static func eveningEnd() -> some View {
        EveningSummaryView(session: sampleSession) {}
    }

    static func pastSessions() -> some View {
        PastSessionsView(sessions: [sampleSession])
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
