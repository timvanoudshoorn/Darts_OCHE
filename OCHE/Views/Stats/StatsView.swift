import SwiftUI
import SwiftData
import Charts

/// Stats & history screen: lifetime aggregates per player plus a chart of
/// 3-dart averages over recent matches.
struct StatsView: View {
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \PlayerProfile.totalMatchesPlayed, order: .reverse)
    private var profiles: [PlayerProfile]

    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]

    @State private var selectedPlayer: String? = nil
    @State private var tab: StatsTab = .overview

    private enum StatsTab: String, CaseIterable, Identifiable {
        case overview = "Overview", trend = "Trend", matches = "Matches"
        var id: String { rawValue }
    }

    var body: some View {
        // Presented as a sheet from HomeView (a separate presentation context
        // from the app's root NavigationStack), so this view needs its own
        // stack for the match-detail NavigationLink below to have anywhere
        // to push to.
        NavigationStack {
        ZStack {
            AmbientBackground()

            // One screen: header, player picker, tabs, then only the chosen
            // tab's content. Only the match list can scroll, inside its tab.
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("STATS")
                        .font(OcheFont.heading(32))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Theme.surface))
                            .overlay(Circle().strokeBorder(Theme.stroke))
                    }
                    .accessibilityLabel("Close stats")
                }

                if profiles.isEmpty {
                    emptyState
                    Spacer(minLength: 0)
                } else {
                    playerPicker
                    tabBar

                    if let name = selectedPlayer, let profile = profiles.first(where: { $0.name == name }) {
                        switch tab {
                        case .overview: lifetimeCard(profile)
                        case .trend: averageChart(for: name)
                        case .matches: recentMatchesSection
                        }
                    }
                    if tab != .matches { Spacer(minLength: 0) }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .onAppear {
            if selectedPlayer == nil {
                selectedPlayer = profiles.first?.name
            }
        }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 8) {
            ForEach(StatsTab.allCases) { t in
                let on = tab == t
                Button { tab = t } label: {
                    Text(t.rawValue.uppercased())
                        .font(OcheFont.bodyBold(13))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: Corner.md).fill(on ? Theme.cyan.opacity(0.16) : Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: Corner.md).strokeBorder(on ? Theme.cyan : Theme.stroke, lineWidth: on ? 1.5 : 1))
                        .foregroundStyle(on ? Theme.textPrimary : Theme.textSecondary)
                }
                .buttonStyle(SquashButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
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
            HStack(spacing: 10) {
                ForEach(profiles, id: \.id) { profile in
                    let isSelected = profile.name == selectedPlayer
                    Button {
                        selectedPlayer = profile.name
                    } label: {
                        HStack(spacing: 8) {
                            Text(String(profile.name.prefix(1)).uppercased())
                                .font(OcheFont.heading(14))
                                .foregroundStyle(isSelected ? Theme.background : Theme.textSecondary)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(isSelected ? Theme.cyan : Theme.surfaceElevated))
                            Text(profile.name.uppercased())
                                .font(OcheFont.bodyBold(14))
                        }
                        .padding(.leading, 8)
                        .padding(.trailing, Spacing.lg)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(isSelected ? Theme.cyan.opacity(0.16) : Theme.surface))
                        .overlay(Capsule().strokeBorder(isSelected ? Theme.cyan : Theme.stroke, lineWidth: isSelected ? 1.5 : 1))
                        .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
                    }
                    .buttonStyle(SquashButtonStyle())
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Lifetime card

    private func lifetimeCard(_ profile: PlayerProfile) -> some View {
        let winRate: Double = profile.totalMatchesPlayed > 0
            ? Double(profile.totalMatchesWon) / Double(profile.totalMatchesPlayed) : 0

        return VStack(spacing: 16) {
            // Hero: the number a darts player cares about most, plus win ring.
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("3-DART AVERAGE")
                        .font(OcheFont.label(12))
                        .foregroundStyle(Theme.textTertiary)
                    Text(String(format: "%.1f", profile.lifetimeThreeDartAverage))
                        .font(OcheFont.scoreDisplay(64))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Best \(String(format: "%.1f", profile.bestThreeDartAverage))")
                        .font(OcheFont.bodyBold(13))
                        .foregroundStyle(Theme.cyan)
                }
                Spacer(minLength: 0)
                winRing(rate: winRate, played: profile.totalMatchesPlayed)
            }
            .accessibilityElement(children: .combine)

            Divider().overlay(Theme.stroke)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                statTile("MATCHES", "\(profile.totalMatchesPlayed)")
                statTile("WINS", "\(profile.totalMatchesWon)")
                statTile("BEST CHECKOUT", profile.bestCheckoutPoints > 0 ? "\(profile.bestCheckoutPoints)" : "—")
                statTile("FIRST 9 AVG", String(format: "%.1f", profile.lifetimeFirstNineAverage))
                statTile("CHECKOUT %", profile.totalCheckoutAttempts > 0 ? String(format: "%.0f%%", profile.lifetimeCheckoutPercentage) : "—")
                statTile("BEST LEG", profile.bestLegDarts > 0 ? "\(profile.bestLegDarts) darts" : "—")
            }

            HStack(spacing: 8) {
                scoreChip("100+", profile.total100Plus, Theme.amber)
                scoreChip("140+", profile.total140Plus, Theme.cyan)
                scoreChip("180", profile.total180s, Theme.green)
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }

    private func winRing(rate: Double, played: Int) -> some View {
        ZStack {
            Circle().stroke(Theme.surfaceElevated, lineWidth: 9)
            Circle()
                .trim(from: 0, to: rate)
                .stroke(Theme.green, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(played > 0 ? String(format: "%.0f%%", rate * 100) : "—")
                    .font(OcheFont.heading(22))
                    .foregroundStyle(Theme.textPrimary)
                Text("WIN RATE")
                    .font(OcheFont.label(11))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(width: 96, height: 96)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Win rate")
        .accessibilityValue(played > 0 ? String(format: "%.0f percent", rate * 100) : "No matches")
    }

    private func statTile(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(OcheFont.heading(20))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(OcheFont.label(11))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Corner.md).fill(Theme.surfaceElevated.opacity(0.6)))
        .accessibilityElement(children: .combine)
    }

    private func scoreChip(_ title: String, _ count: Int, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Text("\(count)")
                .font(OcheFont.heading(18))
                .foregroundStyle(color)
            Text("× \(title)")
                .font(OcheFont.bodyBold(13))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Capsule().fill(color.opacity(0.12)))
        .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    // MARK: Average chart

    private struct AveragePoint: Identifiable {
        let id: UUID
        let date: Date
        let average: Double
    }

    private func averagePoints(for playerName: String) -> [AveragePoint] {
        matches
            .sorted { $0.date < $1.date }
            .compactMap { match -> AveragePoint? in
                guard let idx = match.playerNames.firstIndex(of: playerName) else { return nil }
                let stats = match.stats
                guard idx < stats.count, stats[idx].dartsThrown > 0 else { return nil }
                return AveragePoint(id: match.id, date: match.date, average: stats[idx].threeDartAverage)
            }
            .suffix(20)
            .map { $0 }
    }

    private func averageChart(for playerName: String) -> some View {
        let points = averagePoints(for: playerName)

        return VStack(alignment: .leading, spacing: 12) {
            Text("3-DART AVERAGE")
                .font(OcheFont.label(13))
                .foregroundStyle(Theme.textTertiary)

            if points.isEmpty {
                Text("No standard-darts matches yet.")
                    .font(OcheFont.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
            } else {
                let mean = points.map(\.average).reduce(0, +) / Double(points.count)
                Chart(points) { point in
                    AreaMark(
                        x: .value("Match", point.date),
                        y: .value("Average", point.average)
                    )
                    .foregroundStyle(
                        LinearGradient(colors: [Theme.cyan.opacity(0.35), Theme.cyan.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .interpolationMethod(.catmullRom)

                    RuleMark(y: .value("Mean", mean))
                        .foregroundStyle(Theme.textTertiary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                    LineMark(
                        x: .value("Match", point.date),
                        y: .value("Average", point.average)
                    )
                    .foregroundStyle(Theme.cyan)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Match", point.date),
                        y: .value("Average", point.average)
                    )
                    .foregroundStyle(Theme.background)
                    .symbolSize(46)
                    .annotation(position: .overlay) {
                        Circle().strokeBorder(Theme.cyan, lineWidth: 2)
                    }
                }
                .accessibilityLabel("3-dart average over your last \(points.count) matches")
                .accessibilityValue(String(format: "Latest %.1f, mean %.1f", points.last?.average ?? 0, mean))
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 180)
            }
        }
        .padding(Spacing.lg)
        .cardStyle(cornerRadius: Corner.xl)
    }

    // MARK: Recent matches

    private var recentMatchesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(matches.prefix(15), id: \.id) { match in
                        NavigationLink(destination: MatchDetailView(match: match)) {
                            matchRow(match)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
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
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(Spacing.md)
        .cardStyle(cornerRadius: Corner.md)
    }
}
