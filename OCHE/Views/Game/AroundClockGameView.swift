import SwiftUI

/// Around the Clock: race through a sequence of targets.
struct AroundClockGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: AroundClockEngine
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
                    mode: .aroundTheClock,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in targetLabel(for: i) },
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
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .aroundTheClock, config: config)
    }

    private var tvScore: TVScore {
        TVScore(
            title: "Around the Clock",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: shortTargetLabel(for: i), note: "\(engine.progress[i]) of \(engine.sequence.count)")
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
                    title: "Around the Clock",
                    subtitle: "\(engine.currentPlayer.name)'s turn",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() }
                )

                progressCards

                HStack(spacing: 14) {
                    Text("THROW\nAT")
                        .font(OcheFont.label(13))
                        .tracking(1)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(Theme.textSecondary)
                    TargetBadge(text: shortTargetLabel(for: engine.currentPlayerIndex), accent: accent)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Target \(shortTargetLabel(for: engine.currentPlayerIndex))")
                .animation(Motion.settle, value: engine.currentTarget(for: engine.currentPlayerIndex))

                GameBoard(
                    hits: engine.currentTurnDarts,
                    completedSegments: completedSegments,
                    targetSegment: engine.currentTarget(for: engine.currentPlayerIndex)
                )

                DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                targetPad
            }
            .padding(16)
            .padding(.bottom, 8)
        }
        .popupOverlay($popup, settings: settings)
        .screenFlash($flashColor, settings: settings)
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    /// Numbers the player on turn has already hit, shaded on the board.
    private var completedSegments: Set<Int> {
        let done = engine.progress[engine.currentPlayerIndex]
        guard done > 0 else { return [] }
        return Set(engine.sequence.prefix(done))
    }

    private func targetLabel(for player: Int) -> String {
        if let target = engine.currentTarget(for: player) {
            return target == 25 ? "Target: Bull" : "Target: \(target)"
        }
        return "Finished!"
    }

    /// One full-width card per player for one or two players, a grid after that.
    @ViewBuilder
    private var progressCards: some View {
        if engine.players.count <= 2 {
            VStack(spacing: 8) {
                ForEach(engine.players.indices, id: \.self) { i in progressCard(i, compact: false) }
            }
        } else {
            PlayerGrid(count: engine.players.count) { i in progressCard(i, compact: true) }
        }
    }

    private func progressCard(_ i: Int, compact: Bool) -> some View {
        ProgressCard(
            playerName: engine.players[i].name,
            targetLabel: shortTargetLabel(for: i),
            progress: engine.progress[i],
            total: engine.sequence.count,
            isActive: i == engine.currentPlayerIndex,
            accent: accent,
            compact: compact
        )
    }

    private func shortTargetLabel(for player: Int) -> String {
        if let target = engine.currentTarget(for: player) {
            return target == 25 ? "BULL" : "\(target)"
        }
        return "DONE"
    }

    /// Always exactly 4 buttons: Single/Double/Triple of the *current target*
    /// + Miss — never the full 20-number grid, since only the active target
    /// is ever a relevant throw in this mode. `engine.multipliersCount` is a
    /// pure scoring rule now (how far a multiplier-hit advances), not a pad
    /// selector — every multiplier is always offered here regardless of it.
    @ViewBuilder
    private var targetPad: some View {
        // Defensive fallback for the brief nil-target window between a
        // player's final hit and the game-over transition firing — mirrors
        // the old simplePad's `?? 0` behavior rather than force-unwrapping.
        let target = engine.currentTarget(for: engine.currentPlayerIndex) ?? 0

        // Hit or miss is all this game needs. When multipliers count, a
        // double/triple skips ahead, so those two stay as small extras next to
        // the big HIT (a plain HIT is a single).
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HitMissButton(title: "HIT", subtitle: target == 25 ? "Bull" : "\(target)", systemImage: "checkmark", tint: accent, height: 76) {
                    handleThrow(Dart(value: target, multiplier: .single))
                }
                .frame(maxWidth: .infinity)

                if engine.multipliersCount {
                    HitMissButton(title: "D", subtitle: "Double", rings: 2, tint: Theme.double, height: 76) {
                        handleThrow(Dart(value: target, multiplier: .double))
                    }
                    .frame(width: 96)

                    if target != 25 {
                        HitMissButton(title: "T", subtitle: "Triple", rings: 3, tint: Theme.triple, height: 76) {
                            handleThrow(Dart(value: target, multiplier: .triple))
                        }
                        .frame(width: 96)
                    }
                }
            }

            HitMissButton(title: "MISS", tint: Theme.textSecondary, filled: false, height: 56) {
                handleThrow(Dart.miss)
            }
        }
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        engine.isOnTarget(dart) ? .target : .normal
    }

    private func handleThrow(_ dart: Dart) {
        let wasOnTarget = engine.isOnTarget(dart)
        let playerName = engine.currentPlayer.name
        let previousPlayerIndex = engine.currentPlayerIndex

        let finished = engine.throwDart(dart)

        if finished {
            popup = .gameOver(winner: playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }
        } else if wasOnTarget {
            popup = PopupEvent(title: dart.fullLabel, subtitle: "Nice hit!", icon: "checkmark.circle.fill", kind: .success, color: accent)
            HapticManager.shared.bigHit()
            SoundManager.shared.play(.doubleHit)
            // If this hit also ended the turn, the hit popup wins over "Turn Done".
        } else if engine.currentPlayerIndex != previousPlayerIndex {
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
        } else {
            HapticManager.shared.dartThrown()
            SoundManager.shared.play(.dartHit)
        }
    }
}

/// Progress toward the end of the sequence for one player.
struct ProgressCard: View {
    var playerName: String
    var targetLabel: String
    var progress: Int
    var total: Int
    var isActive: Bool
    var accent: Color
    var compact: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(playerName)
                    .font(OcheFont.bodyBold(compact ? 13 : 15))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text(targetLabel)
                    .font(OcheFont.scoreDisplay(compact ? 20 : 28))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            ProgressView(value: Double(progress), total: Double(total))
                .tint(isActive ? accent : Color.white.opacity(0.35))

            Text("\(progress) / \(total)")
                .font(OcheFont.body(12))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, compact ? 8 : 16)
        .padding(.vertical, compact ? 8 : 10)
        .frame(maxWidth: .infinity)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: isActive, highlightColor: accent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(playerName), target \(targetLabel), \(progress) of \(total)\(isActive ? ", throwing" : "")")
    }
}
