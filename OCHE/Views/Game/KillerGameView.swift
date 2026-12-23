import SwiftUI
import SwiftData

/// Killer: bull-off to claim a number, collect lives, then take the others'.
struct KillerGameView: View {
    let config: GameLaunchConfig
    @StateObject var engine: KillerEngine
    @EnvironmentObject private var settings: SettingsStore
    @Query private var profiles: [PlayerProfile]
    @Environment(\.dismiss) private var dismiss

    @State private var multiplier: Multiplier = .single
    @State private var popup: PopupEvent? = nil
    @State private var flashColor: Color? = nil
    @State private var showSettings = false
    @State private var showGameOver = false

    private let accent = Theme.accent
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
        .keepsMatch(engine.current, isOver: engine.isGameOver, mode: .killer, config: config)
    }

    private var tvScore: TVScore {
        TVScore(
            title: "Killer",
            rows: engine.players.indices.map { i in
                TVScore.Row(name: engine.players[i].name, value: "\(engine.lives(for: i))", note: engine.assignedNumber(for: i).map { "Number \($0)" } ?? "No number yet")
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
                    title: "Killer",
                    subtitle: "\(engine.currentPlayer.name)'s turn",
                    accent: accent,
                    canUndo: engine.canUndo,
                    onUndo: { engine.undo() },
                    onSettings: { showSettings = true },
                    onQuit: { dismiss() }
                )

                statusCard

                // Everyone is visible at once, no sideways scrolling: up to 4
                // across, more players wrap onto a second row.
                // Two big cards per row up to 4 players, four small ones after.
                let compact = engine.players.count > 2
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: engine.players.count <= 2 ? 2 : min(engine.players.count, 4)),
                    spacing: 8
                ) {
                    ForEach(engine.players.indices, id: \.self) { i in
                        KillerCard(
                            playerName: engine.players[i].name,
                            number: engine.assignedNumber(for: i),
                            isLive: engine.isLive(i),
                            isOut: engine.isOut(i),
                            lives: engine.lives(for: i),
                            maxLives: engine.maxLives,
                            isActive: i == engine.currentPlayerIndex,
                            accent: accent,
                            compact: compact
                        )
                    }
                }

                GameBoard(
                    hits: engine.currentTurnDarts,
                    segmentOwners: segmentOwners,
                    deadSegments: deadSegments
                )

                DartsThisTurnView(darts: engine.currentTurnDarts, accent: accent)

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

    /// Each claimed number, lit on the board in its owner's colour.
    private var segmentOwners: [Int: Color] {
        var owners: [Int: Color] = [:]
        for i in engine.players.indices {
            if let number = engine.assignedNumber(for: i) {
                owners[number] = profiles.color(for: engine.players[i].name)
            }
        }
        return owners
    }

    /// Numbers of players who are out.
    private var deadSegments: Set<Int> {
        Set(engine.players.indices.filter { engine.isOut($0) }.compactMap { engine.assignedNumber(for: $0) })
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

    /// Pad for a player who is still collecting lives: how they hit their own
    /// number, or Miss. No full grid.
    private var hitMissPad: some View {
        let ownNumber = engine.assignedNumber(for: engine.currentPlayerIndex) ?? 0
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                HitMissButton(title: "SINGLE", subtitle: "+1 life", rings: 1, tint: Theme.green, height: 72) {
                    handleThrow(Dart(value: ownNumber, multiplier: .single))
                }
                HitMissButton(title: "DOUBLE", subtitle: "+2 lives", rings: 2, tint: Theme.double, height: 72) {
                    handleThrow(Dart(value: ownNumber, multiplier: .double))
                }
                HitMissButton(title: "TRIPLE", subtitle: "+3 lives", rings: 3, tint: Theme.triple, height: 72) {
                    handleThrow(Dart(value: ownNumber, multiplier: .triple))
                }
            }

            HitMissButton(title: "MISS", tint: Theme.textSecondary, filled: false, height: 56) {
                handleThrow(Dart.miss)
            }
        }
    }

    /// Hunting pad for a Killer: pick single, double or triple (big buttons,
    /// like when collecting lives), then tap who was hit. A rival without
    /// lives goes out on any hit.
    private var killerLivePad: some View {
        let p = engine.currentPlayerIndex
        let rivals = engine.players.indices.filter { $0 != p && !engine.isOut($0) }
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach([Multiplier.single, .double, .triple], id: \.self) { m in
                    let lives = m.rawValue
                    HitMissButton(
                        title: m == .single ? "SINGLE" : (m == .double ? "DOUBLE" : "TRIPLE"),
                        subtitle: lives == 1 ? "-1 life" : "-\(lives) lives",
                        rings: lives,
                        tint: m == .single ? Theme.green : Theme.color(for: m),
                        filled: multiplier == m,
                        height: 72
                    ) {
                        multiplier = m
                    }
                    .accessibilityAddTraits(multiplier == m ? .isSelected : [])
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(rivals, id: \.self) { i in
                    if let n = engine.assignedNumber(for: i) {
                        RivalKey(
                            name: engine.players[i].name,
                            number: n,
                            lives: engine.lives(for: i),
                            maxLives: engine.maxLives
                        ) {
                            handleThrow(Dart(value: n, multiplier: multiplier))
                            multiplier = .single
                        }
                    }
                }
            }

            HitMissButton(title: "MISS", tint: Theme.textSecondary, filled: false, height: 48) {
                handleThrow(Dart.miss)
                multiplier = .single
            }
        }
    }

    /// Status banner describing what the current player needs to do.
    private var statusCard: some View {
        let p = engine.currentPlayerIndex
        let tag: String
        let detail: String
        let isKillerBanner: Bool

        if engine.phase == .assignment {
            tag = "CLAIM"
            detail = "\(engine.currentPlayer.name): throw to claim your number"
            isKillerBanner = false
        } else if engine.isLive(p) {
            tag = "KILLER"
            detail = "\(engine.currentPlayer.name): hit a rival's number"
            isKillerBanner = true
        } else if let number = engine.assignedNumber(for: p) {
            let remaining = max(0, engine.maxLives - engine.lives(for: p))
            tag = "BUILD"
            detail = "\(engine.currentPlayer.name): hit \(number), \(remaining) more to be Killer"
            isKillerBanner = false
        } else {
            tag = "TURN"
            detail = "\(engine.currentPlayer.name)'s turn"
            isKillerBanner = false
        }
        let tone = isKillerBanner ? Theme.bust : accent

        return HStack(spacing: 10) {
            Text(tag)
                .font(OcheFont.scoreDisplay(17))
                .tracking(1.5)
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Capsule().fill(LinearGradient(colors: [tone, tone.opacity(0.75)], startPoint: .top, endPoint: .bottom)))
                .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 2, ty: 0))
            Text(detail)
                .font(OcheFont.bodyBold(14))
                .foregroundStyle(isKillerBanner ? Theme.textPrimary : Theme.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: Corner.md, style: .continuous)
                .fill(LinearGradient(colors: [tone.opacity(isKillerBanner ? 0.22 : 0.10), tone.opacity(0.03)], startPoint: .leading, endPoint: .trailing))
                .overlay(RoundedRectangle(cornerRadius: Corner.md, style: .continuous).strokeBorder(tone.opacity(isKillerBanner ? 0.6 : 0.25), lineWidth: isKillerBanner ? 1.5 : 1))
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
        let target = engine.players.indices.first { engine.assignedNumber(for: $0) == dart.value }
        let targetWasOut = target.map { engine.isOut($0) } ?? false

        let gameEnded = engine.throwDart(dart)

        if gameEnded {
            // The thrower is not always the winner (a self-hit can end it).
            popup = .gameOver(winner: engine.winnerIndex.map { engine.players[$0].name } ?? playerName)
            flashColor = Theme.scoreCheckout
            HapticManager.shared.checkout()
            SoundManager.shared.play(.checkout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if engine.isGameOver { showGameOver = true }
            }
            return
        }

        switch cell {
        case .target:
            if engine.isLive(previousPlayerIndex) {
                popup = PopupEvent(title: "Killer!", subtitle: "\(playerName) is a Killer", icon: "flame.fill", kind: .success, color: accent)
                HapticManager.shared.bigHit()
                SoundManager.shared.play(.doubleHit)
            } else {
                let toGo = max(0, engine.maxLives - engine.lives(for: previousPlayerIndex))
                popup = PopupEvent(title: "Hit", subtitle: "\(toGo) more to be Killer", icon: "checkmark.circle.fill", kind: .info, color: accent)
                HapticManager.shared.dartThrown()
                SoundManager.shared.play(.dartHit)
            }

        case .bust:
            popup = PopupEvent(title: "Self Hit!", subtitle: dart.multiplier.rawValue == 1 ? "Lost 1 life" : "Lost \(dart.multiplier.rawValue) lives", icon: "heart.slash.fill", kind: .bust, color: Theme.bust)
            flashColor = Theme.bust
            HapticManager.shared.bust()
            SoundManager.shared.play(.bust)

        case .checkout:
            popup = PopupEvent(title: "Hit!", subtitle: dart.multiplier.rawValue == 1 ? "1 life taken" : "\(dart.multiplier.rawValue) lives taken", icon: "burst.fill", kind: .danger, color: Theme.triple)
            HapticManager.shared.bigHit()
            SoundManager.shared.play(.tripleHit)

        default:
            HapticManager.shared.dartThrown()
            SoundManager.shared.play(.dartHit)
        }

        if let target, !targetWasOut, engine.isOut(target) {
            popup = PopupEvent(title: "Out!", subtitle: "\(engine.players[target].name) is out", icon: "heart.slash.fill", kind: .bust, color: Theme.bust)
        } else if engine.currentPlayerIndex != previousPlayerIndex {
            popup = .turnDone(next: engine.currentPlayer.name)
            HapticManager.shared.turnAdvance()
            SoundManager.shared.play(.turnAdvance)
        }
    }
}

