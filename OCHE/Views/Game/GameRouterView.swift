import SwiftUI
import SwiftData

/// Builds the right engine + game view for a `Route.play(mode, config)`.
struct GameRouterView: View {
    let mode: GameMode
    let config: GameLaunchConfig

    @EnvironmentObject private var settings: SettingsStore
    @Query private var profiles: [PlayerProfile]
    @State private var introDone = false

    /// Everyone in this match who has walk-on music, in throwing order.
    private var walkOns: [WalkOnView.Entry] {
        config.players.compactMap { player in
            guard player.botLevel == nil,
                  let profile = profiles.profile(named: player.name),
                  let file = profile.walkOnFile else { return nil }
            return WalkOnView.Entry(name: profile.name, file: file, start: profile.walkOnStart)
        }
    }

    var body: some View {
        Group {
            if !introDone, config.resumeID == nil, settings.soundEnabled, settings.walkOnEnabled, !walkOns.isEmpty {
                WalkOnView(entries: walkOns) { introDone = true }
            } else {
                game.onAppear {
                    introDone = true
                    if config.resumeID == nil { SpeechCaller.shared.callGameOn() }
                }
            }
        }
        // A phone on the oche must not lock between visits.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder
    private var game: some View {
        switch mode {
        case .standard:
            X01GameView(config: config, engine: X01Engine(
                players: config.players,
                startingScore: config.startingScore,
                // Alone there is nobody to win legs against.
                legsToWin: config.players.count > 1 ? config.legsToWin : 1,
                setsToWin: config.players.count > 1 ? config.setsToWin : 1
            ).resume(config.resumeID))
        case .aroundTheClock:
            AroundClockGameView(config: config, engine: AroundClockEngine(
                players: config.players,
                finishOnBull: config.finishOnBull,
                multipliersCount: config.multipliersCount,
                reverse: config.reverse
            ).resume(config.resumeID))
        case .cricket:
            CricketGameView(config: config, engine: CricketEngine(players: config.players, cutThroat: config.cutThroat).resume(config.resumeID))
        case .countUp:
            CountUpGameView(config: config, engine: CountUpEngine(players: config.players, totalRounds: config.totalRounds).resume(config.resumeID))
        case .killer:
            KillerGameView(config: config, engine: KillerEngine(players: config.players, startingLives: config.startingLives).resume(config.resumeID))
        case .halveIt:
            HalveItGameView(config: config, engine: HalveItEngine(players: config.players).resume(config.resumeID))
        case .practice170:
            Practice170GameView(config: config, engine: Practice170Engine(players: config.players))
        }
    }
}
