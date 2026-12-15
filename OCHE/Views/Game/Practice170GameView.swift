import SwiftUI
import SwiftData

/// 170 Practice (WDA drill): a shared running score starting at 170, players
/// take turns trying to check it out. Tracks rounds finished per player.
struct Practice170GameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: Practice170Engine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var multiplier: Multiplier = .single
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false
    @State private var finishTotal: Int? = nil
    @Query private var matches: [MatchRecord]
    @Query private var profiles: [PlayerProfile]

    private let accent = Theme.accent

    /// Per-player override of the setup choice, changed from the switch above the pad.
    @State private var inputOverrides: [Int: InputMode] = [:]

    /// How the player whose turn it is enters scores right now.
    private var currentInput: InputMode {
        inputOverrides[engine.currentPlayerIndex] ?? config.inputMode(forPlayer: engine.currentPlayerIndex)
    }

    /// Binding for the foldout menu: changes only this match, for the player on turn.
    private var inputBinding: Binding<InputMode> {
        Binding(
            get: { currentInput },
            set: { inputOverrides[engine.currentPlayerIndex] = $0 }
        )
    }

    var body: some View {
        Group {
            if showGameOver {
                GameOverView(
                    mode: .practice170,
                    players: engine.players,
                    winnerIndex: nil,
                    dartLog: engine.dartLog,
                    extraInfo: { i in "\(engine.dartLog.filter { $0.playerIndex == i }.count) darts" },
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
    }

    private var checkoutRoutes: [CheckoutTable.Suggestion] {
        let profile = profiles.profile(named: engine.currentPlayer.name)
        return CheckoutTable.routes(
            for: engine.sharedScore,
            dartsLeft: 3 - engine.currentTurnDarts.count,
            favourites: profile?.favourites ?? [],
            strong: profile?.throwsStrongRoutes ?? false
        )
    }

    /// Darts the team has used, and the fewest it ever took.
    private var teamLine: String {
        let best = matches.filter { $0.mode == .practice170 }.compactMap { FinishStats.drillDarts($0.dartLog) }.min()
        let now = "\(engine.currentPlayer.name) · \(engine.dartLog.count) darts"
        return best.map { "\(now) · best \($0)" } ?? now
    }

    private var tvScore: TVScore {
        TVScore(
            title: "170 Practice · \(engine.sharedScore) left",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: "\(engine.dartLog.filter { $0.playerIndex == i }.count)", note: "darts")
            },
            active: engine.currentPlayerIndex,
            darts: engine.currentTurnDarts,
            winner: nil
        )
    }

    private var gameBody: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                GameTopBar(
                    title: "170 Practice",
                    subtitle: teamLine,
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { endSession() },
                    resumable: false,
                    inputMode: inputBinding,
                    inputPlayer: engine.currentPlayer.name,
                    inputLocked: !engine.currentTurnDarts.isEmpty
                )

                VStack(spacing: 4) {
                    Text("SCORE REMAINING")
                        .font(OcheFont.label(13))
                        .foregroundStyle(Theme.textSecondary)

                    Text("\(engine.sharedScore)")
                        .font(OcheFont.scoreDisplay(84))
                        .foregroundStyle(Theme.scoreCardColor(forRemaining: engine.sharedScore))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                        .animation(.default, value: engine.sharedScore)
                }
                .frame(maxWidth: .infinity)

                let routes = checkoutRoutes
                if !routes.isEmpty {
                    CheckoutSuggestionList(suggestions: routes, color: Theme.scoreCheckout)
                } else if let setup = CheckoutTable.setup(for: engine.sharedScore, dartsLeft: 3 - engine.currentTurnDarts.count) {
                    CheckoutSetupHint(setup: setup)
                }

                PlayerGrid(count: engine.players.count) { i in
                    TotalScoreCard(
                        playerName: engine.players[i].name,
                        total: engine.dartLog.filter { $0.playerIndex == i }.count,
                        isActive: i == engine.currentPlayerIndex,
                        accent: accent,
                        subtitle: "Darts",
                        compact: engine.players.count >= PlayerGridLayout.compactThreshold
                    )
                }

                if currentInput == .visitTotal {
                    ManualVisitPad(accent: accent, isValid: { VisitDecomposer.isPossible(total: $0) }, boardHits: engine.currentTurnDarts, onSubmit: submitVisit)
                } else {
                    GameBoard(hits: engine.currentTurnDarts)

                    DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                    NumberPad(multiplier: $multiplier, accent: accent, stateFor: cellState, onThrow: handleThrow)
                }
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .overlay {
            if let total = finishTotal {
                VisitQuestionCard(
                    title: "Checked out!",
                    subtitle: "How many darts did you use to check out \(total)?",
                    options: (1...3).filter { VisitDecomposer.darts(total: total, count: $0, lastMustBeDouble: true) != nil }
                        .map { .init(value: $0, caption: $0 == 1 ? "dart" : "darts") },
                    accent: accent,
                    onPick: { n in finishTotal = nil; playVisit(total, dartsUsed: n) },
                    onCancel: { finishTotal = nil }
                )
            }
        }
        .animation(Motion.settle, value: finishTotal)
        .callsRequirement("\(engine.currentPlayerIndex).\(engine.current.turnsCompleted[engine.currentPlayerIndex])", remaining: { engine.sharedScore })
    }

    // MARK: Visit-total entry

    private func submitVisit(_ total: Int) {
        // Only a total that can really end on a double is a finish; anything
        // else equal to the score (169, say) is played out as a bust.
        if total == engine.sharedScore,
           VisitDecomposer.darts(total: total, count: 3, lastMustBeDouble: true) != nil {
            // Only ask when more than one number of darts is possible.
            let options = (1...3).filter { VisitDecomposer.darts(total: total, count: $0, lastMustBeDouble: true) != nil }
            if options.count == 1 { playVisit(total, dartsUsed: options[0]) } else { finishTotal = total }
        } else {
            playVisit(total)
        }
    }

    private func playVisit(_ total: Int, dartsUsed: Int = 3) {
        switch engine.throwVisit(total: total, dartsUsed: dartsUsed) {
        case .bust:
            popup = .bust()
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
            SpeechCaller.shared.callBust()
        case .checkout:
            finished()
        case .turnComplete, .normal:
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
            SpeechCaller.shared.callVisit(total)
        }
    }

    /// The finish ends the game; the end screen follows after a moment.
    private func finished() {
        popup = .checkout()
        flashColor = Theme.scoreCheckout
        HapticManager.shared.checkout()
        SoundManager.shared.play(.checkout)
        SpeechCaller.shared.callGameShot()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if engine.isSessionOver { showGameOver = true }
        }
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        let resulting = engine.sharedScore - dart.points
        if resulting == 0, dart.isDouble { return .checkout }
        if resulting < 0 || resulting == 1 || (resulting == 0 && !dart.isDouble) { return .bust }
        if resulting > 0, resulting <= 40, CheckoutTable.isCheckoutPossible(resulting) { return .near }
        return .normal
    }

    private func handleThrow(_ dart: Dart) {
        let visit = engine.currentTurnDarts.totalPoints + dart.points
        let outcome = engine.throwDart(dart)

        switch outcome {
        case .bust:
            popup = .bust()
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
            SpeechCaller.shared.callBust()

        case .checkout:
            finished()

        case .turnComplete:
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
            SpeechCaller.shared.callVisit(visit)

        case .normal:
            if dart.multiplier != .single || dart.isBull {
                popup = .dartHit(dart, accent: accent)
                if dart.multiplier == .triple { flashColor = Theme.triple.opacity(0.6) }
                HapticManager.shared.bigHit()
                SoundManager.shared.play(dart.multiplier == .triple ? .tripleHit : (dart.isBull ? .bullHit : .doubleHit))
            } else {
                HapticManager.shared.dartThrown()
                SoundManager.shared.play(.dartHit)
            }
        }
    }

    private func endSession() {
        guard !engine.dartLog.isEmpty else { dismiss(); return }
        engine.endSession()
        showGameOver = true
    }
}
