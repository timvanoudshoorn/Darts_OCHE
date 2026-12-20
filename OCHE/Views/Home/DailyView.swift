import SwiftUI
import SwiftData

/// Today's challenge: the rules, who did best so far and the run of days.
struct DailyView: View {
    @Query(sort: \MatchRecord.date, order: .reverse)
    private var matches: [MatchRecord]

    private let challenge = DailyChallenge.on(Date())

    var body: some View {
        ZStack {
            AmbientBackground()

            FitOrScroll { page }
        }
        .navigationTitle("Daily Challenge")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    /// Best score per player today, highest first.
    private var leaders: [(name: String, score: Int)] {
        var best: [String: (name: String, score: Int)] = [:]
        for match in matches where match.dailyKey == challenge.key {
            let log = match.dartLog
            for (i, name) in match.playerNames.enumerated() {
                let score = DailyChallenge.score(mode: match.mode, log: log, player: i)
                let key = PlayerName.key(name)
                if score >= (best[key]?.score ?? 0) { best[key] = (name: name, score: score) }
            }
        }
        return best.values.sorted { $0.score > $1.score }.prefix(5).map { $0 }
    }

    /// Days in a row with a daily played, up to and including today (or
    /// yesterday, while today is still open).
    private var streak: Int {
        let played = Set(matches.compactMap(\.dailyKey))
        let calendar = Calendar.current
        var day = Date()
        if !played.contains(DailyChallenge.on(day).key) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        while played.contains(DailyChallenge.on(day).key), count < 1000 {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    private var page: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                    .font(OcheFont.label(12))
                    .tracking(1)
                    .foregroundStyle(Theme.textTertiary)
                Image(systemName: challenge.mode.icon)
                    .symbolFont(30, weight: .bold)
                    .foregroundStyle(challenge.mode.accentColor)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(challenge.mode.accentColor.opacity(0.16)))
                Text(challenge.mode.title.uppercased())
                    .font(OcheFont.heading(28))
                    .multilineTextAlignment(.center)
                Text(challenge.rules)
                    .font(OcheFont.body(15))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                if streak > 0 {
                    Label(streak == 1 ? "1 day in a row" : "\(streak) days in a row", systemImage: "flame.fill")
                        .font(OcheFont.bodyBold(14))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                        .background(Capsule().fill(Theme.accent.opacity(0.16)))
                        .foregroundStyle(Theme.accent)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(Spacing.lg)
            .cardStyle(cornerRadius: Corner.xxl)

            VStack(alignment: .leading, spacing: 8) {
                Text("TODAY'S BEST")
                    .font(OcheFont.label(13))
                    .foregroundStyle(Theme.textTertiary)
                if leaders.isEmpty {
                    Text("Nobody has played it yet.")
                        .font(OcheFont.body(14))
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    ForEach(Array(leaders.enumerated()), id: \.offset) { index, entry in
                        HStack(spacing: 10) {
                            Text("\(index + 1)")
                                .font(OcheFont.heading(18))
                                .foregroundStyle(index == 0 ? Theme.accent : Theme.textTertiary)
                                .frame(width: 22)
                            PlayerAvatar(name: entry.name, size: 30)
                            Text(entry.name)
                                .font(OcheFont.bodyBold(16))
                                .lineLimit(1)
                            Spacer()
                            Text("\(entry.score)")
                                .font(OcheFont.heading(24))
                                .foregroundStyle(index == 0 ? Theme.accent : Theme.textPrimary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.lg)
            .cardStyle(cornerRadius: Corner.xl)

            Spacer(minLength: 0)

            NavigationLink(value: Route.dailySetup(challenge)) {
                Text("PLAY")
                    .font(OcheFont.heading(22))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: Corner.xl).fill(Theme.accent))
                    .foregroundStyle(Theme.onAccent)
            }
            .buttonStyle(SquashButtonStyle())
        }
        .padding(Spacing.xl)
    }
}
