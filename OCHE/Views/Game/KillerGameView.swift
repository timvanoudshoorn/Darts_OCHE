import SwiftUI

/// Killer: bull-off to claim a number, go live, then hunt opponents' lives.
struct KillerGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: KillerEngine
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var multiplier: Multiplier = .single
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false

    private let accent = GameMode.killer.accentColor
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)

    var body: some View {
        Group {
            if showGameOver {
                GameOverView(
                    mode: .killer,
                    players: engine.players,
                    winnerIndex: engine.winnerIndex,
                    dartLog: engine.dartLog,
                    extraInfo: { i in "\(engine.lives(for: i)) lives" },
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
                    title: engine.phase == .assignment ? "Bull-Off" : "Killer",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() }
                )

                statusCard

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(engine.players.indices, id: \.self) { i in
                            KillerCard(
                                playerName: engine.players[i].name,
                                number: engine.assignedNumber(for: i),
                                marks: engine.marks(for: i),
                                isLive: engine.isLive(i),
                                lives: engine.lives(for: i),
                                isActive: i == engine.currentPlayerIndex,
                                accent: accent
                            )
                            .frame(width: 150)
                        }
                    }
                    .padding(.vertical, 4)
                }

                DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

                Spacer(minLength: 0)

                Group {
                    if engine.phase == .assignment {
                        claimPad
                    } else if !engine.isLive(engine.currentPlayerIndex) {
                        hitMissPad
                    } else {
                        killerLivePad
                    }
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

    /// Bull-off assignment pad: exactly one dart, single multiplier only, and
    /// only unclaimed numbers are offered — no double/triple/bull/miss choices.
    private var claimPad: some View {
        let claimed = Set(engine.players.indices.compactMap { engine.assignedNumber(for: $0) })
        let available = (1...20).reversed().filter { !claimed.contains($0) }
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(available, id: \.self) { n in
                let dart = Dart(value: n, multiplier: .single)
                NumberPadButton(dart: dart, state: .target, accent: accent) {
                    handleThrow(dart)
                }
            }
        }
    }

    /// Building-lives pad for a player who has claimed a number but isn't a
    /// killer yet — just Hit (own number) or Miss, no full grid.
    private var hitMissPad: some View {
        let ownNumber = engine.assignedNumber(for: engine.currentPlayerIndex) ?? 0
        return HStack(spacing: 8) {
            Button {
                handleThrow(Dart(value: ownNumber, multiplier: .single))
            } label: {
                Label("HIT", systemImage: "checkmark")
                    .font(OcheFont.button(26))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .background(RoundedRectangle(cornerRadius: Corner.lg).fill(Theme.green.opacity(0.22)))
                    .overlay(RoundedRectangle(cornerRadius: Corner.lg).strokeBorder(Theme.green, lineWidth: 2))
                    .foregroundStyle(Theme.green)
            }
            .buttonStyle(SquashButtonStyle())
            .frame(maxWidth: .infinity)

            Button {
                handleThrow(Dart.miss)
            } label: {
                Text("MISS")
                    .font(OcheFont.button(22))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .background(RoundedRectangle(cornerRadius: Corner.lg).fill(Theme.surfaceElevated))
                    .overlay(RoundedRectangle(cornerRadius: Corner.lg).strokeBorder(Theme.stroke, lineWidth: 1))
                    .foregroundStyle(Theme.textSecondary)
            }
            .buttonStyle(SquashButtonStyle())
            .frame(maxWidth: .infinity)
        }
    }

    /// Hunting pad for a live killer: only other players' claimed (and still
    /// alive) numbers are targetable, plus Miss — never your own number or an
    /// unclaimed one.
    private var killerLivePad: some View {
        let p = engine.currentPlayerIndex
        let targets = engine.players.indices
            .filter { $0 != p && engine.lives(for: $0) > 0 }
            .compactMap { engine.assignedNumber(for: $0) }
            .sorted(by: >)

        return VStack(spacing: 12) {
            MultiplierSelector(multiplier: $multiplier)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(targets, id: \.self) { n in
                    let dart = Dart(value: n, multiplier: multiplier)
                    NumberPadButton(dart: dart, state: cellState(dart), accent: accent) {
                        handleThrow(dart)
                    }
                }
            }

            Button {
                handleThrow(Dart.miss)
            } label: {
                Text("MISS")
                    .font(OcheFont.button(22))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(RoundedRectangle(cornerRadius: Corner.lg).fill(Theme.surfaceElevated))
                    .overlay(RoundedRectangle(cornerRadius: Corner.lg).strokeBorder(Theme.stroke, lineWidth: 1))
                    .foregroundStyle(Theme.textSecondary)
            }
            .buttonStyle(SquashButtonStyle())
        }
    }

    /// Status card describing what the current player needs to do.
    private var statusCard: some View {
        let p = engine.currentPlayerIndex
        let text: String
        let isKillerBanner: Bool

        if engine.phase == .assignment {
            text = "\(engine.currentPlayer.name): throw to claim your number"
            isKillerBanner = false
        } else if engine.isLive(p) {
            text = "\(engine.currentPlayer.name) is a Killer — hit a rival's number"
            isKillerBanner = true
        } else if let number = engine.assignedNumber(for: p) {
            let remaining = max(0, 3 - engine.marks(for: p))
            text = "\(engine.currentPlayer.name): hit \(number) — \(remaining) more to go live"
            isKillerBanner = false
        } else {
            text = "\(engine.currentPlayer.name)'s turn"
            isKillerBanner = false
        }

        return HStack(spacing: 8) {
            if isKillerBanner {
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.bust)
            }
            Text(text)
                .font(OcheFont.body(14))
                .foregroundStyle(isKillerBanner ? Theme.bust : Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, isKillerBanner ? 10 : 0)
        .padding(.horizontal, isKillerBanner ? 14 : 0)
        .background(
            Group {
                if isKillerBanner {
                    RoundedRectangle(cornerRadius: Corner.md)
                        .fill(Theme.bust.opacity(0.12))
                        .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(Theme.bust.opacity(0.5), lineWidth: 1.5))
                }
            }
        )
    }

    private func cellState(_ dart: Dart) -> NumberPadCellState {
        guard dart.points > 0 else { return .normal }

        let p = engine.currentPlayerIndex
        guard dart.value >= 1, dart.value <= 20 else { return .normal }

        if engine.assignedNumber(for: p) == dart.value {
            return engine.isLive(p) ? .bust : .target
        }
        if engine.isLive(p),
           engine.players.indices.contains(where: { $0 != p && engine.assignedNumber(for: $0) == dart.value }) {
            return .checkout
        }
        return .normal
    }

    private func handleThrow(_ dart: Dart) {
        if engine.phase == .assignment {
            let playerName = engine.currentPlayer.name
            let assigned = engine.throwAssignmentDart(dart)
            if assigned {
                popup = PopupEvent(title: "\(dart.value)", subtitle: "\(playerName)'s number", icon: "scope", kind: .success, color: accent)
                HapticManager.shared.bigHit()
                SoundManager.shared.play(.doubleHit)
            } else {
                HapticManager.shared.dartThrown()
                SoundManager.shared.play(.dartHit)
            }
            return
        }

        let p = engine.currentPlayerIndex
        let playerName = engine.currentPlayer.name
        let cell = cellState(dart)
        let previousPlayerIndex = p

        let gameEnded = engine.throwDart(dart)

        if gameEnded {
            popup = .gameOver(winner: playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                showGameOver = true
            }
            return
        }

        switch cell {
        case .target:
            popup = PopupEvent(title: "Going Live!", subtitle: "\(playerName) is live", icon: "flame.fill", kind: .success, color: accent)
            HapticManager.shared.bigHit()
            SoundManager.shared.play(.doubleHit)

        case .bust:
            popup = PopupEvent(title: "Self Hit!", subtitle: "Lost \(dart.multiplier.rawValue) life", icon: "heart.slash.fill", kind: .bust, color: Theme.bust)
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)

        case .checkout:
            popup = PopupEvent(title: "Hit!", subtitle: "-\(dart.multiplier.rawValue) lives", icon: "burst.fill", kind: .danger, color: Theme.triple)
            HapticManager.shared.bigHit()
            SoundManager.shared.play(.tripleHit)

        default:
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

/// Per-player Killer card: claimed number, live/marks status, lives remaining.
struct KillerCard: View {
    var playerName: String
    var number: Int?
    var marks: Int
    var isLive: Bool
    var lives: Int
    var isActive: Bool
    var accent: Color

    private var isEliminated: Bool { lives == 0 }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Circle()
                    .fill(isActive ? accent : Theme.textTertiary)
                    .frame(width: 8, height: 8)
                Text(playerName.uppercased())
                    .font(OcheFont.label(13))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                    .strikethrough(isEliminated)
                Spacer()
                Image(systemName: isLive ? "skull.fill" : "heart.fill")
                    .foregroundStyle(isLive ? Theme.bust : accent)
            }

            Text(number.map { "\($0)" } ?? "—")
                .font(OcheFont.scoreDisplay(isActive ? 44 : 32))
                .foregroundStyle(Theme.textPrimary)

            if !isLive {
                HStack(spacing: 4) {
                    ForEach(0..<3) { i in
                        Circle()
                            .fill(i < marks ? accent : Theme.stroke)
                            .frame(width: 8, height: 8)
                    }
                }
            } else {
                Label("KILLER", systemImage: "bolt.heart.fill")
                    .font(OcheFont.label(11))
                    .foregroundStyle(Theme.bust)
            }

            HStack(spacing: 4) {
                ForEach(0..<max(lives, 0), id: \.self) { _ in
                    Image(systemName: "heart.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.bust)
                }
                if lives == 0 {
                    Text("OUT")
                        .font(OcheFont.label(11))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity)
        .opacity(isEliminated ? 0.4 : 1.0)
        .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.surface))
        .overlay(
            Group {
                if isLive {
                    RoundedRectangle(cornerRadius: Corner.xl)
                        .strokeBorder(Theme.accentGradient, lineWidth: 2)
                        .shadow(color: Theme.bust.opacity(0.5), radius: 8)
                } else {
                    RoundedRectangle(cornerRadius: Corner.xl)
                        .strokeBorder(isActive ? accent.opacity(0.5) : Theme.stroke, lineWidth: isActive ? 2 : 1)
                }
            }
        )
    }
}
