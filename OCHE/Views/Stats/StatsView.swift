import SwiftUI
import SwiftData

/// Stats & history screen: one dashboard per player (win rate, recent 3-dart
/// averages, lifetime numbers) and the list of past matches behind a button.
struct StatsView: View {
    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]

    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]

    @State private var selectedPlayer: String? = nil
    /// Which finish the "Best finish" tile shows.
    @AppStorage("stats.finishVariant") private var finishTitle = "501"

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView { page }
        }
    }

    /// The chosen player; the busiest one until a chip is tapped (or after
    /// the chosen one was renamed or deleted).
    private var shownProfile: PlayerProfile? {
        profiles.first { $0.name == selectedPlayer } ?? profiles.first
    }

    /// Header, player picker and the chosen player's dashboard.
    private var page: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("STATS")
                    .font(OcheFont.heading(32))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if profiles.count > 1 {
                    NavigationLink(destination: RivalsView()) {
                        Text("Rivals")
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Theme.accent))
                    }
                    .buttonStyle(SquashButtonStyle())
                }
                if !PastSession.load().isEmpty {
                    NavigationLink(destination: PastSessionsView()) {
                        Text("Sessions")
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Theme.surface))
                            .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                    }
                    .buttonStyle(SquashButtonStyle())
                }
                // Matches are saved even when nobody entered a name, so this
                // does not depend on there being profiles.
                if !matches.isEmpty {
                    NavigationLink(destination: MatchListView()) {
                        Text("Matches")
                            .font(OcheFont.bodyBold(14))
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Theme.surface))
                            .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                    }
                    .buttonStyle(SquashButtonStyle())
                }
            }

            if profiles.isEmpty {
                emptyState
            } else {
                playerPicker

                if let profile = shownProfile {
                    winCard(profile)
                    averageChart(for: profile)
                    statGrid(profile)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 40))
                .foregroundStyle(Theme.textTertiary)
            Text("No matches yet")
                .font(OcheFont.heading(20))
            Text("Play a match to start building your stats.")
                .font(OcheFont.body(14))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    // MARK: Player picker

    private var playerPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(profiles, id: \.id) { profile in
                    let isSelected = profile.id == shownProfile?.id
                    Button {
                        selectedPlayer = profile.name
                    } label: {
                        HStack(spacing: 8) {
                            PlayerAvatar(name: profile.name, size: 28)
                            Text(profile.name)
                                .font(OcheFont.bodyBold(15))
                        }
                            .padding(.leading, 8)
                            .padding(.trailing, Spacing.lg)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(isSelected ? Theme.accent : Theme.surface))
                            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Theme.stroke, lineWidth: 1))
                            .foregroundStyle(isSelected ? Theme.onAccent : Theme.textPrimary)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Win rate

    private func winCard(_ profile: PlayerProfile) -> some View {
        let played = profile.totalMatchesPlayed
        let won = profile.totalMatchesWon
        let rate: Double = played > 0 ? Double(won) / Double(played) : 0

        return HStack(spacing: Spacing.lg) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: rate)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(played > 0 ? String(format: "%.0f%%", rate * 100) : "—")
                    .font(OcheFont.heading(22))
                    .foregroundStyle(Theme.textPrimary)
            }
            .scaledSquare(64, relativeTo: .title3)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(won) of \(played) won")
                    .font(OcheFont.heading(26))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(played) played")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)

            NavigationLink(destination: ProgressStatsView(name: profile.name)) {
                VStack(spacing: 2) {
                    Image(systemName: "calendar")
                        .symbolFont(18, weight: .bold)
                    Text("Progress")
                        .font(OcheFont.bodyBold(13))
                }
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 64, minHeight: 52)
                .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surfaceElevated))
            }
            .buttonStyle(SquashButtonStyle())
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.xxl)
    }

    // MARK: Lifetime numbers

    private func statGrid(_ profile: PlayerProfile) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            statTile("180s", "\(profile.total180s)")
            statTile("Best checkout", profile.bestCheckoutPoints > 0 ? "\(profile.bestCheckoutPoints)" : "—")
            statTile("Checkout rate", profile.totalCheckoutAttempts > 0 ? String(format: "%.0f%%", profile.lifetimeCheckoutPercentage) : "—")
            statTile("140+", "\(profile.total140Plus)")
            statTile("100+", "\(profile.total100Plus)")
            finishTile(profile)
            statTile("First 9 avg", String(format: "%.1f", profile.lifetimeFirstNineAverage))
            statTile("Best average", String(format: "%.1f", profile.bestThreeDartAverage))
            statTile("Matches", "\(profile.totalMatchesPlayed)")
        }
    }

    /// Fewest darts to finish, per starting score: a 9-dart finish from 170
    /// says something else than one from 501.
    private func finishTile(_ profile: PlayerProfile) -> some View {
        let bests = FinishStats.best(for: profile.name, in: matches.map(\.summary))
        let shown = FinishVariant.all.first { $0.title == finishTitle } ?? .x01(501)
        return Menu {
            Picker("Game", selection: $finishTitle) {
                ForEach(FinishVariant.all, id: \.self) { variant in
                    Text("\(variant.title): \(bests[variant].map { "\($0) darts" } ?? "no finish yet")")
                        .tag(variant.title)
                }
            }
        } label: {
            statTile("Best finish \(shown.title)", bests[shown].map { "\($0) darts" } ?? "—")
                .foregroundStyle(Theme.textPrimary)
        }
        .accessibilityHint("Choose the game")
    }

    private func statTile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(OcheFont.heading(24))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(OcheFont.body(12))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .cardStyle(cornerRadius: Corner.lg)
        .accessibilityElement(children: .combine)
    }

    // MARK: Average chart

    /// The player's 3-dart averages in their last 12 matches, oldest first.
    private func recentAverages(for playerName: String) -> [Double] {
        let key = PlayerName.key(playerName)
        // Only 301/501 matches: a Cricket or Killer "average" is not a
        // scoring average and would make the bars jump around.
        return matches
            .filter { $0.mode == .standard }
            .sorted { $0.date < $1.date }
            .compactMap { match -> Double? in
                guard let idx = match.playerNames.firstIndex(where: { PlayerName.key($0) == key }) else { return nil }
                let stats = match.stats
                guard idx < stats.count, stats[idx].dartsThrown > 0 else { return nil }
                return stats[idx].threeDartAverage
            }
            .suffix(12)
            .map { $0 }
    }

    private func averageChart(for profile: PlayerProfile) -> some View {
        let values = recentAverages(for: profile.name)
        let top = max(values.max() ?? 0, 1)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("3-DART AVERAGE · STANDARD")
                    .font(OcheFont.label(13))
                    .tracking(0.8)
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: Spacing.sm)
                Text(String(format: "%.1f", profile.lifetimeThreeDartAverage))
                    .font(OcheFont.heading(24))
                    .foregroundStyle(Theme.textPrimary)
            }

            if values.isEmpty {
                Text("No standard-darts matches yet.")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
            } else {
                HStack(alignment: .bottom, spacing: 6) {
                    // The latest match is the accent bar.
                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(index == values.count - 1 ? Theme.accent : Color.white.opacity(0.18))
                            .frame(maxWidth: 28)
                            .frame(height: max(4, 56 * CGFloat(value / top)))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .bottomLeading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("3-dart average over your last \(values.count) matches")
                .accessibilityValue(String(format: "Latest %.1f, best %.1f", values.last ?? 0, top))

                Text(values.count == 1 ? "Last match" : "Last \(values.count) matches")
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.xxl)
    }
}
