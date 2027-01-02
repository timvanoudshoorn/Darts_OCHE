import SwiftUI
import SwiftData

/// Every past match, newest first, grouped by day and optionally narrowed
/// down to one player.
struct MatchListView: View {
    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]

    @Query(sort: \PlayerProfile.name)
    private var profiles: [PlayerProfile]

    /// `nil` shows everyone.
    @State private var player: String? = nil

    private struct Day: Identifiable {
        let id: Date
        var matches: [MatchRecord]
    }

    private var days: [Day] {
        let key = player.map(PlayerName.key)
        var result: [Day] = []
        for match in matches {
            if let key, !match.playerNames.contains(where: { PlayerName.key($0) == key }) { continue }
            let day = Calendar.current.startOfDay(for: match.date)
            if result.last?.id == day {
                result[result.count - 1].matches.append(match)
            } else {
                result.append(Day(id: day, matches: [match]))
            }
        }
        return result
    }

    var body: some View {
        let shown = days

        return ZStack {
            AmbientBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if shown.isEmpty {
                        Text(player.map { "No matches for \($0) yet." } ?? "No matches yet.")
                            .font(OcheFont.body(14))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    }
                    ForEach(shown) { day in
                        Text(title(for: day.id))
                            .font(OcheFont.label(13))
                            .tracking(0.8)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.top, 6)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(day.matches, id: \.id) { match in
                            NavigationLink(destination: MatchDetailView(match: match)) {
                                row(match)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle(player ?? "Matches")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !profiles.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Player", selection: $player) {
                            Text("Everyone").tag(String?.none)
                            ForEach(profiles, id: \.id) { Text($0.name).tag(String?.some($0.name)) }
                        }
                    } label: {
                        Image(systemName: player == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    }
                    .accessibilityLabel("Filter by player")
                }
            }
        }
    }

    private func title(for day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "TODAY" }
        if Calendar.current.isDateInYesterday(day) { return "YESTERDAY" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased()
    }

    private func row(_ match: MatchRecord) -> some View {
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
                    Text(match.dartLog.winningSeats(winner: winnerIndex).filter { $0 < match.playerNames.count }.map { match.playerNames[$0] }.joined(separator: " & "))
                        .font(OcheFont.bodyBold(13))
                        .foregroundStyle(match.mode.accentColor)
                }
                Text(match.date.formatted(date: .omitted, time: .shortened))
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
