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

    private let accent = GameMode.countUp.accentColor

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
                    title: "Count-Up",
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

                    Text("\(engine.scores[engine.currentPlayerIndex])")
                        .font(OcheFont.scoreDisplay(60))
                        .foregroundStyle(Theme.accentGradient)
                        .contentTransition(.numericText())
                        .animation(.default, value: engine.scores[engine.currentPlayerIndex])
                }
                .frame(maxWidth: .infinity)

                if currentInput == .perDart {
                    Dartboard(hits: engine.currentTurnDarts)
                        .frame(maxHeight: 190)
                }

                if engine.players.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(engine.players.indices, id: \.self) { i in
                                TotalScoreCard(
                                    playerName: engine.players[i].name,
                                    total: engine.scores[i],
                                    isActive: i == engine.currentPlayerIndex,
                                    accent: accent
                                )
                                .frame(width: 140)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                if currentInput == .visitTotal {
                    Spacer(minLength: 0)
                    ManualVisitPad(accent: accent, isValid: { VisitDecomposer.isPossible(total: $0) }, onSubmit: submitVisit)
                } else {
                    DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                    Spacer(minLength: 0)

                    NumberPad(multiplier: $multiplier, accent: accent, stateFor: { _ in .normal }, onThrow: handleThrow)
                }
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    private func submitVisit(_ total: Int) {
        let previousPlayerIndex = engine.currentPlayerIndex
        let gameEnded = engine.throwVisit(total: total)
        if gameEnded {
            let winnerName = engine.winnerIndex.map { engine.players[$0].name }
            popup = .gameOver(winner: winnerName ?? "")
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showGameOver = true }
            return
        }
        SpeechCaller.shared.callVisit(total)
        if engine.currentPlayerIndex != previousPlayerIndex {
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
        }
    }

    private func handleThrow(_ dart: Dart) {
        let previousPlayerIndex = engine.currentPlayerIndex
        let gameEnded = engine.throwDart(dart)

        if gameEnded {
            let winnerName = engine.winnerIndex.map { engine.players[$0].name }
            popup = .gameOver(winner: winnerName ?? "")
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                showGameOver = true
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

/// Simple cumulative-total score card, used by Count-Up.
struct TotalScoreCard: View {
    var playerName: String
    var total: Int
    var isActive: Bool
    var accent: Color
    var subtitle: String? = nil

    @State private var ringPulse = false

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Circle()
                    .fill(isActive ? accent : Theme.textTertiary)
                    .frame(width: 8, height: 8)
                Text(playerName.uppercased())
                    .font(OcheFont.label(14))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                Spacer()
            }

            Text("\(total)")
                .font(OcheFont.scoreDisplay(isActive ? 48 : 34))
                .foregroundStyle(Theme.textPrimary)

            if let subtitle {
                Text(subtitle)
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.surface))
        .overlay(
            Group {
                if isActive {
                    RoundedRectangle(cornerRadius: Corner.xl)
                        .strokeBorder(Theme.accentGradient, lineWidth: 2)
                        .opacity(ringPulse ? 1.0 : 0.55)
                } else {
                    RoundedRectangle(cornerRadius: Corner.xl)
                        .strokeBorder(Theme.stroke, lineWidth: 1)
                }
            }
        )
        .onAppear {
            if isActive {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    ringPulse = true
                }
            }
        }
        .onChange(of: isActive) { active in
            if active {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    ringPulse = true
                }
            } else {
                ringPulse = false
            }
        }
        .shadow(color: isActive ? accent.opacity(0.25) : .clear, radius: 16)
    }
}
