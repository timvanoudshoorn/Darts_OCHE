import SwiftUI

/// Standard Darts (301/501), double-out.
struct X01GameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: X01Engine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var multiplier: Multiplier = .single
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false
    @State private var flashDart: Dart? = nil
    @State private var showConfetti = false
    /// Typed-in visit waiting for a follow-up answer (visit-total mode).
    @State private var finishTotal: Int? = nil
    @State private var doublesTotal: Int? = nil

    private let accent = GameMode.standard.accentColor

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
                    mode: .standard,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in "\(engine.remaining(for: i)) left" },
                    onPlayAgain: nil,
                    onHome: nil,
                    config: config
                )
            } else {
                gameBody
            }
        }
    }

    private var gameBody: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 16) {
                GameTopBar(
                    title: "\(engine.current.startingScore)",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() },
                    inputMode: inputBinding,
                    inputPlayer: engine.currentPlayer.name,
                    inputLocked: !engine.currentTurnDarts.isEmpty
                )

                // All players visible at once, never sideways scrolling.
                // Up to 4 players share one row (compact cards from 3 players);
                // 5+ wrap onto a second row so the board and pad keep their room.
                let columnCount = scoreColumns(for: engine.players.count)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columnCount), spacing: 8) {
                    ForEach(engine.players.indices, id: \.self) { i in
                        ScoreCard(
                            playerName: engine.players[i].name,
                            remaining: engine.remaining(for: i),
                            isActive: i == engine.currentPlayerIndex,
                            accent: accent,
                            subtitle: averageText(for: i),
                            compact: engine.players.count >= 3
                        )
                    }
                }

                HStack(spacing: 12) {
                    if !engine.checkoutSuggestions.isEmpty {
                        CheckoutSuggestionList(suggestions: engine.checkoutSuggestions, color: Theme.scoreCheckout)
                    }

                    Spacer(minLength: 0)

                    if turnTotal > 0 {
                        Text("+\(turnTotal) THIS TURN")
                            .font(OcheFont.label(12))
                            .foregroundStyle(Theme.amber)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if currentInput == .visitTotal {
                    Spacer(minLength: 0)
                    ManualVisitPad(
                        accent: accent,
                        isValid: { engine.visitKind(total: $0) != .invalid },
                        onSubmit: submitVisit
                    )
                } else {
                    Dartboard(hits: engine.currentTurnDarts, flashDart: flashDart)
                        .frame(maxHeight: 220)
                        .padding(.vertical, 4)

                    DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                    Spacer(minLength: 0)

                    NumberPad(multiplier: $multiplier, accent: accent, stateFor: cellState, onThrow: handleThrow)
                }
            }
            .padding(16)
            .padding(.bottom, 8)

            if showConfetti {
                ConfettiBurst()
            }
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .overlay {
            if let total = finishTotal {
                VisitQuestionCard(
                    title: "Finished!",
                    subtitle: "How many darts did you use to check out \(total)?",
                    options: (1...3).filter { VisitDecomposer.darts(total: total, count: $0, lastMustBeDouble: true) != nil }
                        .map { .init(value: $0, caption: $0 == 1 ? "dart" : "darts") },
                    accent: accent,
                    onPick: { n in finishTotal = nil; playVisit(total, dartsUsed: n) },
                    onCancel: { finishTotal = nil }
                )
            } else if let total = doublesTotal {
                VisitQuestionCard(
                    title: "At a double?",
                    subtitle: "How many of those darts were thrown at a double?",
                    options: (0...3).map { .init(value: $0, caption: $0 == 0 ? "none" : ($0 == 1 ? "dart" : "darts")) },
                    accent: accent,
                    onPick: { n in doublesTotal = nil; playVisit(total, doubleDarts: n) },
                    onCancel: { doublesTotal = nil }
                )
            }
        }
        .animation(Motion.settle, value: finishTotal)
        .animation(Motion.settle, value: doublesTotal)
    }

    private func scoreColumns(for count: Int) -> Int {
        switch count {
        case ...4: return max(count, 1)
        default: return 3
        }
    }

    /// Running 3-dart average for a player, shown under their score once they
    /// have thrown (points scored so far over darts thrown).
    private func averageText(for index: Int) -> String? {
        let darts = engine.dartLog.filter { $0.playerIndex == index }.count
        guard darts > 0 else { return nil }
        let scored = engine.current.startingScore - engine.remaining(for: index)
        return String(format: "avg %.1f", Double(scored) / Double(darts) * 3)
    }

    // MARK: Visit-total entry

    private func submitVisit(_ total: Int) {
        switch engine.visitKind(total: total) {
        case .invalid: return
        case .finish: finishTotal = total
        case .normal(let askDoubles):
            if askDoubles { doublesTotal = total } else { playVisit(total) }
        case .bust: playVisit(total)
        }
    }

    private func playVisit(_ total: Int, dartsUsed: Int = 3, doubleDarts: Int? = nil) {
        let playerName = engine.currentPlayer.name
        let outcome = engine.throwVisit(total: total, dartsUsed: dartsUsed, doubleDarts: doubleDarts)
        switch outcome {
        case .bust:
            popup = .bust()
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
            SpeechCaller.shared.callBust()
        case .checkout:
            popup = .gameOver(winner: playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            SpeechCaller.shared.callGameShot(playerName)
            withAnimation { showConfetti = true }
        case .turnComplete, .normal:
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
            SpeechCaller.shared.callVisit(total)
        }
    }

    private var turnTotal: Int {
        engine.currentTurnDarts.map(\.points).reduce(0, +)
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        if engine.wouldCheckout(dart) { return .checkout }
        if engine.wouldBust(dart) { return .bust }
        let resulting = engine.remaining(for: engine.currentPlayerIndex) - dart.points
        if resulting > 0, resulting <= 40, CheckoutTable.isCheckoutPossible(resulting) {
            return .near
        }
        return .normal
    }

    private func handleThrow(_ dart: Dart) {
        let playerName = engine.currentPlayer.name
        let visitTotal = turnTotal + dart.points
        let outcome = engine.throwDart(dart)
        flashDart = dart

        switch outcome {
        case .bust:
            popup = .bust()
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)
            SpeechCaller.shared.callBust()

        case .checkout:
            popup = .gameOver(winner: playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            SpeechCaller.shared.callGameShot(playerName)
            withAnimation { showConfetti = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                showGameOver = true
            }

        case .turnComplete:
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
            SpeechCaller.shared.callVisit(visitTotal)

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
}