/// Per-player Killer card: claimed number inside board rings, status chip and
/// a row of hearts for the lives.
struct KillerCard: View {
    var playerName: String
    var number: Int?
    var isLive: Bool
    var isOut: Bool
    var lives: Int
    var maxLives: Int
    var isActive: Bool
    var accent: Color
    var compact: Bool = false

    private var tone: Color { isLive ? Theme.bust : accent }

    var body: some View {
        VStack(spacing: compact ? 5 : 7) {
            HStack(spacing: 6) {
                PlayerAvatar(name: playerName, isActive: isActive, size: compact ? 18 : 24)
                Text(playerName)
                    .font(OcheFont.bodyBold(compact ? 13 : 15))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .strikethrough(isOut)
                Spacer(minLength: 0)
            }

            numberDisc

            statusChip

            livesRow
        }
        .padding(compact ? Spacing.sm : Spacing.md)
        .frame(maxWidth: .infinity)
        .opacity(isOut ? 0.4 : 1.0)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: isActive, highlightColor: tone)
        .overlay {
            if isActive {
                RoundedRectangle(cornerRadius: Corner.xl)
                    .fill(LinearGradient(colors: [tone.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center))
                    .allowsHitTesting(false)
            }
        }
    }

    /// The claimed number inside rings, like looking at the board.
    private var numberDisc: some View {
        let d: CGFloat = compact ? 50 : 70
        return ZStack {
            // Only the player on turn gets colour; the others stay neutral.
            if isActive {
                Circle().fill(RadialGradient(colors: [tone.opacity(0.22), .clear], center: .center, startRadius: 2, endRadius: d * 0.6))
            }
            Circle().strokeBorder(isActive ? tone.opacity(0.7) : Color.white.opacity(0.16), lineWidth: 2)
            Circle().strokeBorder(isActive ? tone.opacity(0.3) : Color.white.opacity(0.07), lineWidth: 2).padding(compact ? 5 : 7)
            Text(number.map { "\($0)" } ?? "?")
                .font(OcheFont.scoreDisplay(compact ? 30 : 44))
                .foregroundStyle(LinearGradient(colors: [Theme.textPrimary, Theme.textPrimary.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.55), radius: 0, y: 1.5)
                .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 3, ty: 0))
        }
        .frame(width: d, height: d)
    }

    private var statusChip: some View {
        let hot = isLive && !isOut
        let text = isOut ? "OUT" : (isLive ? "KILLER" : "BUILDING")
        return HStack(spacing: 4) {
            if hot { Image(systemName: "skull.fill").font(.system(size: 10, weight: .bold)) }
            Text(text)
                .font(OcheFont.scoreDisplay(compact ? 12 : 14))
                .tracking(1.4)
        }
        .foregroundStyle(hot ? Theme.onAccent : Theme.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .background(Capsule().fill(hot ? AnyShapeStyle(Theme.bust) : AnyShapeStyle(Color.white.opacity(0.07))))
        .overlay(Capsule().strokeBorder(hot ? Color.clear : Color.white.opacity(0.14), lineWidth: 1))
    }

    /// A heart per life, filled or empty; as a number when there are too many
    /// to fit on a card.
    private var livesRow: some View {
        HStack(spacing: compact ? 3 : 4) {
            if maxLives <= (compact ? 4 : 7) {
                ForEach(0..<max(maxLives, 1), id: \.self) { i in
                    Image(systemName: i < lives ? "heart.fill" : "heart")
                        .font(.system(size: compact ? 11 : 14, weight: .bold))
                        .foregroundStyle(i < lives ? Theme.bust : Theme.textTertiary)
                                        }
            } else {
                Image(systemName: "heart.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.bust)
                Text("\(lives)/\(maxLives)")
                    .font(OcheFont.scoreDisplay(16))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(lives) of \(maxLives) lives")
    }
}

/// A rival to shoot at: their number in rings, their name and their hearts on
/// dark glass with a red edge. Tapping it throws the chosen multiplier at them.
struct RivalKey: View {
    var name: String
    var number: Int
    var lives: Int
    var maxLives: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [Theme.bust.opacity(0.35), .clear], center: .center, startRadius: 1, endRadius: 26))
                    Circle().strokeBorder(Theme.bust.opacity(0.7), lineWidth: 2)
                    Circle().strokeBorder(Theme.bust.opacity(0.3), lineWidth: 1.5).padding(5)
                    Text("\(number)")
                        .font(OcheFont.scoreDisplay(22))
                        .foregroundStyle(Theme.textPrimary)
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 2, ty: 0))
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 2) {
                    Text(name.uppercased())
                        .font(OcheFont.scoreDisplay(20))
                        .tracking(1.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.16, d: 1, tx: 2, ty: 0))
                    HStack(spacing: 2) {
                        if maxLives <= 5 {
                            ForEach(0..<max(maxLives, 1), id: \.self) { i in
                                Image(systemName: i < lives ? "heart.fill" : "heart")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(i < lives ? Theme.bust : Theme.textTertiary)
                            }
                        } else {
                            Image(systemName: "heart.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.bust)
                            Text("\(lives)/\(maxLives)").font(OcheFont.label(11)).foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "scope")
                    .symbolFont(18, weight: .bold)
                    .foregroundStyle(Theme.bust)
            }
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(
                RoundedRectangle(cornerRadius: Corner.lg, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.bust.opacity(0.28), Theme.bust.opacity(0.08)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(RoundedRectangle(cornerRadius: Corner.lg, style: .continuous).strokeBorder(Theme.bust.opacity(0.65), lineWidth: 1.5))
            .padding(.bottom, 3)
            .background(RoundedRectangle(cornerRadius: Corner.lg, style: .continuous).fill(Color.black.opacity(0.5)))
        }
        .buttonStyle(SquashButtonStyle())
        .accessibilityLabel("Hit \(name), number \(number), \(lives) lives")
    }
}
