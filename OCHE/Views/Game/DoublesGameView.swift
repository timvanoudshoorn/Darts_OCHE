import SwiftUI

/// Doubles practice: pick a double, say for every dart whether it went in.
struct DoublesGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: DoublesEngine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var popup: PopupEvent? = nil
    @State private var showSettings = false
    @State private var showGameOver = false
    @State private var choosingTarget = false

    private let accent = Theme.accent

    var body: some View {
        Group {
            if showGameOver {
                GameOverView(
                    mode: .doubles,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in rate(i) },
                    statTiles: { i in
                        [("HITS", "\(engine.hits[i])"), ("DARTS", "\(engine.attempts[i])"), ("HIT RATE", rate(i))]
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
        .keepsMatch(engine.current, isOver: engine.isSessionOver, mode: .doubles, config: config)
    }

    private func rate(_ i: Int) -> String {
        guard engine.attempts[i] > 0 else { return "—" }
        return String(format: "%.0f%%", Double(engine.hits[i]) / Double(engine.attempts[i]) * 100)
    }

    private var tvScore: TVScore {
        TVScore(
            title: "Doubles Practice · \(DoublesEngine.label(engine.target))",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: "\(engine.hits[i])", note: "of \(engine.attempts[i])")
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
                    title: "Doubles Practice",
                    subtitle: subtitle,
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() }
                )

                Button { choosingTarget = true } label: {
                    VStack(spacing: 0) {
                        Text(DoublesEngine.label(engine.target))
                            .font(OcheFont.scoreDisplay(84))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text(liveRate)
                            .font(OcheFont.bodyBold(15))
                            .foregroundStyle(Theme.textSecondary)
                            .contentTransition(.numericText())
                        // The daily challenge is on a fixed double.
                        if config.dailyKey == nil {
                            Label("CHANGE DOUBLE", systemImage: "arrow.left.arrow.right")
                                .font(OcheFont.label(11))
                                .foregroundStyle(Theme.textTertiary)
                                .padding(.top, 2)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 110)
                    .cardStyle(cornerRadius: Corner.xl)
                }
                .buttonStyle(SquashButtonStyle())
                .disabled(config.dailyKey != nil)
                .accessibilityLabel("Target \(DoublesEngine.label(engine.target)). Change")

                PlayerGrid(count: engine.players.count) { i in
                    TotalScoreCard(
                        playerName: engine.players[i].name,
                        total: engine.hits[i],
                        isActive: i == engine.currentPlayerIndex,
                        accent: accent,
                        subtitle: "\(engine.attempts[i]) darts · \(rate(i))",
                        compact: engine.players.count >= PlayerGridLayout.compactThreshold
                    )
                }

                GameBoard(hits: engine.currentTurnDarts, targetSegment: engine.target)

                DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                HStack(spacing: 8) {
                    HitMissButton(title: "HIT", systemImage: "checkmark", tint: Theme.double, height: 84) { handle(true) }
                    HitMissButton(title: "MISS", tint: Theme.textSecondary, filled: false, height: 84) { handle(false) }
                }

                if config.dailyKey == nil {
                    Button(action: finish) {
                        Text("FINISH")
                            .font(OcheFont.heading(20))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                            .foregroundStyle(Theme.onAccent)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .disabled(engine.dartLog.isEmpty)
                    .opacity(engine.dartLog.isEmpty ? 0.4 : 1)
                }
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(isPresented: $choosingTarget) {
            targetPicker
                .presentationDetents([.medium])
        }
    }

    /// How the current player is doing on this double, right on the card.
    private var liveRate: String {
        let p = engine.currentPlayerIndex
        let tries = engine.dartLog.filter { $0.playerIndex == p && $0.target == engine.target }
        guard !tries.isEmpty else { return "No darts yet" }
        let hits = tries.filter(\.isCheckoutHit).count
        return "\(hits) of \(tries.count) · \(Int((Double(hits) / Double(tries.count) * 100).rounded()))%"
    }

    private var subtitle: String {
        if let limit = engine.turnLimit {
            let turn = min(engine.turnsCompleted[engine.currentPlayerIndex] + 1, limit)
            return "\(engine.currentPlayer.name) · turn \(turn) of \(limit)"
        }
        return "\(engine.currentPlayer.name)'s turn"
    }

    private var targetPicker: some View {
        ZStack {
            AmbientBackground()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(Array(1...20) + [25], id: \.self) { n in
                    Button {
                        engine.setTarget(n)
                        choosingTarget = false
                    } label: {
                        Text(DoublesEngine.label(n))
                            .font(OcheFont.button(20))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: Corner.md).fill(n == engine.target ? Theme.accent : Theme.surfaceElevated))
                            .foregroundStyle(n == engine.target ? Theme.onAccent : Theme.textPrimary)
                    }
                    .buttonStyle(SquashButtonStyle())
                }
            }
            .padding(16)
        }
    }

    private func handle(_ hit: Bool) {
        engine.throwDart(hit: hit)
        if hit {
            popup = PopupEvent(title: "Hit!", icon: "checkmark.circle.fill", kind: .success, color: Theme.double)
            HapticManager.shared.bigHit()
            SoundManager.shared.play(.doubleHit)
        } else {
            HapticManager.shared.dartThrown()
            SoundManager.shared.play(.dartHit)
        }
        if engine.isSessionOver { showEndSoon() }
    }

    private func finish() {
        engine.endSession()
        showGameOver = true
    }

    private func showEndSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if engine.isSessionOver { showGameOver = true }
        }
    }
}
