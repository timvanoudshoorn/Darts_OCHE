import SwiftUI

/// Count-Up: everyone throws the same number of rounds, highest total wins.
struct CountUpGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: CountUpEngine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var multiplier: Multiplier = .single
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false
    @State private var oneEighties = 0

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
                    mode: .countUp,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in "\(engine.scores[i]) pts" },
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
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .countUp, config: config)
    }

    private var tvScore: TVScore {
        TVScore(
            title: "Count-Up · Round \(min(engine.currentRound + 1, engine.totalRounds)) of \(engine.totalRounds)",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: "\(engine.scores[i])", note: "")
            },
            active: engine.currentPlayerIndex,
            darts: engine.currentTurnDarts,
            winner: engine.winnerIndex
        )
    }

    private var gameBody: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                GameTopBar(
                    title: "Count-Up",
                    subtitle: "\(engine.currentPlayer.name)'s turn",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() },
                    inputMode: inputBinding,
                    inputPlayer: engine.currentPlayer.name,
                    inputLocked: !engine.currentTurnDarts.isEmpty
                )

                VStack(spacing: 4) {
                    Text("ROUND \(min(engine.currentRound + 1, engine.totalRounds)) OF \(engine.totalRounds)")
                        .font(OcheFont.label(13))
                        .foregroundStyle(Theme.textSecondary)

                    if engine.players.count == 1 {
                        Text("\(engine.scores[0])")
                            .font(OcheFont.scoreDisplay(84))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .contentTransition(.numericText())
                            .animation(.default, value: engine.scores[0])
                    }
                }
                .frame(maxWidth: .infinity)

                if engine.players.count > 1 {
                    TotalScoreboard(
                        names: engine.players.map(\.name),
                        totals: engine.scores,
                        current: engine.currentPlayerIndex
                    )
                }

                if currentInput == .visitTotal {
                    ManualVisitPad(accent: accent, isValid: { VisitDecomposer.isPossible(total: $0) }, boardHits: engine.currentTurnDarts, onSubmit: submitVisit)
                } else {
                    GameBoard(hits: engine.currentTurnDarts)

                    DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                    NumberPad(multiplier: $multiplier, accent: accent, stateFor: { _ in .normal }, onThrow: handleThrow)
                }
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .oneEighty(oneEighties)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    private func submitVisit(_ total: Int) {
        let previousPlayerIndex = engine.currentPlayerIndex
        let gameEnded = engine.throwVisit(total: total)
        SpeechCaller.shared.callVisit(total)
        if total == 180 { oneEighties += 1 }
        if gameEnded {
            popup = engine.winnerIndex.map { PopupEvent.gameOver(winner: engine.players[$0].name) } ?? PopupEvent.draw()
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }
            return
        }
        if engine.currentPlayerIndex != previousPlayerIndex {
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
        }
    }

    private func handleThrow(_ dart: Dart) {
        let previousPlayerIndex = engine.currentPlayerIndex
        let lastDart = engine.currentTurnDarts.count == 2
        let visit = engine.currentTurnDarts.totalPoints + dart.points
        let gameEnded = engine.throwDart(dart)
        if lastDart {
            SpeechCaller.shared.callVisit(visit)
            if visit == 180 { oneEighties += 1 }
        }

        if gameEnded {
            popup = engine.winnerIndex.map { PopupEvent.gameOver(winner: engine.players[$0].name) } ?? PopupEvent.draw()
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }
            return
        }

        if dart.multiplier != .single || dart.isBull {
            popup = .dartHit(dart, accent: accent)
            if dart.multiplier == .triple { flashColor = Theme.triple.opacity(0.6) }
            HapticManager.shared.bigHit()
            SoundManager.shared.play(dart.multiplier == .triple ? .tripleHit : (dart.isBull ? .bullHit : .doubleHit))
        } else {
            HapticManager.shared.dartThrown()
            SoundManager.shared.play(.dartHit)
        }

        if engine.currentPlayerIndex != previousPlayerIndex {
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
        }
    }
}

/// Running totals for Count-Up and Halve-It: a table for two or three
/// players, a grid of small cards for more (or on a short screen).
struct TotalScoreboard: View {
    let names: [String]
    let totals: [Int]
    let current: Int
    /// Optional line under each name, e.g. "4 darts".
    var notes: [String] = []

    private func note(_ i: Int) -> String? {
        notes.indices.contains(i) ? notes[i] : nil
    }

    var body: some View {
        if names.count <= 3, PlayerGridLayout.hasTallScreen {
            PlayerTable(rows: names.indices.map { i in
                PlayerTable.Row(name: names[i], note: note(i) ?? "", value: totals[i], isActive: i == current)
            })
        } else {
            PlayerGrid(count: names.count) { i in
                TotalScoreCard(
                    playerName: names[i],
                    total: totals[i],
                    isActive: i == current,
                    accent: Theme.accent,
                    subtitle: note(i),
                    compact: names.count >= PlayerGridLayout.compactThreshold
                )
            }
        }
    }
}

/// Simple cumulative-total score card.
struct TotalScoreCard: View {
    var playerName: String
    var total: Int
    var isActive: Bool
    var accent: Color
    var subtitle: String? = nil
    var compact: Bool = false

    var body: some View {
        VStack(spacing: 2) {
            PlayerAvatar(name: playerName, isActive: isActive, size: compact ? 22 : 28)
                .padding(.bottom, 2)

            Text(playerName)
                .font(OcheFont.bodyBold(compact ? 13 : 15))
                .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text("\(total)")
                .font(OcheFont.scoreDisplay(compact ? 30 : 40))
                .foregroundStyle(isActive ? accent : Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            if let subtitle {
                Text(subtitle)
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.xs)
        .frame(maxWidth: .infinity)
        .cardStyle(cornerRadius: Corner.lg, isHighlighted: isActive, highlightColor: accent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(playerName), \(total)\(subtitle.map { " \($0.lowercased())" } ?? "")\(isActive ? ", throwing" : "")")
    }
}
