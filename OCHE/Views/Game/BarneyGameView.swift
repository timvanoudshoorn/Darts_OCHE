import SwiftUI

/// Barney Challenge: three darts at 20, 19, 18, 17, 16, 15 and the bull.
struct BarneyGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: BarneyEngine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false

    private let accent = Theme.accent

    var body: some View {
        Group {
            if showGameOver {
                GameOverView(
                    mode: .barney,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in "\(engine.scores[i]) pts" },
                    statTiles: tiles,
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
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .barney, config: config)
    }

    private func tiles(_ i: Int) -> [(String, String)] {
        var turns: [Int: Int] = [:]
        for entry in engine.dartLog where entry.playerIndex == i {
            turns[entry.target ?? 0, default: 0] += BarneyState.points(entry.dart, at: entry.target ?? 0)
        }
        let best = turns.max { $0.value < $1.value }
        return [
            ("POINTS", "\(engine.scores[i])"),
            ("BEST NUMBER", best.map { $0.key == 25 ? "Bull" : "\($0.key)" } ?? "—"),
            ("BEST TURN", best.map { "\($0.value)" } ?? "—")
        ]
    }

    private var targetName: String { engine.target == 25 ? "BULL" : "\(engine.target)" }

    private var tvScore: TVScore {
        TVScore(
            title: "Barney Challenge · \(targetName)",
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
                    title: "Barney Challenge",
                    subtitle: "\(engine.currentPlayer.name)'s turn",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() }
                )

                roundStrip

                Text("THROW AT \(targetName)")
                    .font(OcheFont.label(13))
                    .tracking(1)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)

                TotalScoreboard(
                    names: engine.players.map(\.name),
                    totals: engine.scores,
                    current: engine.currentPlayerIndex
                )

                GameBoard(hits: engine.currentTurnDarts, targetSegment: engine.target)

                DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                pad
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    /// All seven rounds in one row: done ones dimmed, the current one lit.
    private var roundStrip: some View {
        HStack(spacing: 6) {
            ForEach(Array(BarneyState.targets.enumerated()), id: \.offset) { index, target in
                let current = index == engine.currentRound
                let done = index < engine.currentRound
                ZStack {
                    if done {
                        Image(systemName: "checkmark")
                            .symbolFont(14, weight: .bold)
                    } else {
                        Text(target == 25 ? "B" : "\(target)")
                            .font(current ? OcheFont.heading(28) : OcheFont.bodyBold(15))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: current ? 56 : 40)
                .background(
                    RoundedRectangle(cornerRadius: Corner.md, style: .continuous)
                        .fill(current
                              ? AnyShapeStyle(LinearGradient(colors: [accent, accent.opacity(0.78)], startPoint: .top, endPoint: .bottom))
                              : AnyShapeStyle(done ? accent.opacity(0.12) : Theme.surface))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Corner.md, style: .continuous)
                        .strokeBorder(current ? Color.white.opacity(0.35) : Color.clear, lineWidth: 1)
                        .padding(1)
                )
                .shadow(color: current ? accent.opacity(0.45) : .clear, radius: 12, y: 3)
                .foregroundStyle(current ? Theme.onAccent : (done ? accent.opacity(0.8) : Theme.textSecondary))
                .zIndex(current ? 1 : 0)
            }
        }
        .animation(Motion.settle, value: engine.currentRound)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Round \(min(engine.currentRound + 1, BarneyState.targets.count)) of \(BarneyState.targets.count), throw at \(targetName)")
    }

    private var pad: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                if engine.target == 25 {
                    HitMissButton(title: "BULL", subtitle: "1 point", tint: Theme.color(for: .single)) { handle(Dart(value: 25)) }
                    HitMissButton(title: "D-BULL", subtitle: "2 points", tint: Theme.double) { handle(Dart(value: 25, multiplier: .double)) }
                } else {
                    HitMissButton(title: "SINGLE", subtitle: "1 point", rings: 1, tint: Theme.color(for: .single)) { handle(Dart(value: engine.target)) }
                    HitMissButton(title: "DOUBLE", subtitle: "2 points", rings: 2, tint: Theme.double) { handle(Dart(value: engine.target, multiplier: .double)) }
                    HitMissButton(title: "TRIPLE", subtitle: "3 points", rings: 3, tint: Theme.triple) { handle(Dart(value: engine.target, multiplier: .triple)) }
                }
            }
            HitMissButton(title: "MISS", tint: Theme.textSecondary, filled: false, height: 52) { handle(.miss) }
        }
    }

    private func handle(_ dart: Dart) {
        switch engine.throwDart(dart) {
        case .normal:
            if dart.isMiss {
                HapticManager.shared.dartThrown()
                SoundManager.shared.play(.dartHit)
            } else {
                HapticManager.shared.bigHit()
                SoundManager.shared.play(dart.multiplier == .triple ? .tripleHit : .doubleHit)
            }
        case .turnComplete(let points):
            SpeechCaller.shared.callVisit(points)
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
        case .gameOver(let points):
            SpeechCaller.shared.callVisit(points)
            popup = engine.winnerIndex.map { PopupEvent.gameOver(winner: engine.players[$0].name) } ?? PopupEvent.draw()
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }
        }
    }
}
