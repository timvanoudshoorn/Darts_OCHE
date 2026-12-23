import SwiftUI

/// Halve-It: score against each round's target or your total is halved.
struct HalveItGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: HalveItEngine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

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
                    mode: .halveIt,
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
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .halveIt, config: config)
    }

    private var tvScore: TVScore {
        TVScore(
            title: "Halve-It · Target \(engine.currentTarget.label)",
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
                    title: "Halve-It",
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
                    Text("ROUND \(min(engine.currentRound + 1, engine.targets.count)) OF \(engine.targets.count) · TARGET")
                        .font(OcheFont.label(13))
                        .foregroundStyle(Theme.textSecondary)

                    Text(engine.currentTarget.label.uppercased())
                        .font(OcheFont.scoreDisplay(44))
                        .foregroundStyle(accent)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)

                    if hitThisTurn {
                        Label("HIT! KEEP SCORING", systemImage: "checkmark.circle.fill")
                            .font(OcheFont.label(13))
                            .foregroundStyle(Theme.green)
                    } else {
                        Label("MISS ALL 3 = SCORE HALVES", systemImage: "exclamationmark.triangle.fill")
                            .font(OcheFont.label(13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.md)
                .cardStyle(cornerRadius: Corner.xl)

                if engine.players.count > 1 {
                    TotalScoreboard(
                        names: engine.players.map(\.name),
                        totals: engine.scores,
                        current: engine.currentPlayerIndex
                    )
                }

                if currentInput == .visitTotal {
                    ManualVisitPad(
                        accent: accent,
                        title: "Round score",
                        isValid: { engine.canScore($0) },
                        quickTotals: [0, 20, 40, 60, 80, 100, 120, 180],
                        boardHits: engine.currentTurnDarts,
                        boardTarget: boardTarget,
                        onSubmit: submitVisit
                    )
                } else {
                    GameBoard(hits: engine.currentTurnDarts, targetSegment: boardTarget)

                    DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                    targetPad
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

    /// The number to ring on the board; "any double/triple" has none.
    private var boardTarget: Int? {
        if case .number(let n) = engine.currentTarget { return n }
        return nil
    }

    /// Whether any dart thrown so far this turn matches the current target.
    private var hitThisTurn: Bool {
        engine.currentTurnDarts.contains { cellState($0) == .target }
    }

    /// Only what's relevant to *this round's* target — never the full grid
    /// with an open multiplier choice, since only one multiplier (or one
    /// exact number) ever actually scores per round.
    @ViewBuilder
    private var targetPad: some View {
        switch engine.currentTarget {
        case .number(25):
            // Bull only ever supports Single/Double on a real board — no
            // triple-bull button (Dart.init silently downgrades any attempt
            // to double, so a "T-Bull" button would be a lie).
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    bullButton(.single, label: "BULL")
                    bullButton(.double, label: "D-BULL")
                }
                missButton
            }

        case .number(let n):
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(Multiplier.allCases) { mult in
                        numberButton(n, mult)
                    }
                }
                missButton
            }

        case .anyDouble:
            // Any double anywhere on the board scores — including double
            // bull, which genuinely is a double. Locking the multiplier
            // means no selector is shown; every button is already a double.
            VStack(spacing: 8) {
                lockedGrid(.double, includeBull: true)
                missButton
            }

        case .anyTriple:
            // Triple bull can't exist (Dart.init downgrades it to double),
            // so bull is omitted entirely rather than shown mislabeled.
            VStack(spacing: 8) {
                lockedGrid(.triple, includeBull: false)
                missButton
            }
        }
    }

    private func numberButton(_ n: Int, _ mult: Multiplier) -> some View {
        let dart = Dart(value: n, multiplier: mult)
        let label = mult == .single ? "\(n)" : (mult == .double ? "D\(n)" : "T\(n)")
        return NumberPadButton(dart: dart, state: cellState(dart), accent: accent, customLabel: label) {
            handleThrow(dart)
        }
        .frame(maxWidth: .infinity)
    }

    private func bullButton(_ mult: Multiplier, label: String) -> some View {
        let dart = Dart(value: 25, multiplier: mult)
        return NumberPadButton(dart: dart, state: cellState(dart), accent: accent, customLabel: label) {
            handleThrow(dart)
        }
        .frame(maxWidth: .infinity)
    }

    private var missButton: some View {
        NumberPadButton(dart: Dart.miss, state: .normal, accent: accent, customLabel: "MISS") {
            handleThrow(Dart.miss)
        }
    }

    private let lockedColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)

    private func lockedGrid(_ mult: Multiplier, includeBull: Bool) -> some View {
        LazyVGrid(columns: lockedColumns, spacing: 8) {
            ForEach(Array((1...20).reversed()), id: \.self) { n in
                let dart = Dart(value: n, multiplier: mult)
                NumberPadButton(dart: dart, state: cellState(dart), accent: accent) {
                    handleThrow(dart)
                }
            }
            if includeBull {
                let dart = Dart(value: 25, multiplier: mult)
                NumberPadButton(dart: dart, state: cellState(dart), accent: accent, customLabel: "D-BULL") {
                    handleThrow(dart)
                }
            }
        }
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        guard dart.points > 0 else { return .normal }
        switch engine.currentTarget {
        case .number(let n):
            return dart.value == n ? .target : .normal
        case .anyDouble:
            return dart.isDouble ? .target : .normal
        case .anyTriple:
            return dart.multiplier == .triple ? .target : .normal
        }
    }

    private func handleThrow(_ dart: Dart) {
        let scores = cellState(dart) == .target
        let target = engine.currentTarget.label
        let lastDart = engine.currentTurnDarts.count == 2
        // What the turn earns: only the darts on this round's target.
        let earned = (engine.currentTurnDarts + [dart])
            .filter { cellState($0) == .target }
            .totalPoints
        let outcome = engine.throwDart(dart)
        if lastDart { call(earned) }
        apply(outcome, dart: dart, scores: scores, target: target)
    }

    /// Visit-total entry: how much did the three darts score on this round's
    /// target? Zero means nothing hit, so the total halves.
    private func submitVisit(_ total: Int) {
        let target = engine.currentTarget.label
        let outcome = engine.throwVisit(total: total)
        call(total)
        apply(outcome, dart: nil, scores: false, target: target)
    }

    private func call(_ points: Int) {
        SpeechCaller.shared.callVisit(points)
        if points == 180 { oneEighties += 1 }
    }

    /// `target` is the label of the round the darts were thrown at, read
    /// before the throw: afterwards the round may already have moved on.
    private func apply(_ outcome: HalveItOutcome, dart: Dart?, scores: Bool, target: String) {
        switch outcome {
        case .gameOver:
            popup = engine.winnerIndex.map { PopupEvent.gameOver(winner: engine.players[$0].name) } ?? PopupEvent.draw()
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }

        case .roundScored(let points):
            popup = PopupEvent(title: "+\(points)", subtitle: "Scored on \(target)", icon: "checkmark.circle.fill", kind: .success, color: accent)
            HapticManager.shared.bigHit()
            SoundManager.shared.play(.doubleHit)

        case .halved(let newScore):
            popup = .halved(newScore: newScore)
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)

        case .normal:
            if scores, let dart {
                popup = .dartHit(dart, accent: accent)
                HapticManager.shared.bigHit()
                SoundManager.shared.play(dart.multiplier == .triple ? .tripleHit : .doubleHit)
            } else {
                HapticManager.shared.dartThrown()
                SoundManager.shared.play(.dartHit)
            }
        }
    }
}
