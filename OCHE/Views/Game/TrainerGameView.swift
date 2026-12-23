import SwiftUI
import SwiftData

/// Checkout trainer: take out the finish shown, in three darts.
struct TrainerGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: TrainerEngine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var multiplier: Multiplier = .single
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false
    /// The route is hidden until asked, so the player thinks first.
    @State private var showRoute = false
    @Query private var profiles: [PlayerProfile]

    private let accent = Theme.accent

    var body: some View {
        Group {
            if showGameOver {
                GameOverView(
                    mode: .checkoutTrainer,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in "\(engine.successes[i]) of \(engine.finishes.count)" },
                    statTiles: { i in
                        [
                            ("TAKEN OUT", "\(engine.successes[i])"),
                            ("OF", "\(engine.finishes.count)"),
                            ("HIGHEST", highest(i))
                        ]
                    },
                    onUndo: {
                        engine.undo()
                        showGameOver = false
                    },
                    config: config
                )
            } else {
                gameBody
            }
        }
        .tvScoreboard(tvScore)
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .checkoutTrainer, config: config)
    }

    private func highest(_ i: Int) -> String {
        let done = engine.dartLog.filter { $0.playerIndex == i && $0.isCheckoutHit }.compactMap(\.target)
        return done.max().map(String.init) ?? "—"
    }

    private var tvScore: TVScore {
        TVScore(
            title: "Checkout Trainer · \(engine.remaining)",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: "\(engine.successes[i])", note: "taken out")
            },
            active: engine.currentPlayerIndex,
            darts: engine.currentTurnDarts,
            winner: engine.winnerIndex
        )
    }

    private var routes: [CheckoutTable.Suggestion] {
        advice(engine.remaining, dartsLeft: 3 - engine.currentTurnDarts.count)
    }

    /// One dot per finish: green taken out, red missed, outlined where you are.
    private var progressDots: some View {
        let p = engine.currentPlayerIndex
        return HStack(spacing: 8) {
            ForEach(engine.finishes.indices, id: \.self) { round in
                let hit = engine.dartLog.contains { $0.playerIndex == p && $0.turnIndex == round && $0.isCheckoutHit }
                let played = round < engine.currentRound
                Circle()
                    .fill(played ? (hit ? Theme.green : Theme.bust) : Color.clear)
                    .overlay(Circle().strokeBorder(round == engine.currentRound ? accent : Theme.stroke, lineWidth: round == engine.currentRound ? 2.5 : 1.5))
                    .frame(width: 14, height: 14)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Finish \(engine.currentRound + 1) of \(engine.finishes.count)")
    }

    private func advice(_ remaining: Int, dartsLeft: Int) -> [CheckoutTable.Suggestion] {
        let profile = profiles.profile(named: engine.currentPlayer.name)
        return CheckoutTable.routes(
            for: remaining,
            dartsLeft: dartsLeft,
            favourites: profile?.favourites ?? [],
            strong: profile?.throwsStrongRoutes ?? false
        )
    }

    private var gameBody: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                GameTopBar(
                    title: "Checkout Trainer",
                    subtitle: "Finish \(engine.currentRound + 1) of \(engine.finishes.count) · \(engine.currentPlayer.name)",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() }
                )

                progressDots

                Text("\(engine.remaining)")
                    .font(OcheFont.scoreDisplay(84))
                    .foregroundStyle(Theme.scoreCardColor(forRemaining: engine.remaining))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                    .animation(.default, value: engine.remaining)
                    .accessibilityLabel("\(engine.remaining) to take out")

                if showRoute, !routes.isEmpty {
                    CheckoutSuggestionList(suggestions: routes, color: Theme.scoreCheckout)
                } else {
                    Button { showRoute = true } label: {
                        Label(routes.isEmpty ? "NO FINISH WITH THESE DARTS" : "SHOW ROUTE", systemImage: "lightbulb.fill")
                            .font(OcheFont.label(13))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Capsule().fill(Theme.surface))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .disabled(routes.isEmpty)
                }

                PlayerGrid(count: engine.players.count) { i in
                    TotalScoreCard(
                        playerName: engine.players[i].name,
                        total: engine.successes[i],
                        isActive: i == engine.currentPlayerIndex,
                        accent: accent,
                        subtitle: "Taken out",
                        compact: engine.players.count >= PlayerGridLayout.compactThreshold
                    )
                }

                GameBoard(hits: engine.currentTurnDarts)

                DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                NumberPad(multiplier: $multiplier, accent: accent, stateFor: cellState, onThrow: handle)
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .callsRequirement("\(engine.currentRound).\(engine.currentPlayerIndex)", remaining: { engine.remaining })
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        let left = engine.remaining - dart.points
        if left == 0, dart.isDouble { return .checkout }
        if left < 2 { return .bust }
        return .normal
    }

    private func handle(_ dart: Dart) {
        // Read before the throw: a miss moves on to the next finish.
        let finish = engine.finishes[engine.currentRound]
        // For this player's level, so also read before the turn passes.
        let answer = advice(finish, dartsLeft: 3).first
        let outcome = engine.throwDart(dart)
        switch outcome {
        case .normal:
            HapticManager.shared.dartThrown()
            SoundManager.shared.play(.dartHit)
            return
        case .success:
            popup = .checkout()
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
        case .fail:
            popup = PopupEvent(title: "Missed", subtitle: answer.map { $0.labels.joined(separator: "  ") }, icon: "xmark.circle.fill", kind: .bust, color: Theme.bust)
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
        }
        showRoute = false
        if engine.isGameOver {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }
        }
    }
}
