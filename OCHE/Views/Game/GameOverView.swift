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
        let all = stats   // computed once, not once per comparison
        return players.indices.sorted { a, b in
            if a == winnerIndex { return true }
            if b == winnerIndex { return false }
            return all[a].threeDartAverage > all[b].threeDartAverage
        }
    }

    /// A finished multi-player match without a single winner (a shared top
    /// score in Count-Up or Halve-It). The 170 drill never has a winner.
    private var isDraw: Bool {
        winnerIndex == nil && mode != .practice170 && players.count > 1
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            // One screen: winner on top, one tab per player for the stats,
            // actions at the bottom. Scrolls only when large text needs it.
            FitOrScroll { page }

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

    /// Header, player tabs, the chosen player's stats and the actions.
    private var page: some View {
        VStack(spacing: 16) {
            header

            if players.count > 1 {
                playerTabs
            }

            playerStatsCard(selected ?? rankedIndices.first ?? 0)

            // Up to 4 rows; more would push the buttons off the screen.
            if mode == .standard, (2...4).contains(players.count) {
                averageComparison
            }

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                Button(action: { (onPlayAgain ?? defaultPlayAgain)() }) {
                    Text("PLAY AGAIN")
                        .font(OcheFont.heading(20))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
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
    }

    /// The winner's name, big and centred.
    private var header: some View {
        VStack(spacing: 0) {
            Text(winnerIndex != nil ? "WINNER" : (isDraw ? "RESULT" : "SESSION COMPLETE"))
                .font(OcheFont.label(14))
                .tracking(3)
                .foregroundStyle(Theme.textSecondary)
            if let winnerIndex {
                PlayerAvatar(name: players[winnerIndex].name, size: 72)
                    .padding(.vertical, 4)
                Text(players[winnerIndex].name.uppercased())
                    .font(OcheFont.scoreDisplay(72))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .shadow(color: Theme.accent.opacity(0.45), radius: 22)
                    .scaleEffect(revealed ? 1 : 0.6)
                    .opacity(revealed ? 1 : 0)
                    .accessibilityLabel("Winner: \(players[winnerIndex].name)")
                if let winnerNote {
                    Text(winnerNote)
                        .font(OcheFont.body(14))
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                Text(isDraw ? "DRAW" : "NO RESULT")
                    .font(OcheFont.scoreDisplay(48))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.sm)
    }

    /// 3-dart averages next to each other as bars. Only for 301/501, the one
    /// mode where an average says who played better.
    private var averageComparison: some View {
        let all = stats
        let best = max(all.map(\.threeDartAverage).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 8) {
            Text("3-DART AVERAGE")
                .font(OcheFont.label(13))
                .tracking(1)
                .foregroundStyle(Theme.textSecondary)
            ForEach(rankedIndices, id: \.self) { i in
                HStack(spacing: 10) {
                    Text(players[i].name)
                        .font(OcheFont.bodyBold(14))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .frame(width: 64, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.07))
                            Capsule()
                                .fill(i == winnerIndex ? Theme.accent : Color.white.opacity(0.35))
                                .frame(width: geo.size.width * CGFloat(all[i].threeDartAverage / best))
                        }
                    }
                    .frame(height: 10)
                    Text(String(format: "%.1f", all[i].threeDartAverage))
                        .font(OcheFont.heading(17))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(minWidth: 40, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(players[i].name), average \(String(format: "%.1f", all[i].threeDartAverage))")
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }

    /// One tab per player, winner first.
    private var playerTabs: some View {
        HStack(spacing: 8) {
            ForEach(rankedIndices, id: \.self) { i in
                let on = i == (selected ?? rankedIndices.first)
                Button { selected = i } label: {
                    HStack(spacing: 4) {
                        if i == winnerIndex {
                            Image(systemName: "crown.fill").symbolFont(11)
                        }
                        Text(players[i].name.uppercased())
                            .font(OcheFont.bodyBold(13))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(on ? Theme.accent.opacity(0.18) : Theme.surface))
                    .overlay(Capsule().strokeBorder(on ? Theme.accent : Theme.stroke, lineWidth: on ? 1.5 : 1))
                    .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    /// The next match starts with the next player, as in a real match
    /// where the throw alternates; everyone keeps their input mode.
    private func defaultPlayAgain() {
        router.restart(mode: mode, config: config.rotatedStarter())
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
                    .foregroundStyle(isWinner ? Theme.accent : Theme.textPrimary)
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

            HStack(spacing: 8) {
                statBlock("3-DART AVG", String(format: "%.1f", s.threeDartAverage))
                statBlock("FIRST 9 AVG", String(format: "%.1f", s.firstNineAverage))
                statBlock("CHECKOUT %", s.checkoutAttempts > 0 ? String(format: "%.0f%%", s.checkoutPercentage) : "—")
            }

            HStack(spacing: 8) {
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
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.xl, isHighlighted: isWinner, highlightColor: Theme.accent)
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
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surface))
    }

    private func saveResult() {
        guard !saved else { return }
        saved = true

        let allStats = stats
        let record = MatchRecord(mode: mode, playerNames: players.map(\.name), winnerIndex: winnerIndex, stats: allStats, dartLog: dartLog)
        modelContext.insert(record)

        // Only 301/501 darts are real scoring darts: a Cricket or Killer dart
        // would drag the lifetime 3-dart average around, so other modes only
        // add to matches played and won.
        let includeScoring = mode == .standard
        // A solo game is practice, not a win.
        let canWin = players.count > 1
        let existing = (try? modelContext.fetch(FetchDescriptor<PlayerProfile>())) ?? []

        for (i, player) in players.enumerated() where i < allStats.count {
            // Unnamed guests ("Player 2") are not tracked.
            guard !PlayerName.isPlaceholder(player.name) else { continue }
            let key = PlayerName.key(player.name)
            let profile = existing.first { PlayerName.key($0.name) == key } ?? {
                let new = PlayerProfile(name: PlayerName.clean(player.name))
                modelContext.insert(new)
                return new
            }()

            profile.record(stats: allStats[i], won: canWin && i == winnerIndex, includeScoring: includeScoring)
        }

        try? modelContext.save()
    }
}
