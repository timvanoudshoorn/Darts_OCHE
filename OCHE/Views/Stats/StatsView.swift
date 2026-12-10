import SwiftUI
import SwiftData

/// Stats & history screen: one dashboard per player (win rate, recent 3-dart
/// averages, lifetime numbers) and the list of past matches behind a button.
struct StatsView: View {
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]

    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]

    @State private var selectedPlayer: String? = nil

    var body: some View {
        // Presented as a sheet from HomeView (a separate presentation context
        // from the app's root NavigationStack), so this view needs its own
        // stack for the match-detail NavigationLink below to have anywhere
        // to push to.
        NavigationStack {
        ZStack {
            AmbientBackground()

            ScrollView { page }
        }
        .onAppear {
            if selectedPlayer == nil {
                selectedPlayer = profiles.first?.name
            }
        }
        }
    }

    /// Header, player picker and the chosen player's dashboard.
    private var page: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("STATS")
                    .font(OcheFont.heading(32))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .symbolFont(15, weight: .bold)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.surface))
                        .overlay(Circle().strokeBorder(Theme.stroke))
                }
                .accessibilityLabel("Close stats")
            }

            if profiles.isEmpty {
                emptyState
            } else {
                playerPicker

                if let name = selectedPlayer, let profile = profiles.first(where: { $0.name == name }) {
                    winCard(profile)
                    averageChart(for: profile)
                    statGrid(profile)
                }
            }

            // Matches are saved even when nobody entered a name, so this
            // does not depend on there being profiles.
            if !matches.isEmpty {
                NavigationLink(destination: matchList) {
                    Text("All matches")
                        .font(OcheFont.heading(19))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .cardStyle(cornerRadius: Corner.lg)
                }
                .buttonStyle(SquashButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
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
                    let isSelected = profile.name == selectedPlayer
                    Button {
                        selectedPlayer = profile.name
                    } label: {
                        Text(profile.name)
                            .font(OcheFont.bodyBold(15))
                            .padding(.horizontal, Spacing.lg)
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
            .scaledSquare(88, relativeTo: .title3)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(won) of \(played) won")
                    .font(OcheFont.heading(26))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(played) played")
                    .font(OcheFont.body(14))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xxl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(won) of \(played) matches won")
    }

    // MARK: Lifetime numbers

    private func statGrid(_ profile: PlayerProfile) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            statTile("180s", "\(profile.total180s)")
            statTile("Best checkout", profile.bestCheckoutPoints > 0 ? "\(profile.bestCheckoutPoints)" : "—")
            statTile("Checkout rate", profile.totalCheckoutAttempts > 0 ? String(format: "%.0f%%", profile.lifetimeCheckoutPercentage) : "—")
            statTile("140+", "\(profile.total140Plus)")
            statTile("100+", "\(profile.total100Plus)")
            statTile("Best leg", profile.bestLegDarts > 0 ? "\(profile.bestLegDarts) darts" : "—")
            statTile("First 9 avg", String(format: "%.1f", profile.lifetimeFirstNineAverage))
            statTile("Best average", String(format: "%.1f", profile.bestThreeDartAverage))
            statTile("Matches", "\(profile.totalMatchesPlayed)")
        }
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
        .padding(12)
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

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("3-DART AVERAGE · 301 / 501")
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
                            .frame(height: max(4, 90 * CGFloat(value / top)))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 90, alignment: .bottomLeading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("3-dart average over your last \(values.count) matches")
                .accessibilityValue(String(format: "Latest %.1f, best %.1f", values.last ?? 0, top))

                Text(values.count == 1 ? "Last match" : "Last \(values.count) matches")
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xxl)
    }

    // MARK: Past matches

    private var matchList: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(matches.prefix(15), id: \.id) { match in
                        NavigationLink(destination: MatchDetailView(match: match)) {
                            matchRow(match)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Matches")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func matchRow(_ match: MatchRecord) -> some View {
        HStack(spacing: 12) {
            Capsule()
                .fill(match.mode.accentColor)
                .frame(width: 4, height: 38)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(match.mode.title)
                    .font(OcheFont.bodyBold(15))
                    .foregroundStyle(Theme.textPrimary)
                Text(match.playerNames.joined(separator: " vs "))
                    .font(OcheFont.body(12))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let winnerIndex = match.winnerIndex, winnerIndex < match.playerNames.count {
                    Text(match.playerNames[winnerIndex])
                        .font(OcheFont.bodyBold(13))
                        .foregroundStyle(match.mode.accentColor)
                }
                Text(match.date.formatted(date: .abbreviated, time: .shortened))
                    .font(OcheFont.body(11))
                    .foregroundStyle(Theme.textTertiary)
            }
            Image(systemName: "chevron.right")
                .symbolFont(12, weight: .bold)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.md)
    }
}
