import SwiftUI
import SwiftData

/// Shared end-of-match summary: winner, per-player stats (computed fresh from
/// the dart log so Undo/edits are always reflected accurately), and actions
/// to play again or return home. Persists a `MatchRecord` and folds the
/// result into each player's `PlayerProfile` on appear.
struct GameOverView: View {
    let mode: GameMode
    let players: [GamePlayer]
    let winnerIndex: Int?
    let dartLog: [DartLogEntry]
    /// Optional extra line per player (e.g. "0 remaining", "Lives: 3").
    var extraInfo: (Int) -> String? = { _ in nil }
    var winnerNote: String? = nil

    /// If `nil`, the default behavior (via `AppRouter`) is used: "Play Again"
    /// pushes a fresh match with `config`, "Home" pops to root.
    var onPlayAgain: (() -> Void)? = nil
    var onHome: (() -> Void)? = nil
    var config: GameLaunchConfig

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var router: AppRouter
    @State private var saved = false
    @State private var revealed = false
    /// Which player's stats the tabs currently show (defaults to the winner).
    @State private var selected: Int? = nil

    private var stats: [MatchStatistics] {
        players.indices.map { MatchStatistics.compute(from: dartLog, playerIndex: $0) }
    }

    private var rankedIndices: [Int] {
        players.indices.sorted { a, b in
            if a == winnerIndex { return true }
            if b == winnerIndex { return false }
            return stats[a].threeDartAverage > stats[b].threeDartAverage
        }
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            // One screen, no scrolling: winner on top, one tab per player for
            // the stats, actions pinned at the bottom.
            VStack(spacing: 16) {
                header

                if players.count > 1 {
                    playerTabs
                }

                playerStatsCard(selected ?? rankedIndices.first ?? 0)

                Spacer(minLength: 0)

                VStack(spacing: 10) {
                    Button(action: { (onPlayAgain ?? defaultPlayAgain)() }) {
                        Text("PLAY AGAIN")
                            .font(OcheFont.heading(20))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(mode.accentColor))
                            .foregroundStyle(Color.black)
                    }
                    Button(action: { (onHome ?? defaultHome)() }) {
                        Text("HOME")
                            .font(OcheFont.heading(18))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: Corner.xl).strokeBorder(Theme.stroke, lineWidth: 1))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                .buttonStyle(SquashButtonStyle())
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.top, 12)
            .padding(.bottom, Spacing.lg)

            if winnerIndex != nil {
                ConfettiBurst()
                    .allowsHitTesting(false)
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            saveResult()
            withAnimation(Motion.bounce) {
                revealed = true
            }
        }
    }

    /// Compact header: medal on the left, winner on the right.
    private var header: some View {
        HStack(spacing: 16) {
            ZStack {
                ForEach([1.0, 0.78, 0.56], id: \.self) { f in
                    Circle()
                        .strokeBorder(Theme.cyan.opacity(0.10 + (1 - f) * 0.35), lineWidth: 1.5)
                        .frame(width: 88 * f, height: 88 * f)
                }
                Image(systemName: "trophy.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Theme.accentGradient)
            }
            .frame(width: 88, height: 88)
            .scaleEffect(revealed ? 1 : 0.4)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(winnerIndex == nil ? "SESSION COMPLETE" : "WINNER")
                    .font(OcheFont.label(13))
                    .foregroundStyle(Theme.textSecondary)
                    .tracking(2)
                if let winnerIndex {
                    Text(players[winnerIndex].name.uppercased())
                        .font(OcheFont.scoreDisplay(44))
                        .foregroundStyle(Theme.accentGradient)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .opacity(revealed ? 1 : 0)
                        .accessibilityLabel("Winner: \(players[winnerIndex].name)")
                    if let winnerNote {
                        Text(winnerNote)
                            .font(OcheFont.body(13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    Text("NO RESULT")
                        .font(OcheFont.scoreDisplay(36))
                        .foregroundStyle(Theme.textPrimary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// One tab per player, winner first.
    private var playerTabs: some View {
        HStack(spacing: 8) {
            ForEach(rankedIndices, id: \.self) { i in
                let on = i == (selected ?? rankedIndices.first)
                Button { selected = i } label: {
                    HStack(spacing: 4) {
                        if i == winnerIndex {
                            Image(systemName: "crown.fill").font(.system(size: 11))
                        }
                        Text(players[i].name.uppercased())
                            .font(OcheFont.bodyBold(13))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(on ? mode.accentColor.opacity(0.18) : Theme.surface))
                    .overlay(Capsule().strokeBorder(on ? mode.accentColor : Theme.stroke, lineWidth: on ? 1.5 : 1))
                    .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private func defaultPlayAgain() {
        router.restart(mode: mode, config: config)
    }

    private func defaultHome() {
        router.popToRoot()
    }

    private func playerStatsCard(_ i: Int) -> some View {
        let s = stats[i]
        let isWinner = i == winnerIndex

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(players[i].name.uppercased())
                    .font(OcheFont.heading(18))
                    .foregroundStyle(isWinner ? mode.accentColor : Theme.textPrimary)
                if isWinner {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(Theme.amber)
                        .accessibilityLabel("Winner")
                }
                Spacer()
                if let extra = extraInfo(i) {
                    Text(extra)
                        .font(OcheFont.body(13))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            HStack(spacing: 0) {
                statBlock("3-DART AVG", String(format: "%.1f", s.threeDartAverage))
                statBlock("FIRST 9 AVG", String(format: "%.1f", s.firstNineAverage))
                statBlock("CHECKOUT %", s.checkoutAttempts > 0 ? String(format: "%.0f%%", s.checkoutPercentage) : "—")
            }

            HStack(spacing: 0) {
                statBlock("HIGHEST", "\(s.highestTurn)")
                statBlock("HIGHEST CO", s.highestCheckout > 0 ? "\(s.highestCheckout)" : "—")
                statBlock("BEST LEG", s.bestLegDarts.map { "\($0) darts" } ?? "—")
            }

            HStack(spacing: 8) {
                scoreChip("100+", s.oneHundredPlus)
                scoreChip("140+", s.oneFortyPlus)
                scoreChip("180", s.oneEightys)
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: isWinner, highlightColor: mode.accentColor)
    }

    /// Neutral capsule: the number is white, the label quiet. Colour is kept
    /// for multipliers and state, not for decoration.
    private func scoreChip(_ title: String, _ count: Int) -> some View {
        HStack(spacing: 6) {
            Text("\(count)")
                .font(OcheFont.heading(18))
                .foregroundStyle(Theme.textPrimary)
            Text("× \(title)")
                .font(OcheFont.bodyBold(13))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Capsule().fill(Theme.surfaceElevated))
        .accessibilityElement(children: .combine)
    }

    private func statBlock(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func saveResult() {
        guard !saved else { return }
        saved = true

        let record = MatchRecord(mode: mode, playerNames: players.map(\.name), winnerIndex: winnerIndex, stats: stats, dartLog: dartLog)
        modelContext.insert(record)

        for (i, player) in players.enumerated() {
            let name = player.name
            let descriptor = FetchDescriptor<PlayerProfile>(predicate: #Predicate { $0.name == name })
            let profile = (try? modelContext.fetch(descriptor))?.first ?? {
                let new = PlayerProfile(name: name)
                modelContext.insert(new)
                return new
            }()

            profile.record(stats: stats[i], won: i == winnerIndex)
        }

        try? modelContext.save()
    }
}
